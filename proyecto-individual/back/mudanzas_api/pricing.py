from decimal import Decimal, ROUND_HALF_UP


TARIFA_BASE = {
    "van_2p": Decimal("800.00"),
    "camion_3_5t_3p": Decimal("1500.00"),
    "camion_5t_4p": Decimal("2400.00"),
    "torton_6p": Decimal("4000.00"),
}
TARIFA_KM = {
    "van_2p": Decimal("20.00"),
    "camion_3_5t_3p": Decimal("28.00"),
    "camion_5t_4p": Decimal("36.00"),
    "torton_6p": Decimal("50.00"),
}
_CENTAVO = Decimal("0.01")


def _redondear_mxn(valor):
    return valor.quantize(_CENTAVO, rounding=ROUND_HALF_UP)


def calcular_cotizacion(mudanza, servicio):
    if servicio not in TARIFA_BASE:
        raise ValueError(f"No existe una tarifa configurada para {servicio}.")

    distancia = Decimal(str(mudanza["distancia_km"]))
    volumen = Decimal(str(mudanza["volumen_m3"]))
    pisos_sin_elevador = (
        mudanza["piso_origen"] * (1 - mudanza["elevador_origen"])
        + mudanza["piso_destino"] * (1 - mudanza["elevador_destino"])
    )
    metros_extra = max(
        Decimal("0"),
        Decimal(str(mudanza["distancia_acarreo_m"])) - Decimal("20"),
    )

    desglose = {
        "base_unidad_cuadrilla": TARIFA_BASE[servicio],
        "traslado_km": _redondear_mxn(distancia * TARIFA_KM[servicio]),
        "carga_descarga_volumen": _redondear_mxn(volumen * Decimal("75.00")),
        "objetos_pesados": _redondear_mxn(
            Decimal(str(mudanza["num_objetos_pesados"])) * Decimal("200.00")
        ),
        "pisos_sin_elevador": _redondear_mxn(
            Decimal(str(pisos_sin_elevador)) * Decimal("180.00")
        ),
        "acarreo_largo": _redondear_mxn(metros_extra * Decimal("8.00")),
        "embalaje": (
            _redondear_mxn(volumen * Decimal("110.00"))
            if mudanza["requiere_embalaje"]
            else Decimal("0.00")
        ),
        "manejo_fragil": (
            Decimal("350.00") if mudanza["fragil_alto"] else Decimal("0.00")
        ),
        "foraneo_casetas_viaticos": (
            _redondear_mxn(distancia * Decimal("4.50"))
            if mudanza["zona"] == "foranea"
            else Decimal("0.00")
        ),
    }
    desglose = {concepto: _redondear_mxn(costo) for concepto, costo in desglose.items()}
    total = _redondear_mxn(sum(desglose.values(), Decimal("0.00")))
    return {
        "total_mxn": float(total),
        "desglose": {concepto: float(costo) for concepto, costo in desglose.items()},
    }
