"""Carga un modelo ya entrenado desde su archivo y recomienda vehículo y cuadrilla para mudanzas nuevas.

Primero hay que entrenarlo con: python entrenar_arbol.py

Uso:
    python usar_modelo.py
    python usar_modelo.py --modelo modelo_mudanzas.joblib
"""

import argparse
import sys
from pathlib import Path

import joblib
import pandas as pd


def cargar_modelo(ruta):
    if not Path(ruta).exists():
        sys.exit(f"No encuentro {ruta}. Primero entrenen el modelo con: python entrenar_arbol.py")
    return joblib.load(ruta)


# Límites operativos que ningún modelo puede saltarse. El modelo aprende de ejemplos
# y a veces se equivoca; estas reglas vienen del negocio y no se negocian.
CUADRILLA = {
    "pickup_2p": 2,
    "van_2p": 2,
    "camion_3_5t_3p": 3,
    "camion_5t_4p": 4,
    "torton_6p": 6,
}

LIMITES = {
    "pickup_2p": {"volumen_m3": 4.5, "peso_total_kg": 800, "distancia_km": 60},
    "van_2p": {"volumen_m3": 10.0, "peso_total_kg": 1300, "distancia_km": 150},
    "camion_3_5t_3p": {"volumen_m3": 22.0, "peso_total_kg": 3500, "distancia_km": 600},
    "camion_5t_4p": {"volumen_m3": 38.0, "peso_total_kg": 5000, "distancia_km": 600},
    "torton_6p": {"volumen_m3": 65.0, "peso_total_kg": 12000, "distancia_km": 600},
}


def es_posible(servicio, m):
    lim = LIMITES[servicio]
    if m["volumen_m3"] > lim["volumen_m3"] or m["peso_total_kg"] > lim["peso_total_kg"]:
        return False
    if m["distancia_km"] > lim["distancia_km"]:
        return False

    if m["acceso_calle"] == "angosta" and servicio in ("camion_5t_4p", "torton_6p"):
        return False
    if m["acceso_calle"] == "privada_restringida" and servicio == "torton_6p":
        return False

    if servicio == "pickup_2p" and (m["clima"] == "lluvia" or m["fragil_alto"] == 1):
        return False

    cargadores = CUADRILLA[servicio]
    if m["num_objetos_pesados"] >= 3 and cargadores < 3:
        return False

    pisos_sin_elevador = (
        m["piso_origen"] * (1 - m["elevador_origen"])
        + m["piso_destino"] * (1 - m["elevador_destino"])
    )
    if pisos_sin_elevador >= 3 and m["volumen_m3"] > 12 and cargadores < 3:
        return False

    return True


def recomendar_servicio(mudanza, modelo):
    """Recibe una mudanza como diccionario y devuelve el servicio, confianza y alternativas."""
    datos = pd.DataFrame([mudanza])
    probabilidades = modelo.predict_proba(datos)[0]
    ranking = sorted(zip(modelo.classes_, probabilidades), key=lambda par: -par[1])

    for servicio, confianza in ranking:
        if es_posible(servicio, mudanza):
            return {
                "servicio": servicio,
                "confianza": round(float(confianza), 3),
                "corregido": servicio != ranking[0][0],
                "ranking": [(s, round(float(p), 3)) for s, p in ranking],
            }
    return {
        "servicio": "camion_3_5t_3p",
        "confianza": 0.0,
        "corregido": True,
        "ranking": [(s, round(float(p), 3)) for s, p in ranking],
    }


EJEMPLOS = {
    "Estudio chico en planta baja, calle angosta, día despejado": {
        "volumen_m3": 3.2, "peso_total_kg": 420.0, "num_objetos_pesados": 0,
        "distancia_km": 6.5, "piso_origen": 0, "piso_destino": 1,
        "elevador_origen": 0, "elevador_destino": 0, "distancia_acarreo_m": 15,
        "fragil_alto": 0, "requiere_embalaje": 0, "hora_inicio": 10,
        "tipo_inmueble": "estudio", "acceso_calle": "angosta", "zona": "centro",
        "clima": "despejado", "urgencia": "programada", "trafico": "medio",
    },
    "Flete chico con cristalería y lluvia": {
        "volumen_m3": 4.0, "peso_total_kg": 550.0, "num_objetos_pesados": 1,
        "distancia_km": 12.0, "piso_origen": 1, "piso_destino": 2,
        "elevador_origen": 0, "elevador_destino": 0, "distancia_acarreo_m": 25,
        "fragil_alto": 1, "requiere_embalaje": 1, "hora_inicio": 17,
        "tipo_inmueble": "estudio", "acceso_calle": "amplia", "zona": "residencial",
        "clima": "lluvia", "urgencia": "express", "trafico": "alto",
    },
    "Departamento de 2 recámaras en piso 4 sin elevador y 3 muebles pesados": {
        "volumen_m3": 16.5, "peso_total_kg": 2400.0, "num_objetos_pesados": 3,
        "distancia_km": 14.0, "piso_origen": 4, "piso_destino": 1,
        "elevador_origen": 0, "elevador_destino": 0, "distancia_acarreo_m": 35,
        "fragil_alto": 1, "requiere_embalaje": 1, "hora_inicio": 9,
        "tipo_inmueble": "departamento", "acceso_calle": "amplia", "zona": "residencial",
        "clima": "despejado", "urgencia": "programada", "trafico": "medio",
    },
    "Casa mediana (3 recámaras) con refrigerador, lavadora, sala y piano": {
        "volumen_m3": 29.0, "peso_total_kg": 4100.0, "num_objetos_pesados": 5,
        "distancia_km": 22.0, "piso_origen": 0, "piso_destino": 0,
        "elevador_origen": 0, "elevador_destino": 0, "distancia_acarreo_m": 20,
        "fragil_alto": 1, "requiere_embalaje": 1, "hora_inicio": 8,
        "tipo_inmueble": "casa_chica", "acceso_calle": "amplia", "zona": "periferia",
        "clima": "despejado", "urgencia": "mismo_dia", "trafico": "medio",
    },
    "Residencia grande / oficina con mudanza foránea de 250 km": {
        "volumen_m3": 52.0, "peso_total_kg": 8200.0, "num_objetos_pesados": 8,
        "distancia_km": 250.0, "piso_origen": 0, "piso_destino": 2,
        "elevador_origen": 0, "elevador_destino": 1, "distancia_acarreo_m": 25,
        "fragil_alto": 1, "requiere_embalaje": 1, "hora_inicio": 7,
        "tipo_inmueble": "casa_grande", "acceso_calle": "amplia", "zona": "foranea",
        "clima": "despejado", "urgencia": "programada", "trafico": "bajo",
    },
}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--modelo", default="modelo_mudanzas.joblib")
    args = parser.parse_args()

    modelo = cargar_modelo(args.modelo)
    print(f"Modelo cargado de {args.modelo}\n")

    for nombre, mudanza in EJEMPLOS.items():
        resultado = recomendar_servicio(mudanza, modelo)
        print(nombre)
        print(f"  Servicio recomendado: {resultado['servicio']} (confianza {resultado['confianza']:.0%})")
        if resultado["corregido"]:
            print(f"  Nota: el modelo prefería {resultado['ranking'][0][0]}, pero no es posible para esta mudanza.")
        print(f"  Ranking del modelo: {resultado['ranking']}\n")