import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mudanzas/main.dart';
import 'package:mudanzas/models/mudanza.dart';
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
    expect(find.byKey(const ValueKey('mudanzas-table')), findsNothing);
  });

  testWidgets('el menú abre las pantallas provisionales', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: MudanzasShell(api: FakeMudanzaApi(const []))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vehículos').first);
    await tester.pumpAndSettle();
    expect(find.text('Vehículos'), findsWidgets);

    await tester.tap(find.text('Asistente').first);
    await tester.pumpAndSettle();
    expect(find.text('Asistente'), findsWidgets);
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
}

class FakeMudanzaApi extends MudanzaApi {
  FakeMudanzaApi(this.mudanzas);

  final List<Mudanza> mudanzas;

  @override
  Future<List<Mudanza>> listarMudanzas() async => mudanzas;
}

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
);
