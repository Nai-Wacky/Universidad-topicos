"""Genera un dataset sintético de mudanzas con el vehículo y cuadrilla recomendados.

Cada fila representa una solicitud de mudanza. La etiqueta (servicio_recomendado)
combina el tipo de vehículo de carga y el tamaño de la cuadrilla, y se calcula
con reglas duras de factibilidad (capacidad, acceso vial, clima y seguridad) y
una función de costo/esfuerzo con ruido controlado.

Uso:
    python generar_dataset.py
    python generar_dataset.py --filas 15000 --semilla 7 --salida mudanzas.csv
    python generar_dataset.py --faltantes 0.02
"""

import argparse
import csv
import random

SERVICIOS = (
    "pickup_2p",
    "van_2p",
    "camion_3_5t_3p",
    "camion_5t_4p",
    "torton_6p",
)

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

VELOCIDAD_KMH = {
    "pickup_2p": 42,
    "van_2p": 40,
    "camion_3_5t_3p": 34,
    "camion_5t_4p": 30,
    "torton_6p": 26,
}

PREPARACION_MIN = {
    "pickup_2p": 15,
    "van_2p": 20,
    "camion_3_5t_3p": 30,
    "camion_5t_4p": 40,
    "torton_6p": 55,
}

COSTO_BASE = {
    "pickup_2p": 450,
    "van_2p": 650,
    "camion_3_5t_3p": 1300,
    "camion_5t_4p": 2100,
    "torton_6p": 3600,
}

COSTO_KM = {
    "pickup_2p": 14,
    "van_2p": 18,
    "camion_3_5t_3p": 26,
    "camion_5t_4p": 34,
    "torton_6p": 48,
}

TARIFA_MIN_CARGADOR = 2.5

# Cuánto pesa cada minuto total (carga + traslado + descarga) según la urgencia.
PESO_TIEMPO = {"programada": 1.5, "express": 4.0, "mismo_dia": 8.0}

TIPOS_INMUEBLE = (
    ("estudio", 0.32),
    ("departamento", 0.18),
    ("casa_chica", 0.14),
    ("casa_grande", 0.22),
    ("oficina", 0.14),
)

VOLUMEN_POR_INMUEBLE = {
    "estudio": (1.0, 6.5),
    "departamento": (6.0, 18.0),
    "casa_chica": (16.0, 34.0),
    "casa_grande": (26.0, 60.0),
    "oficina": (20.0, 58.0),
}

ZONAS = (("centro", 0.25), ("residencial", 0.40), ("periferia", 0.23), ("foranea", 0.12))
DISTANCIA_POR_ZONA = {
    "centro": (1.0, 12.0),
    "residencial": (3.0, 25.0),
    "periferia": (10.0, 55.0),
    "foranea": (60.0, 400.0),
}

CLIMAS = (("despejado", 0.80), ("lluvia", 0.20))
URGENCIAS = (("programada", 0.60), ("express", 0.28), ("mismo_dia", 0.12))
HORAS_PICO = {7, 8, 9, 13, 14, 15, 18, 19}

COLUMNAS = [
    "id_mudanza",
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
    "clima",
    "urgencia",
    "trafico",
    "servicio_recomendado",
]

COLUMNAS_CON_FALTANTES = [
    "volumen_m3",
    "peso_total_kg",
    "distancia_acarreo_m",
    "clima",
    "trafico",
]


def elegir(rng, opciones):
    valores, pesos = zip(*opciones)
    return rng.choices(valores, weights=pesos, k=1)[0]


