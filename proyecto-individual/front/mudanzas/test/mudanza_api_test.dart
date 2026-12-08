import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:mudanzas/services/mudanza_api.dart';

void main() {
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
