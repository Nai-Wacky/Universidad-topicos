import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:mudanzas/services/mudanza_api.dart';

void main() {
  test('envía el mensaje al endpoint del asistente', () async {
    final api = MudanzaApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/asistente/');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'mensaje': 'Hola'});
        return http.Response(
          jsonEncode({
            'intencion': 'saludo',
            'respuesta': 'Hola, ¿en qué te ayudo?',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final response = await api.consultarAsistente('Hola');

    expect(response['intencion'], 'saludo');
    expect(response['respuesta'], 'Hola, ¿en qué te ayudo?');
  });

  test('lista el catálogo de vehículos y mapea sus capacidades', () async {
    final api = MudanzaApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/servicios/');
        expect(request.method, 'GET');
        return http.Response(
          jsonEncode({
            'servicios': [
              {
                'id': 1,
                'nombre': 'Pickup + 2 personas',
                'capacidad_volumen_m3': 4.5,
                'capacidad_peso_kg': 800,
                'distancia_maxima_km': 60,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final servicios = await api.listarServicios();

    expect(servicios, hasLength(1));
    expect(servicios.single.id, 1);
    expect(servicios.single.nombre, 'Pickup + 2 personas');
    expect(servicios.single.volumenMaximoM3, 4.5);
    expect(servicios.single.pesoMaximoKg, 800);
    expect(servicios.single.distanciaMaximaKm, 60);
  });

  test('lee la distancia sin requerir geometría', () async {
    final api = MudanzaApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/rutas/distancia/');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'origen': {'lat': 19.4, 'lng': -99.1},
          'destino': {'lat': 19.5, 'lng': -99.2},
        });
        return http.Response(
          jsonEncode({'distancia_km': 12.346}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final distance = await api.calcularDistancia(
      const LatLng(19.4, -99.1),
      const LatLng(19.5, -99.2),
    );

    expect(distance, 12.346);
  });

  test('rechaza respuestas sin una distancia válida', () async {
    final api = MudanzaApi(
      client: MockClient(
        (_) async => http.Response(jsonEncode({'coordenadas': []}), 200),
      ),
    );

    expect(
      () => api.calcularDistancia(
        const LatLng(19.4, -99.1),
        const LatLng(19.5, -99.2),
      ),
      throwsA(isA<MudanzaApiException>()),
    );
  });
}
