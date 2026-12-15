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
            'confianza': 0.82,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final response = await api.consultarAsistente('Hola');

    expect(response['intencion'], 'saludo');
    expect(response['respuesta'], 'Hola, ¿en qué te ayudo?');
    expect(response['confianza'], 0.82);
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

  test('mapea la cotización recibida al crear una mudanza', () async {
    final datos = {
      'volumen_m3': 3.2,
      'peso_total_kg': 420.0,
      'num_objetos_pesados': 0,
      'distancia_km': 6.5,
      'piso_origen': 0,
      'piso_destino': 1,
      'elevador_origen': 0,
      'elevador_destino': 0,
      'distancia_acarreo_m': 15,
      'fragil_alto': 0,
      'requiere_embalaje': 0,
      'hora_inicio': 10,
      'tipo_inmueble': 'estudio',
      'acceso_calle': 'amplia',
      'zona': 'local',
      'trafico': 'medio',
    };
    final api = MudanzaApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/mudanzas/recomendar/');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), datos);
        return http.Response(
          jsonEncode({
            'folio': 'MUD-123456',
            'entrada': datos,
            'recomendacion': {'servicio': 'camion_3_5t_3p'},
            'servicio': {'clave': 'camion_3_5t_3p', 'nombre': 'Camión 3.5 t'},
            'cotizacion': {
              'total_mxn': 2102.0,
              'desglose': {'base_unidad_cuadrilla': 1500.0},
            },
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final creada = await api.crearMudanza(datos);

    expect(creada.folio, 'MUD-123456');
    expect(creada.cotizacion?['total_mxn'], 2102.0);
    expect(creada.totalCotizacionMxn, 2102.0);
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
