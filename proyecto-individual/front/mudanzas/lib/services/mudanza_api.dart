import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/mudanza.dart';
import '../models/servicio_mudanza.dart';

class MudanzaApiException implements Exception {
  const MudanzaApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class MudanzaApi {
  MudanzaApi({http.Client? client}) : _client = client ?? http.Client();

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  final http.Client _client;

  Uri _uri(String path) =>
      Uri.parse('${_baseUrl.replaceAll(RegExp(r'/+$'), '')}/$path');

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client
        .post(
          _uri(path),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final data = _decodificar(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MudanzaApiException(
        data['error']?.toString() ?? 'Error del servidor.',
      );
    }
    return data;
  }

  Map<String, dynamic> _decodificar(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw const MudanzaApiException(
        'El servidor devolvió una respuesta inválida.',
      );
    }
    throw const MudanzaApiException(
      'El servidor devolvió un formato de respuesta inesperado.',
    );
  }

  Future<List<Mudanza>> listarMudanzas() async {
    final response = await _client
        .get(_uri('mudanzas/'))
        .timeout(const Duration(seconds: 20));
    final data = _decodificar(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MudanzaApiException(
        data['error']?.toString() ?? 'No se pudieron cargar las mudanzas.',
      );
    }
    final items = data['mudanzas'];
    if (items is! List) {
      throw const MudanzaApiException(
        'El servidor devolvió una lista de mudanzas inválida.',
      );
    }
    return items
        .whereType<Map>()
        .map((item) => Mudanza.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<ServicioMudanza>> listarServicios() async {
    final response = await _client
        .get(_uri('servicios/'))
        .timeout(const Duration(seconds: 20));
    final data = _decodificar(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MudanzaApiException(
        data['error']?.toString() ?? 'No se pudieron cargar los vehículos.',
      );
    }
    final items = data['servicios'];
    if (items is! List) {
      throw const MudanzaApiException(
        'El servidor devolvió un catálogo de vehículos inválido.',
      );
    }
    return items
        .whereType<Map>()
        .map(
          (item) => ServicioMudanza.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<Mudanza> crearMudanza(Map<String, dynamic> datos) async {
    final data = await _post('mudanzas/recomendar/', datos);
    return Mudanza.fromJson(data);
  }

  Future<double> calcularDistancia(LatLng origen, LatLng destino) async {
    final data = await _post('rutas/distancia/', {
      'origen': {'lat': origen.latitude, 'lng': origen.longitude},
      'destino': {'lat': destino.latitude, 'lng': destino.longitude},
    });
    final distance = data['distancia_km'];
    if (distance is! num || !distance.toDouble().isFinite || distance < 0) {
      throw const MudanzaApiException(
        'La respuesta de ruta no contiene una distancia válida.',
      );
    }
    return distance.toDouble();
  }

  Future<Map<String, dynamic>> consultarAsistente(String mensaje) async {
    final data = await _post('asistente/', {'mensaje': mensaje});
    if (data['respuesta'] is! String ||
        (data['respuesta'] as String).trim().isEmpty) {
      throw const MudanzaApiException(
        'El asistente devolvió una respuesta inválida.',
      );
    }
    return data;
  }
}
