import re
import unicodedata
from pathlib import Path

import joblib
from django.conf import settings


FOLIO_PATTERN = re.compile(r"\b(MUD-(?:[0-9]{6}|[0-9A-F]{32}))\b", re.IGNORECASE)
INTENCIONES_ESPERADAS = {
    "cotizar_mudanza",
    "no_se",
    "pregunta_servicio",
    "rastreo_folio",
    "saludo",
}

_modelo = None


class AsistenteNoDisponibleError(Exception):
    pass


def extraer_folio(texto):
    coincidencia = FOLIO_PATTERN.search(texto)
    return coincidencia.group(1).upper() if coincidencia else None


def _normalizar_para_modelo(texto):
    normalizado = unicodedata.normalize("NFKD", texto)
    return "".join(caracter for caracter in normalizado if not unicodedata.combining(caracter))


def _obtener_modelo():
    global _modelo
    if _modelo is not None:
        return _modelo

    ruta = Path(settings.BASE_DIR) / "artifacts" / "modelo_asistente.joblib"
    if not ruta.is_file():
        raise AsistenteNoDisponibleError(f"No se encontro el modelo del asistente en {ruta}.")

    modelo = joblib.load(ruta)
    intenciones = set(map(str, getattr(modelo, "classes_", ())))
    if intenciones != INTENCIONES_ESPERADAS:
        raise RuntimeError("Las intenciones del modelo no coinciden con las respuestas implementadas.")
    _modelo = modelo
    return _modelo


def _respuesta_solicitud(mudanza, intencion, folio):
    if mudanza is None:
        return {
            "intencion": intencion,
            "respuesta": f"No encontré una solicitud con el folio {folio}. Verifica el folio e inténtalo otra vez.",
            "folio": folio,
        }

    recomendacion = mudanza["recomendacion"]
    servicio = mudanza["servicio"]
    nombre_servicio = servicio["nombre"]
    if intencion == "rastreo_folio":
        respuesta = (
            f"La solicitud {folio} está registrada. El servicio recomendado es {nombre_servicio}. "
        )
    else:
        respuesta = (
            f"Para la solicitud {folio}, el recomendador seleccionó {nombre_servicio} "
            f"(confianza {recomendacion['confianza']:.0%})."
        )
        if recomendacion["corregido"]:
            respuesta += " Las reglas de viabilidad modificaron la primera opción del modelo."

    cotizacion = mudanza.get("cotizacion")
    if cotizacion is not None:
        respuesta += f" La cotización estimada es de ${cotizacion['total_mxn']:,.2f} MXN."

    return {
        "intencion": intencion,
        "respuesta": respuesta,
        "folio": folio,
        "mudanza": mudanza,
    }


def _responder_pregunta_servicio(folio, buscar_mudanza, listar_servicios):
    if folio:
        mudanza = buscar_mudanza(folio) if buscar_mudanza else None
        return _respuesta_solicitud(mudanza, "pregunta_servicio", folio)

    servicios = listar_servicios() if listar_servicios else []
    if not servicios:
        return {
            "intencion": "pregunta_servicio",
            "respuesta": "No hay servicios disponibles en el catálogo en este momento.",
            "folio": None,
            "servicios": [],
        }

    resumen = "; ".join(
        f"{servicio['nombre']} ({servicio['personas']} personas, "
        f"{servicio['capacidad_volumen_m3']:g} m³, hasta {servicio['capacidad_peso_kg']} kg)"
        for servicio in servicios
    )
    return {
        "intencion": "pregunta_servicio",
        "respuesta": (
            "El recomendador selecciona el vehículo y la cuadrilla según los datos de la mudanza "
            "(volumen, peso, distancia, accesos y otros factores). Servicios disponibles: "
            f"{resumen}. Para explicar una recomendación concreta, envíame el folio."
        ),
        "folio": None,
        "servicios": servicios,
    }


def _generar_respuesta(intencion, folio, buscar_mudanza, listar_servicios):
    if intencion == "saludo":
        return {
            "intencion": intencion,
            "respuesta": (
                "Hola. Puedo consultar una solicitud por folio, explicar los servicios "
                "o indicarte cómo obtener una recomendación para tu mudanza."
            ),
            "folio": folio,
        }

    if intencion == "rastreo_folio":
        if not folio:
            return {
                "intencion": intencion,
                "respuesta": "Compárteme el folio completo de la mudanza; empieza con MUD-.",
                "folio": None,
            }
        mudanza = buscar_mudanza(folio) if buscar_mudanza else None
        return _respuesta_solicitud(mudanza, intencion, folio)

    if intencion == "pregunta_servicio":
        return _responder_pregunta_servicio(folio, buscar_mudanza, listar_servicios)

    if intencion == "cotizar_mudanza":
        if folio:
            mudanza = buscar_mudanza(folio) if buscar_mudanza else None
            return _respuesta_solicitud(mudanza, intencion, folio)
        return {
            "intencion": intencion,
            "respuesta": (
                "Puedo generar una recomendación y una cotización estimada en MXN. "
                "Completa el formulario de mudanza para calcularla; el precio final debe confirmarse."
            ),
            "folio": folio,
            "accion": "usar_recomendador",
            "endpoint_recomendacion": "/api/mudanzas/recomendar/",
        }

    return {
        "intencion": "no_se",
        "respuesta": (
            "Puedo ayudarte con folios de mudanza, vehículos y cuadrillas, "
            "o indicarte cómo solicitar una recomendación."
        ),
        "folio": folio,
    }


def responder(texto, buscar_mudanza=None, listar_servicios=None):
    texto = texto.strip()
    confianza = None
    if texto:
        modelo = _obtener_modelo()
        texto_normalizado = _normalizar_para_modelo(texto)
        intencion = str(modelo.predict([texto_normalizado])[0])
        probabilidades = modelo.predict_proba([texto_normalizado])[0]
        indice_intencion = list(modelo.classes_).index(intencion)
        confianza = float(probabilidades[indice_intencion])
    else:
        intencion = "no_se"

    respuesta = _generar_respuesta(
        intencion,
        extraer_folio(texto),
        buscar_mudanza,
        listar_servicios,
    )
    respuesta["confianza"] = confianza
    return respuesta
