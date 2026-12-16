import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mudanzas/models/mudanza.dart';
import 'package:mudanzas/screens/mudanza_detail_screen.dart';

void main() {
  testWidgets('muestra el mapa con marcadores de origen y destino', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MudanzaDetailScreen(
          mudanza: _mudanza({
            'origen': {'lat': 19.4, 'lng': -99.1},
            'destino': {'lat': 19.5, 'lng': -99.2},
          }),
          onBack: () {},
        ),
      ),
    );

    expect(find.byType(FlutterMap), findsOneWidget);
    final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(
      markerLayer.markers.map((marker) => marker.point),
      containsAll([const LatLng(19.4, -99.1), const LatLng(19.5, -99.2)]),
    );
    expect(find.text('Esquema - no a escala'), findsNothing);
  });

  testWidgets('indica cuando faltan coordenadas para el mapa', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MudanzaDetailScreen(mudanza: _mudanza(const {}), onBack: () {}),
      ),
    );

    expect(
      find.text('No hay coordenadas disponibles para mostrar el mapa.'),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsNothing);
  });
}

Mudanza _mudanza(Map<String, dynamic> entrada) => Mudanza(
  folio: 'TEST-1',
  creadaEn: null,
  entrada: entrada,
  recomendacion: const {},
  servicio: const {},
);
