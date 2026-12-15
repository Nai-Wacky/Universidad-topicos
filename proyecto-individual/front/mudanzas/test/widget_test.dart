import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mudanzas/main.dart';
import 'package:mudanzas/models/mudanza.dart';
import 'package:mudanzas/models/servicio_mudanza.dart';
import 'package:mudanzas/services/mudanza_api.dart';

void main() {
  testWidgets('muestra la lista de mudanzas y permite buscar por folio', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MudanzasShell(api: FakeMudanzaApi([_mudanza('MUD-123456')])),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mudanzas activas'), findsOneWidget);
    expect(find.text('MUD-123456'), findsOneWidget);
    expect(find.text('\$1234.50'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Mudanzas activas')).dy, lessThan(50));
    expect(
      tester.getSize(find.byKey(const ValueKey('mudanzas-table'))).width,
      918,
    );

    await tester.enterText(find.byType(TextField), '345');
    await tester.pump();

    expect(find.text('MUD-123456'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '999');
    await tester.pump();
    expect(find.text('No se encontraron resultados'), findsOneWidget);
  });

  testWidgets('muestra los datos en tarjetas en pantallas estrechas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MudanzasShell(api: FakeMudanzaApi([_mudanza('MUD-123456')])),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MUD-123456'), findsOneWidget);
    expect(find.text('Recomendación'), findsOneWidget);
    expect(find.text('\$1234.50 MXN'), findsOneWidget);
    expect(find.byKey(const ValueKey('mudanzas-table')), findsNothing);
  });

  testWidgets('abre el detalle de mudanza como una vista y permite volver', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MudanzasShell(api: FakeMudanzaApi([_mudanza('MUD-123456')])),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('MUD-123456'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Volver a mudanzas'), findsOneWidget);
    expect(find.text('Servicio recomendado'), findsOneWidget);
    expect(find.text('Condiciones de la mudanza'), findsOneWidget);
    expect(find.text('Cotización'), findsOneWidget);
    expect(find.text('\$1234.50 MXN'), findsOneWidget);
    expect(find.text('\$800.00'), findsOneWidget);

    await tester.tap(find.text('Volver a mudanzas'));
    await tester.pumpAndSettle();
    expect(find.text('Mudanzas activas'), findsOneWidget);
  });

  testWidgets('la página de vehículos muestra el catálogo del backend', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = FakeMudanzaApi(const [], servicios: [_servicio()]);
    await tester.pumpWidget(MaterialApp(home: MudanzasShell(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vehículos').first);
    await tester.pumpAndSettle();
    expect(find.text('Vehículos de servicio'), findsOneWidget);
    expect(find.text('Pickup + 2 personas'), findsOneWidget);
    expect(find.text('Volumen max.'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('800'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    expect(find.byKey(const ValueKey('vehicles-table')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('assistant-open-button')));
    await tester.pumpAndSettle();
    expect(find.text('Asistente'), findsOneWidget);
    expect(
      find.textContaining('Puedo ayudarte a consultar una mudanza'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('assistant-message-input')),
      '¿Qué vehículos hay?',
    );
    await tester.tap(find.byKey(const ValueKey('assistant-send-button')));
    await tester.pumpAndSettle();

    expect(find.text('¿Qué vehículos hay?'), findsOneWidget);
    expect(find.text('Respuesta para: ¿Qué vehículos hay?'), findsOneWidget);
    expect(find.text('Confianza: 83%'), findsOneWidget);
    expect(api.mensajesAsistente, ['¿Qué vehículos hay?']);
    await tester.tap(find.byKey(const ValueKey('assistant-close-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('assistant-chat-panel')), findsNothing);
    expect(find.byKey(const ValueKey('assistant-open-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('assistant-open-button')));
    await tester.pumpAndSettle();
    expect(find.text('Respuesta para: ¿Qué vehículos hay?'), findsOneWidget);
  });

  testWidgets('la página de vehículos usa tarjetas en pantallas estrechas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MudanzasShell(
          api: FakeMudanzaApi(const [], servicios: [_servicio()]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vehículos').first);
    await tester.pumpAndSettle();

    expect(find.text('Vehículos de servicio'), findsOneWidget);
    expect(find.text('1. Pickup + 2 personas'), findsOneWidget);
    expect(find.text('Volumen max.'), findsOneWidget);
    expect(find.text('Peso max.'), findsOneWidget);
    expect(find.byKey(const ValueKey('vehicles-table')), findsNothing);
  });

  testWidgets('calcula volumen y cuenta objetos con peso mayor a 60 kg', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: MudanzasShell(api: FakeMudanzaApi(const []))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva mudanza'));
    await tester.pumpAndSettle();

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.options.initialCenter.latitude, closeTo(19.7006, 0.0001));
    expect(map.options.initialCenter.longitude, closeTo(-101.1844, 0.0001));

    expect(
      tester.widget<Dialog>(find.byType(Dialog)).backgroundColor,
      const Color(0xFFFFFFFF),
    );
    final title = tester.widget<Text>(find.text('Datos de la mudanza'));
    final weightInput = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('package-weight')),
        matching: find.byType(EditableText),
      ),
    );
    final createButton = find.widgetWithText(FilledButton, 'Crear mudanza');
    expect(title.style?.fontSize, 20);
    expect(weightInput.style.fontSize, 16);
    expect(tester.getTopRight(createButton).dx, greaterThan(900));

    await tester.enterText(
      find.byKey(const ValueKey('package-weight')),
      '60.5',
    );
    await tester.enterText(find.byKey(const ValueKey('package-length')), '200');
    await tester.enterText(find.byKey(const ValueKey('package-height')), '100');
    await tester.enterText(find.byKey(const ValueKey('package-width')), '100');
    await tester.tap(find.text('Agregar paquete'));
    await tester.pump();

    expect(find.text('Volumen: 2.000 m³'), findsOneWidget);
    expect(find.text('Peso total: 60.5 kg'), findsOneWidget);
    expect(find.text('Objetos >60 kg: 1'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('package-table'))).width,
      greaterThan(900),
    );
    expect(find.text('Eliminar'), findsOneWidget);

    await tester.tap(find.text('Eliminar'));
    await tester.pump();
    expect(find.text('Volumen: 0.000 m³'), findsOneWidget);
  });

  testWidgets('la lista de paquetes se adapta a un modal estrecho', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: MudanzasShell(api: FakeMudanzaApi(const []))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva mudanza'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('package-weight')), '10');
    await tester.enterText(find.byKey(const ValueKey('package-length')), '50');
    await tester.enterText(find.byKey(const ValueKey('package-height')), '40');
    await tester.enterText(find.byKey(const ValueKey('package-width')), '30');
    await tester.tap(find.text('Agregar paquete'));
    await tester.pump();

    expect(find.byKey(const ValueKey('package-table')), findsNothing);
    expect(find.text('Paquete 1'), findsOneWidget);
    expect(find.text('Peso: 10.0 kg'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
  });

  testWidgets('usa las categorías actuales del modelo', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: MudanzasShell(api: FakeMudanzaApi(const []))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva mudanza'));
    await tester.pumpAndSettle();

    final zona = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const ValueKey('zone-dropdown')),
    );
    expect(zona.initialValue, 'local');
    expect(find.text('Clima'), findsNothing);
    expect(find.text('Urgencia'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('zone-dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('Local'), findsWidgets);
    expect(find.text('Foránea'), findsOneWidget);
    await tester.tap(find.text('Foránea').last);
    await tester.pumpAndSettle();

    final zonaActualizada = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const ValueKey('zone-dropdown')),
    );
    expect(zonaActualizada.initialValue, 'foranea');
  });
}

class FakeMudanzaApi extends MudanzaApi {
  FakeMudanzaApi(this.mudanzas, {this.servicios = const []});

  final List<Mudanza> mudanzas;
  final List<ServicioMudanza> servicios;
  final List<String> mensajesAsistente = [];

  @override
  Future<List<Mudanza>> listarMudanzas() async => mudanzas;

  @override
  Future<List<ServicioMudanza>> listarServicios() async => servicios;

  @override
  Future<Map<String, dynamic>> consultarAsistente(String mensaje) async {
    mensajesAsistente.add(mensaje);
    return {'respuesta': 'Respuesta para: $mensaje', 'confianza': 0.826};
  }
}

ServicioMudanza _servicio() => const ServicioMudanza(
  id: 1,
  nombre: 'Pickup + 2 personas',
  volumenMaximoM3: 4.5,
  pesoMaximoKg: 800,
  distanciaMaximaKm: 60,
);

Mudanza _mudanza(String folio) => Mudanza(
  folio: folio,
  creadaEn: DateTime(2026, 12, 8),
  entrada: const {
    'volumen_m3': 1.2,
    'peso_total_kg': 42.0,
    'distancia_km': 6.5,
  },
  recomendacion: const {
    'servicio': 'van_2p',
    'confianza': 0.8,
    'corregido': false,
    'ranking': [],
  },
  servicio: const {'clave': 'van_2p', 'nombre': 'Van + 2 personas'},
  cotizacion: const {
    'total_mxn': 1234.5,
    'desglose': {'base_unidad_cuadrilla': 800.0},
  },
);
