import 'package:flutter/material.dart';

import 'models/mudanza.dart';
import 'screens/asistente_screen.dart';
import 'screens/mudanza_detail_screen.dart';
import 'screens/mudanzas_screen.dart';
import 'screens/vehiculos_screen.dart';
import 'services/mudanza_api.dart';

void main() {
  runApp(const MudanzasApp());
}

class MudanzasApp extends StatelessWidget {
  const MudanzasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final api = MudanzaApi();
    return MaterialApp(
      title: 'Mudanzas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2855AA),
          primary: const Color(0xFF2855AA),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Roboto',
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8E0F2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD8E0F2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF2855AA), width: 1.5),
          ),
        ),
      ),
      home: MudanzasShell(api: api),
    );
  }
}

class MudanzasShell extends StatefulWidget {
  const MudanzasShell({super.key, required this.api});

  final MudanzaApi api;

  @override
  State<MudanzasShell> createState() => _MudanzasShellState();
}

class _MudanzasShellState extends State<MudanzasShell> {
  int _pagina = 0;
  bool _asistenteAbierto = false;
  Mudanza? _mudanzaSeleccionada;

  static const _titulos = ['Mudanzas', 'Vehículos'];

  Widget _contenido() {
    if (_pagina == 0) {
      final mudanza = _mudanzaSeleccionada;
      if (mudanza != null) {
        return MudanzaDetailScreen(
          mudanza: mudanza,
          onBack: () => setState(() => _mudanzaSeleccionada = null),
        );
      }
      return MudanzasScreen(
        api: widget.api,
        onOpenDetail: (mudanza) =>
            setState(() => _mudanzaSeleccionada = mudanza),
      );
    }
    if (_pagina == 1) return VehiculosScreen(api: widget.api);
    return Center(
      child: Text(
        _titulos[_pagina],
        style: const TextStyle(
          color: Color(0xFF1D294F),
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _menu({required bool compacto, required VoidCallback cerrar}) {
    return _MenuLateral(
      seleccionado: _pagina,
      compacto: compacto,
      onSeleccionar: (indice) {
        setState(() {
          _pagina = indice;
          _mudanzaSeleccionada = null;
        });
        cerrar();
      },
    );
  }

  Widget _contenidoConAsistente(Widget contenido, BoxConstraints constraints) {
    final chatWidth = constraints.maxWidth >= 440
        ? 390.0
        : constraints.maxWidth - 32;
    final chatHeight = constraints.maxHeight >= 620
        ? 586.0
        : constraints.maxHeight - 32;

    return Stack(
      fit: StackFit.expand,
      children: [
        contenido,
        Positioned(
          right: 16,
          bottom: 16,
          child: Visibility(
            visible: _asistenteAbierto,
            maintainState: true,
            child: SizedBox(
              key: const ValueKey('assistant-chat-panel'),
              width: chatWidth,
              height: chatHeight,
              child: Material(
                elevation: 12,
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: AsistenteScreen(
                  api: widget.api,
                  onClose: () => setState(() => _asistenteAbierto = false),
                ),
              ),
            ),
          ),
        ),
        if (!_asistenteAbierto)
          Positioned(
            right: 24,
            bottom: 24,
            child: FloatingActionButton.extended(
              key: const ValueKey('assistant-open-button'),
              onPressed: () => setState(() => _asistenteAbierto = true),
              backgroundColor: const Color(0xFF2855AA),
              foregroundColor: Colors.white,
              elevation: 6,
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text(
                'Asistente',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Scaffold(
            body: _contenidoConAsistente(
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _menu(compacto: false, cerrar: () {}),
                  Expanded(child: _contenido()),
                ],
              ),
              constraints,
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _titulos[_pagina],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            backgroundColor: const Color(0xFF1D3155),
            foregroundColor: Colors.white,
          ),
          drawer: Drawer(
            width: 290,
            child: _menu(compacto: true, cerrar: () => Navigator.pop(context)),
          ),
          body: LayoutBuilder(
            builder: (context, bodyConstraints) =>
                _contenidoConAsistente(_contenido(), bodyConstraints),
          ),
        );
      },
    );
  }
}

class _MenuLateral extends StatelessWidget {
  const _MenuLateral({
    required this.seleccionado,
    required this.compacto,
    required this.onSeleccionar,
  });

  final int seleccionado;
  final bool compacto;
  final ValueChanged<int> onSeleccionar;

  static const _items = [
    (Icons.inventory_2_outlined, 'Mudanzas'),
    (Icons.local_shipping_outlined, 'Vehículos'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compacto ? double.infinity : 226,
      color: const Color(0xFF1D3155),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 14, 22),
              child: Text(
                'Mudanzas',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compacto ? 26 : 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            for (var index = 0; index < _items.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                child: _MenuItem(
                  icon: _items[index].$1,
                  label: _items[index].$2,
                  seleccionado: seleccionado == index,
                  onTap: () => onSeleccionar(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.seleccionado,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = seleccionado
        ? const Color(0xFF2855AA)
        : const Color(0xFF9BAAC1);
    return Material(
      color: seleccionado ? const Color(0xFFE9EDFF) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: foreground),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
