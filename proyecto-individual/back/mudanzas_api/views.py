import json
import logging

from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt

from .asistente import AsistenteNoDisponibleError, responder as responder_asistente
from .models import Servicio, SolicitudMudanza
from .recommender import ModeloNoDisponibleError, recomendar, validar_entrada


logger = logging.getLogger(__name__)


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
        "servicio": _servicio_json(solicitud.servicio),
    }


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

    try:
        entrada = validar_entrada(entrada_json)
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

    solicitud = SolicitudMudanza.objects.create(
        servicio=servicio,
        entrada=entrada,
        recomendacion=resultado,
    )
    respuesta = _solicitud_json(solicitud)
    return JsonResponse(respuesta, status=201)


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
