import json
import logging
import math

from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt

from .asistente import AsistenteNoDisponibleError, responder as responder_asistente
from .models import Servicio, SolicitudMudanza
from .pricing import calcular_cotizacion
from .recommender import ModeloNoDisponibleError, recomendar, validar_entrada
from .routing import (
    RoutingConfigurationError,
    RoutingServiceError,
    calcular_ruta,
    validar_coordenada,
)


logger = logging.getLogger(__name__)
_CAMPOS_PAQUETE = {
    "nombre",
    "peso_kg",
    "largo_cm",
    "alto_cm",
    "ancho_cm",
    "volumen_m3",
}


def _servicio_json(servicio):
    return {
        "id": servicio.id,
        "clave": servicio.clave,
        "nombre": servicio.nombre,
        "descripcion": servicio.descripcion,
        "personas": servicio.personas,
        "capacidad_volumen_m3": servicio.capacidad_volumen_m3,
        "capacidad_peso_kg": servicio.capacidad_peso_kg,
        "distancia_maxima_km": servicio.distancia_maxima_km,
    }


def _solicitud_json(solicitud):
    return {
        "folio": solicitud.folio,
        "creada_en": solicitud.creada_en.isoformat(),
        "entrada": solicitud.entrada,
        "recomendacion": solicitud.recomendacion,
        "cotizacion": solicitud.cotizacion,
        "servicio": _servicio_json(solicitud.servicio),
    }


def _validar_paquetes(paquetes):
    if not isinstance(paquetes, list) or not paquetes or len(paquetes) > 100:
        raise ValueError({"paquetes": "Debe ser una lista de 1 a 100 paquetes."})

    for indice, paquete in enumerate(paquetes):
        if not isinstance(paquete, dict) or set(paquete) != _CAMPOS_PAQUETE:
            raise ValueError({"paquetes": f"El paquete {indice + 1} tiene campos invalidos."})
        if not isinstance(paquete["nombre"], str) or not paquete["nombre"].strip():
            raise ValueError({"paquetes": f"El paquete {indice + 1} necesita un nombre."})
        for campo in _CAMPOS_PAQUETE - {"nombre"}:
            valor = paquete[campo]
            try:
                finito = math.isfinite(float(valor)) if isinstance(valor, (int, float)) else False
            except OverflowError:
                finito = False
            if (
                isinstance(valor, bool)
                or not isinstance(valor, (int, float))
                or not finito
                or valor < 0
                or (campo != "peso_kg" and valor == 0)
            ):
                raise ValueError({
                    "paquetes": f"El campo {campo} del paquete {indice + 1} no es valido."
                })
    return paquetes


def lista_servicios(request):
    if request.method != "GET":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    servicios = Servicio.objects.filter(activo=True)
    return JsonResponse({"servicios": [_servicio_json(servicio) for servicio in servicios]})


def detalle_servicio(request, clave):
    if request.method != "GET":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    servicio = Servicio.objects.filter(clave=clave, activo=True).first()
    if servicio is None:
        return JsonResponse({"error": "Servicio no encontrado."}, status=404)
    return JsonResponse({"servicio": _servicio_json(servicio)})