def generar_mudanza(rng):
    tipo_inmueble = elegir(rng, TIPOS_INMUEBLE)
    zona = elegir(rng, ZONAS)

    d_min, d_max = DISTANCIA_POR_ZONA[zona]
    distancia_km = rng.triangular(d_min, d_max, d_min + (d_max - d_min) * 0.30)

    if tipo_inmueble in ("casa_grande", "oficina"):
        acceso_calle = elegir(rng, (("amplia", 0.72), ("privada_restringida", 0.28)))
    elif zona == "centro":
        acceso_calle = elegir(rng, (("amplia", 0.35), ("angosta", 0.50), ("privada_restringida", 0.15)))
    else:
        acceso_calle = elegir(rng, (("amplia", 0.55), ("angosta", 0.25), ("privada_restringida", 0.20)))

    v_min, v_max = VOLUMEN_POR_INMUEBLE[tipo_inmueble]
    volumen_m3 = rng.triangular(v_min, v_max, v_min + (v_max - v_min) * 0.40)
    if acceso_calle == "angosta":
        volumen_m3 = min(volumen_m3, 21.0)

    densidad = rng.uniform(110, 190)
    peso_total_kg = min(max(volumen_m3 * densidad, 120.0), 11500.0)
    if acceso_calle == "angosta":
        peso_total_kg = min(peso_total_kg, 3400.0)

    max_pesados = max(0, int(volumen_m3 // 4.5))
    num_objetos_pesados = rng.randint(0, min(12, max_pesados))

    if tipo_inmueble in ("casa_chica", "casa_grande"):
        piso_origen = rng.choices([0, 1, 2], weights=[0.55, 0.35, 0.10])[0]
        piso_destino = rng.choices([0, 1, 2], weights=[0.55, 0.35, 0.10])[0]
    else:
        piso_origen = rng.choices(range(13), weights=[20, 18, 16, 12, 10, 7, 5, 4, 3, 2, 1, 1, 1])[0]
        piso_destino = rng.choices(range(13), weights=[20, 18, 16, 12, 10, 7, 5, 4, 3, 2, 1, 1, 1])[0]

    elevador_origen = 0 if piso_origen == 0 else int(rng.random() < (0.75 if piso_origen >= 4 else 0.30))
    elevador_destino = 0 if piso_destino == 0 else int(rng.random() < (0.75 if piso_destino >= 4 else 0.30))

    distancia_acarreo_m = int(rng.triangular(5, 120, 20 if acceso_calle == "amplia" else 55))

    hora_inicio = rng.choices(
        range(6, 21),
        weights=[3, 7, 10, 12, 11, 9, 8, 7, 7, 7, 6, 5, 4, 2, 2],
    )[0]

    if hora_inicio in HORAS_PICO or zona == "centro":
        trafico = elegir(rng, (("bajo", 0.12), ("medio", 0.38), ("alto", 0.50)))
    else:
        trafico = elegir(rng, (("bajo", 0.48), ("medio", 0.37), ("alto", 0.15)))

    return {
        "volumen_m3": round(volumen_m3, 2),
        "peso_total_kg": round(peso_total_kg, 1),
        "num_objetos_pesados": num_objetos_pesados,
        "distancia_km": round(distancia_km, 2),
        "piso_origen": piso_origen,
        "piso_destino": piso_destino,
        "elevador_origen": elevador_origen,
        "elevador_destino": elevador_destino,
        "distancia_acarreo_m": distancia_acarreo_m,
        "fragil_alto": int(rng.random() < 0.25),
        "requiere_embalaje": int(rng.random() < 0.35),
        "hora_inicio": hora_inicio,
        "tipo_inmueble": tipo_inmueble,
        "acceso_calle": acceso_calle,
        "zona": zona,
        "clima": elegir(rng, CLIMAS),
        "urgencia": elegir(rng, URGENCIAS),
        "trafico": trafico,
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


def puntaje(servicio, m, rng):
    """Costo total estimado: vehículo + cuadrilla + tiempo ponderado + riesgos. Menor es mejor."""
    cargadores = CUADRILLA[servicio]
    velocidad = VELOCIDAD_KMH[servicio]

    factor_trafico = {"bajo": 1.0, "medio": 0.82, "alto": 0.62}[m["trafico"]]
    velocidad *= factor_trafico

    if m["zona"] == "centro" and servicio in ("camion_5t_4p", "torton_6p"):
        velocidad *= 0.80
    elif m["zona"] == "foranea":
        velocidad *= 1.35

    pisos_sin_elevador = (
        m["piso_origen"] * (1 - m["elevador_origen"])
        + m["piso_destino"] * (1 - m["elevador_destino"])
    )
    esfuerzo_min = (
        m["volumen_m3"] * 12.0
        + m["num_objetos_pesados"] * 22.0
        + pisos_sin_elevador * 18.0
        + m["distancia_acarreo_m"] * 1.4
        + m["requiere_embalaje"] * (m["volumen_m3"] * 7.0)
    )
    tiempo_maniobra_min = esfuerzo_min / cargadores
    tiempo_traslado_min = (m["distancia_km"] / velocidad) * 60.0
    tiempo_total_min = PREPARACION_MIN[servicio] + tiempo_maniobra_min + tiempo_traslado_min

    costo_vehiculo = COSTO_BASE[servicio] + COSTO_KM[servicio] * m["distancia_km"]
    costo_cuadrilla = cargadores * TARIFA_MIN_CARGADOR * tiempo_maniobra_min

    penalizacion = 0.0
    # Sobrecarga física para cuadrilla de 2 personas.
    if cargadores == 2 and (pisos_sin_elevador >= 2 or m["distancia_acarreo_m"] > 50 or m["num_objetos_pesados"] == 2):
        penalizacion += 650.0
    # Subutilización de camiones grandes en mudanzas muy pequeñas.
    uso_capacidad = m["volumen_m3"] / LIMITES[servicio]["volumen_m3"]
    if servicio in ("camion_5t_4p", "torton_6p") and uso_capacidad < 0.25:
        penalizacion += 700.0
    if m["clima"] == "lluvia" and servicio == "van_2p":
        penalizacion += 50.0

    total = costo_vehiculo + costo_cuadrilla + PESO_TIEMPO[m["urgencia"]] * tiempo_total_min + penalizacion
    return total * rng.gauss(1.0, 0.08)


def recomendar(m, rng, ruido_etiqueta):
    posibles = [s for s in SERVICIOS if es_posible(s, m)]
    if not posibles:
        posibles = ["camion_3_5t_3p"]
    mejor = min(posibles, key=lambda s: puntaje(s, m, rng))
    if len(posibles) > 1 and rng.random() < ruido_etiqueta:
        mejor = rng.choice([s for s in posibles if s != mejor])
    return mejor


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--filas", type=int, default=10000)
    parser.add_argument("--semilla", type=int, default=42)
    parser.add_argument(
        "--ruido",
        type=float,
        default=0.03,
        help="proporción de etiquetas cambiadas por otro servicio posible (0.03 = 3%%)",
    )
    parser.add_argument(
        "--faltantes",
        type=float,
        default=0.0,
        help="proporción de celdas vacías en algunas columnas (0.02 = 2%%)",
    )
    parser.add_argument("--salida", default="mudanzas_servicios.csv")
    args = parser.parse_args()

    rng = random.Random(args.semilla)
    conteo = {s: 0 for s in SERVICIOS}

    with open(args.salida, "w", newline="", encoding="utf-8") as archivo:
        escritor = csv.DictWriter(archivo, fieldnames=COLUMNAS)
        escritor.writeheader()
        for i in range(1, args.filas + 1):
            mudanza = generar_mudanza(rng)
            servicio = recomendar(mudanza, rng, args.ruido)
            conteo[servicio] += 1

            fila = {"id_mudanza": f"MUD-{i:06d}", **mudanza, "servicio_recomendado": servicio}
            for columna in COLUMNAS_CON_FALTANTES:
                if rng.random() < args.faltantes:
                    fila[columna] = ""
            escritor.writerow(fila)

    print(f"Se escribieron {args.filas} filas en {args.salida}")
    for servicio, n in conteo.items():
        print(f"  {servicio:<16} {n:>6}  ({n / args.filas:.1%})")


if __name__ == "__main__":
    main()