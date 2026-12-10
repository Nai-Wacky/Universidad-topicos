import math
from pathlib import Path

import joblib
import pandas as pd
from django.conf import settings


FEATURES = (
    "volumen_m3",
    "peso_total_kg",
    "num_objetos_pesados",
    "distancia_km",
    "piso_origen",
    "piso_destino",
    "elevador_origen",
    "elevador_destino",
    "distancia_acarreo_m",
    "fragil_alto",
    "requiere_embalaje",
    "hora_inicio",
    "tipo_inmueble",
    "acceso_calle",
    "zona",
    "trafico",
)

INTEGER_FEATURES = {
    "num_objetos_pesados",
    "piso_origen",
    "piso_destino",
    "elevador_origen",
    "elevador_destino",
    "fragil_alto",
    "requiere_embalaje",
    "hora_inicio",
}

CATEGORICAL_FEATURES = {
    "tipo_inmueble": {"estudio", "departamento", "casa_chica", "casa_grande", "oficina"},
    "acceso_calle": {"amplia", "angosta", "privada_restringida"},
    "zona": {"local", "foranea"},
    "trafico": {"bajo", "medio", "alto"},
}

LIMITES = {
    "van_2p": {"volumen_m3": 11.0, "peso_total_kg": 1500, "distancia_km": 150},
    "camion_3_5t_3p": {"volumen_m3": 20.0, "peso_total_kg": 3500, "distancia_km": 600},
    "camion_5t_4p": {"volumen_m3": 38.0, "peso_total_kg": 5000, "distancia_km": 600},
    "torton_6p": {"volumen_m3": 65.0, "peso_total_kg": 12000, "distancia_km": 600},
}
SERVICIOS_ESPERADOS = frozenset(LIMITES)

_modelo = None


class ModeloNoDisponibleError(Exception):
    pass


def validar_entrada(entrada):
    if not isinstance(entrada, dict):
        raise ValueError("El cuerpo JSON debe ser un objeto.")

    recibidas = set(entrada)
    requeridas = set(FEATURES)
    faltantes = sorted(requeridas - recibidas)
    desconocidas = sorted(recibidas - requeridas)
    errores = {}
    if faltantes:
        errores["faltantes"] = faltantes
    if desconocidas:
        errores["desconocidas"] = desconocidas
    if errores:
        raise ValueError(errores)

    valores = {}
    for campo in FEATURES:
        valor = entrada[campo]
        if campo in CATEGORICAL_FEATURES:
            if not isinstance(valor, str) or valor not in CATEGORICAL_FEATURES[campo]:
                errores[campo] = f"Valor no valido. Opciones: {sorted(CATEGORICAL_FEATURES[campo])}."
            else:
                valores[campo] = valor
            continue

        if isinstance(valor, bool) or not isinstance(valor, (int, float)):
            errores[campo] = "Debe ser un numero."
            continue
        try:
            finito = math.isfinite(float(valor))
        except OverflowError:
            finito = False
        if not finito or valor < 0:
            errores[campo] = "Debe ser un numero finito no negativo."
            continue
        if campo in INTEGER_FEATURES and not float(valor).is_integer():
            errores[campo] = "Debe ser un numero entero."
            continue
        if campo in {"elevador_origen", "elevador_destino", "fragil_alto", "requiere_embalaje"} and valor not in (0, 1):
            errores[campo] = "Solo se permite 0 o 1."
            continue
        if campo == "hora_inicio" and valor > 23:
            errores[campo] = "Debe estar entre 0 y 23."
            continue
        valores[campo] = int(valor) if campo in INTEGER_FEATURES else float(valor)

    if errores:
        raise ValueError(errores)
    return valores


def _cargar_modelo():
    global _modelo
    if _modelo is not None:
        return _modelo

    ruta = Path(settings.BASE_DIR) / "artifacts" / "modelo_mudanzas.joblib"
    if not ruta.is_file():
        raise ModeloNoDisponibleError(f"No se encontro el modelo en {ruta}.")

    modelo = joblib.load(ruta)
    columnas = tuple(getattr(modelo, "feature_names_in_", ()))
    if columnas != FEATURES:
        raise ModeloNoDisponibleError(
            "El modelo de mudanzas esta desactualizado: sus columnas no coinciden con las 16 entradas de la API."
        )
    clases = frozenset(map(str, getattr(modelo, "classes_", ())))
    if clases != SERVICIOS_ESPERADOS:
        raise ModeloNoDisponibleError(
            "El modelo de mudanzas esta desactualizado: debe tener las cuatro clases de servicio actuales."
        )
    _modelo = modelo
    return _modelo


def es_posible(servicio, mudanza):
    if servicio not in LIMITES:
        return False
    limite = LIMITES[servicio]
    if (
        mudanza["volumen_m3"] > limite["volumen_m3"]
        or mudanza["peso_total_kg"] > limite["peso_total_kg"]
        or mudanza["distancia_km"] > limite["distancia_km"]
    ):
        return False

    if mudanza["acceso_calle"] == "angosta" and servicio in ("camion_5t_4p", "torton_6p"):
        return False
    if mudanza["acceso_calle"] == "privada_restringida" and servicio == "torton_6p":
        return False
    if mudanza["num_objetos_pesados"] >= 3 and servicio == "van_2p":
        return False

    pisos_sin_elevador = (
        mudanza["piso_origen"] * (1 - mudanza["elevador_origen"])
        + mudanza["piso_destino"] * (1 - mudanza["elevador_destino"])
    )
    if pisos_sin_elevador >= 3 and mudanza["volumen_m3"] > 12 and servicio == "van_2p":
        return False
    return True


def recomendar(mudanza):
    modelo = _cargar_modelo()
    datos = pd.DataFrame([{campo: mudanza[campo] for campo in FEATURES}], columns=FEATURES)
    probabilidades = modelo.predict_proba(datos)[0]
    ranking = sorted(
        (
            {"servicio": str(servicio), "confianza": round(float(probabilidad), 3)}
            for servicio, probabilidad in zip(modelo.classes_, probabilidades)
        ),
        key=lambda opcion: -opcion["confianza"],
    )

    opcion_viable = next(
        (opcion for opcion in ranking if es_posible(opcion["servicio"], mudanza)),
        None,
    )
    if opcion_viable is None:
        return {
            "servicio": "camion_3_5t_3p",
            "confianza": 0.0,
            "corregido": True,
            "ranking": ranking,
        }

    servicio_recomendado = opcion_viable["servicio"]
    primera_opcion = ranking[0]["servicio"]
    return {
        "servicio": servicio_recomendado,
        "confianza": opcion_viable["confianza"],
        "corregido": servicio_recomendado != primera_opcion,
        "ranking": ranking,
    }