@csrf_exempt
def recomendar_mudanza(request):
    if request.method != "POST":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    try:
        entrada_json = json.loads(request.body.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return JsonResponse({"error": "El cuerpo debe contener JSON valido."}, status=400)

    if not isinstance(entrada_json, dict):
        return JsonResponse({"error": "El cuerpo JSON debe ser un objeto."}, status=400)

    try:
        metadata = {}
        ubicaciones = ("origen", "destino")
        ubicaciones_presentes = [campo in entrada_json for campo in ubicaciones]
        if any(ubicaciones_presentes) and not all(ubicaciones_presentes):
            raise ValueError({"ubicaciones": "Debes enviar origen y destino juntos."})
        if all(ubicaciones_presentes):
            metadata = {
                campo: validar_coordenada(entrada_json[campo], campo)
                for campo in ubicaciones
            }
        if "paquetes" in entrada_json:
            metadata["paquetes"] = _validar_paquetes(entrada_json["paquetes"])
        entrada = validar_entrada({
            campo: valor
            for campo, valor in entrada_json.items()
            if campo not in (*ubicaciones, "paquetes")
        })
        entrada.update(metadata)
    except ValueError as error:
        return JsonResponse({"error": "Datos de entrada no validos.", "detalles": error.args[0]}, status=400)

    try:
        resultado = recomendar(entrada)
    except ModeloNoDisponibleError as error:
        logger.error("%s", error)
        return JsonResponse({"error": "El recomendador no esta disponible."}, status=503)

    servicio = Servicio.objects.filter(clave=resultado["servicio"], activo=True).first()
    if servicio is None:
        logger.error("El servicio recomendado %s no existe o esta inactivo.", resultado["servicio"])
        return JsonResponse({"error": "El catalogo de servicios no esta sincronizado con el modelo."}, status=503)

    cotizacion = calcular_cotizacion(entrada, resultado["servicio"])
    solicitud = SolicitudMudanza.objects.create(
        servicio=servicio,
        entrada=entrada,
        recomendacion=resultado,
        cotizacion=cotizacion,
    )
    respuesta = _solicitud_json(solicitud)
    return JsonResponse(respuesta, status=201)


@csrf_exempt
def calcular_distancia(request):
    if request.method != "POST":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return JsonResponse({"error": "El cuerpo debe contener JSON valido."}, status=400)
    if not isinstance(cuerpo, dict) or set(cuerpo) != {"origen", "destino"}:
        return JsonResponse(
            {"error": "El cuerpo debe contener origen y destino."},
            status=400,
        )

    try:
        origen = validar_coordenada(cuerpo["origen"], "origen")
        destino = validar_coordenada(cuerpo["destino"], "destino")
    except ValueError as error:
        return JsonResponse({"error": str(error)}, status=400)

    try:
        ruta = calcular_ruta(origen, destino)
    except RoutingConfigurationError as error:
        logger.error("%s", error)
        return JsonResponse({"error": "El servicio de rutas no esta configurado."}, status=503)
    except RoutingServiceError as error:
        logger.error("%s", error)
        return JsonResponse({"error": str(error)}, status=502)
    return JsonResponse(ruta)


def lista_solicitudes(request):
    if request.method != "GET":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    solicitudes = SolicitudMudanza.objects.select_related("servicio").all()
    return JsonResponse({"mudanzas": [_solicitud_json(solicitud) for solicitud in solicitudes]})


@csrf_exempt
def asistente(request):
    if request.method != "POST":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return JsonResponse({"error": "El cuerpo debe contener JSON valido."}, status=400)
    if not isinstance(cuerpo, dict):
        return JsonResponse({"error": "El cuerpo JSON debe ser un objeto."}, status=400)

    texto = cuerpo.get("mensaje")
    if texto is None:
        texto = cuerpo.get("texto", "")
    if not isinstance(texto, str):
        return JsonResponse({"error": "El mensaje debe ser texto."}, status=400)

    def buscar_mudanza(folio):
        solicitud = (
            SolicitudMudanza.objects.select_related("servicio")
            .filter(folio=folio)
            .first()
        )
        if solicitud is None:
            return None
        return {
            "folio": solicitud.folio,
            "creada_en": solicitud.creada_en.isoformat(),
            "servicio": _servicio_json(solicitud.servicio),
            "recomendacion": solicitud.recomendacion,
            "cotizacion": solicitud.cotizacion,
        }

    def listar_servicios():
        return [
            _servicio_json(servicio)
            for servicio in Servicio.objects.filter(activo=True)
        ]

    try:
        respuesta = responder_asistente(
            texto,
            buscar_mudanza=buscar_mudanza,
            listar_servicios=listar_servicios,
        )
    except AsistenteNoDisponibleError as error:
        logger.error("%s", error)
        return JsonResponse({"error": "El asistente no esta disponible."}, status=503)
    return JsonResponse(respuesta, json_dumps_params={"ensure_ascii": False})


def detalle_solicitud(request, folio):
    if request.method != "GET":
        return JsonResponse({"error": "Metodo no permitido."}, status=405)
    solicitud = (
        SolicitudMudanza.objects.select_related("servicio")
        .filter(folio=folio.upper())
        .first()
    )
    if solicitud is None:
        return JsonResponse({"error": "No se encontro una solicitud con ese folio."}, status=404)
    return JsonResponse(_solicitud_json(solicitud))
