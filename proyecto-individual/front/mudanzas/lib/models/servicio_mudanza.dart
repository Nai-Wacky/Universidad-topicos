class ServicioMudanza {
  const ServicioMudanza({
    required this.id,
    required this.nombre,
    required this.volumenMaximoM3,
    required this.pesoMaximoKg,
    required this.distanciaMaximaKm,
  });

  final int id;
  final String nombre;
  final double volumenMaximoM3;
  final double pesoMaximoKg;
  final double distanciaMaximaKm;

  factory ServicioMudanza.fromJson(Map<String, dynamic> json) {
    return ServicioMudanza(
      id: _entero(json['id']),
      nombre: json['nombre']?.toString() ?? '',
      volumenMaximoM3: _numero(json['capacidad_volumen_m3']),
      pesoMaximoKg: _numero(json['capacidad_peso_kg']),
      distanciaMaximaKm: _numero(json['distancia_maxima_km']),
    );
  }
}

int _entero(dynamic valor) {
  if (valor is num) return valor.toInt();
  return int.tryParse(valor?.toString() ?? '') ?? 0;
}

double _numero(dynamic valor) {
  if (valor is num) return valor.toDouble();
  return double.tryParse(valor?.toString() ?? '') ?? 0;
}
