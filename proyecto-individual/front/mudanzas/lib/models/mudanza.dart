class Mudanza {
  const Mudanza({
    required this.folio,
    required this.creadaEn,
    required this.entrada,
    required this.recomendacion,
    required this.servicio,
    this.cotizacion,
  });

  final String folio;
  final DateTime? creadaEn;
  final Map<String, dynamic> entrada;
  final Map<String, dynamic> recomendacion;
  final Map<String, dynamic> servicio;
  final Map<String, dynamic>? cotizacion;

  double get volumenM3 => _numero(entrada['volumen_m3']);
  double get pesoKg => _numero(entrada['peso_total_kg']);
  double get distanciaKm => _numero(entrada['distancia_km']);
  double? get totalCotizacionMxn {
    final total = cotizacion?['total_mxn'];
    return total is num ? total.toDouble() : null;
  }

  factory Mudanza.fromJson(Map<String, dynamic> json) {
    return Mudanza(
      folio: json['folio']?.toString() ?? '',
      creadaEn: DateTime.tryParse(json['creada_en']?.toString() ?? ''),
      entrada: _mapa(json['entrada']),
      recomendacion: _mapa(json['recomendacion']),
      servicio: _mapa(json['servicio']),
      cotizacion: json['cotizacion'] is Map ? _mapa(json['cotizacion']) : null,
    );
  }
}

double _numero(dynamic valor) {
  if (valor is num) return valor.toDouble();
  return double.tryParse(valor?.toString() ?? '') ?? 0;
}

Map<String, dynamic> _mapa(dynamic valor) {
  if (valor is Map) return Map<String, dynamic>.from(valor);
  return const {};
}
