import json
import logging
import math
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from django.conf import settings


logger = logging.getLogger(__name__)


class RoutingConfigurationError(Exception):
    pass


class RoutingServiceError(Exception):
    pass


def validar_coordenada(valor, campo):
    if not isinstance(valor, dict) or set(valor) != {"lat", "lng"}:
        raise ValueError(f"{campo} debe tener las claves lat y lng.")

    latitud = valor["lat"]
    longitud = valor["lng"]
    if (
        isinstance(latitud, bool)
        or isinstance(longitud, bool)
        or not isinstance(latitud, (int, float))
        or not isinstance(longitud, (int, float))
        or not math.isfinite(latitud)
        or not math.isfinite(longitud)
        or not -90 <= latitud <= 90
        or not -180 <= longitud <= 180
    ):
        raise ValueError(f"{campo} contiene coordenadas fuera de rango.")
    return {"lat": float(latitud), "lng": float(longitud)}


def calcular_ruta(origen, destino):
    api_key = getattr(settings, "OPENROUTESERVICE_API_KEY", "")
    if not api_key:
        raise RoutingConfigurationError("Falta configurar OPENROUTESERVICE_API_KEY.")

    payload = json.dumps({
        "coordinates": [
            [origen["lng"], origen["lat"]],
            [destino["lng"], destino["lat"]],
        ],
        "instructions": False,
        "geometry": False,
    }).encode("utf-8")
    request = Request(
        "https://api.heigit.org/openrouteservice/v2/directions/driving-car/json",
        data=payload,
        headers={
            "Authorization": api_key,
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
        method="POST",
    )

    try:
        with urlopen(request, timeout=20) as response:
            data = json.loads(response.read().decode("utf-8"))
    except HTTPError as error:
        logger.warning("OpenRouteService devolvio HTTP %s.", error.code)
        raise RoutingServiceError("OpenRouteService no pudo calcular la ruta.") from error
    except (URLError, TimeoutError, json.JSONDecodeError, UnicodeDecodeError) as error:
        logger.warning("No se pudo completar la solicitud a OpenRouteService: %s", error)
        raise RoutingServiceError("No se pudo conectar con OpenRouteService.") from error

    try:
        distancia_metros = data["routes"][0]["summary"]["distance"]
        if (
            not isinstance(distancia_metros, (int, float))
            or not math.isfinite(distancia_metros)
            or distancia_metros < 0
        ):
            raise ValueError
    except (KeyError, IndexError, TypeError, ValueError) as error:
        raise RoutingServiceError("OpenRouteService devolvio una ruta con formato invalido.") from error

    return {"distancia_km": round(distancia_metros / 1000, 3)}
