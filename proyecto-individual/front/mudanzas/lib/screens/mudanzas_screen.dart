import 'package:flutter/material.dart';

import '../models/mudanza.dart';
import '../services/mudanza_api.dart';
import 'mudanza_detail_dialog.dart';
import 'nueva_mudanza_dialog.dart';

class MudanzasScreen extends StatefulWidget {
  const MudanzasScreen({super.key, required this.api});

  final MudanzaApi api;

  @override
  State<MudanzasScreen> createState() => _MudanzasScreenState();
}

class _MudanzasScreenState extends State<MudanzasScreen> {
  final _busqueda = TextEditingController();
  List<Mudanza> _mudanzas = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarMudanzas();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarMudanzas() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final mudanzas = await widget.api.listarMudanzas();
      if (!mounted) return;
      setState(() {
        _mudanzas = mudanzas;
        _cargando = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _cargando = false;
      });
    }
  }

  List<Mudanza> get _filtradas {
    final folio = _busqueda.text.trim().toLowerCase();
    if (folio.isEmpty) return _mudanzas;
    return _mudanzas.where((mudanza) => mudanza.folio.toLowerCase().contains(folio)).toList();
  }

  Future<void> _nuevaMudanza() async {
    final creada = await showDialog<Mudanza>(
      context: context,
      barrierDismissible: false,
      builder: (context) => NuevaMudanzaDialog(api: widget.api),
    );
    if (creada == null || !mounted) return;

    await _cargarMudanzas();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline, color: Color(0xFF2855AA), size: 38),
        title: const Text('Mudanza registrada'),
        content: _ResultadoMudanza(creada: creada),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mudanzas = _filtradas;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mudanzas activas',
                      style: TextStyle(
                        color: Color(0xFF1D294F),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_mudanzas.length} ${_mudanzas.length == 1 ? 'mudanza' : 'mudanzas'}',
                      style: const TextStyle(color: Color(0xFF7C87A3), fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _nuevaMudanza,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nueva mudanza'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2855AA),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 320,
            child: TextField(
              controller: _busqueda,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Buscar por folio',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF7C87A3)),
                suffixIcon: _busqueda.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: () {
                          _busqueda.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _contenidoLista(mudanzas),
        ],
      ),
    );
  }

  Widget _contenidoLista(List<Mudanza> mudanzas) {
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _MensajeLista(
        icono: Icons.cloud_off_outlined,
        titulo: 'No se pudieron cargar las mudanzas',
        mensaje: _error!,
        accion: TextButton.icon(
          onPressed: _cargarMudanzas,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }
    if (mudanzas.isEmpty) {
      return _MensajeLista(
        icono: _busqueda.text.isEmpty ? Icons.inventory_2_outlined : Icons.search_off,
        titulo: _busqueda.text.isEmpty ? 'Aún no hay mudanzas' : 'No se encontraron resultados',
        mensaje: _busqueda.text.isEmpty
            ? 'Crea una mudanza para obtener una recomendación.'
            : 'Prueba con otro folio.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              for (final mudanza in mudanzas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TarjetaMudanza(
                    mudanza: mudanza,
                    onTap: () => _abrirDetalle(context, mudanza),
                  ),
                ),
            ],
          );
        }

        return Container(
          key: const ValueKey('mudanzas-table'),
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFDCE3F2)),
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const _FilaTabla(
                encabezado: true,
                celdas: [
                  'Folio',
                  'Volumen (m³)',
                  'Peso (kg)',
                  'Distancia (km)',
                  'Recomendación',
                  'Costo (MXN)',
                ],
              ),
              for (final mudanza in mudanzas)
                _FilaMudanza(
                  mudanza: mudanza,
                  onTap: () => _abrirDetalle(context, mudanza),
                ),
            ],
          ),
        );
      },
    );
  }

  void _abrirDetalle(BuildContext context, Mudanza mudanza) {
    showDialog<void>(
      context: context,
      builder: (context) => MudanzaDetailDialog(mudanza: mudanza),
    );
  }
}

class _FilaMudanza extends StatelessWidget {
  const _FilaMudanza({required this.mudanza, required this.onTap});

  final Mudanza mudanza;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final recomendacion = mudanza.servicio['nombre']?.toString() ??
        mudanza.recomendacion['servicio']?.toString() ??
        'Sin recomendación';
    return InkWell(
      onTap: onTap,
      child: _FilaTabla(
        celdas: [
          mudanza.folio,
          mudanza.volumenM3.toStringAsFixed(2),
          mudanza.pesoKg.toStringAsFixed(1),
          mudanza.distanciaKm.toStringAsFixed(2),
          recomendacion,
          mudanza.totalCotizacionMxn == null
              ? '—'
              : '\$${mudanza.totalCotizacionMxn!.toStringAsFixed(2)}',
        ],
        primeraEnNegrita: true,
      ),
    );
  }
}

class _FilaTabla extends StatelessWidget {
  const _FilaTabla({
    required this.celdas,
    this.encabezado = false,
    this.primeraEnNegrita = false,
  });

  final List<String> celdas;
  final bool encabezado;
  final bool primeraEnNegrita;

  static const _proporciones = [18, 13, 12, 14, 25, 18];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: encabezado ? const Color(0xFFFCFCFE) : Colors.white,
        border: encabezado
            ? const Border(bottom: BorderSide(color: Color(0xFFE6EAF3)))
            : const Border(bottom: BorderSide(color: Color(0xFFE6EAF3))),
      ),
      child: Row(
        children: [
          for (var index = 0; index < celdas.length; index++)
            Expanded(
              flex: _proporciones[index],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Text(
                  celdas[index],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: encabezado ? const Color(0xFF6D7896) : const Color(0xFF293452),
                    fontSize: encabezado ? 11 : 12,
                    fontWeight: encabezado || (primeraEnNegrita && index == 0)
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaMudanza extends StatelessWidget {
  const _TarjetaMudanza({required this.mudanza, required this.onTap});

  final Mudanza mudanza;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final recomendacion = mudanza.servicio['nombre']?.toString() ??
        mudanza.recomendacion['servicio']?.toString() ??
        'Sin recomendación';
    final datos = [
      ('Volumen', '${mudanza.volumenM3.toStringAsFixed(2)} m³'),
      ('Peso', '${mudanza.pesoKg.toStringAsFixed(1)} kg'),
      ('Distancia', '${mudanza.distanciaKm.toStringAsFixed(2)} km'),
      ('Recomendación', recomendacion),
      (
        'Cotización',
        mudanza.totalCotizacionMxn == null
            ? 'No disponible'
            : '\$${mudanza.totalCotizacionMxn!.toStringAsFixed(2)} MXN',
      ),
    ];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFDCE3F2)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mudanza.folio,
                style: const TextStyle(
                  color: Color(0xFF293452),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final dato in datos)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 112,
                        child: Text(
                          dato.$1,
                          style: const TextStyle(color: Color(0xFF6D7896), fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          dato.$2,
                          style: const TextStyle(color: Color(0xFF293452), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MensajeLista extends StatelessWidget {
  const _MensajeLista({
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.accion,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFDCE3F2)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icono, size: 38, color: const Color(0xFF8A96B0)),
          const SizedBox(height: 12),
          Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF77819B))),
          if (accion != null) ...[const SizedBox(height: 10), accion!],
        ],
      ),
    );
  }
}

class _ResultadoMudanza extends StatelessWidget {
  const _ResultadoMudanza({required this.creada});

  final Mudanza creada;

  @override
  Widget build(BuildContext context) {
    final servicio = creada.servicio['nombre']?.toString() ?? 'Servicio recomendado';
    final confianza = creada.recomendacion['confianza'];
    final confianzaTexto = confianza is num ? '${(confianza * 100).round()}%' : '—';
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Folio: ${creada.folio}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Text('Recomendación: $servicio'),
          Text('Confianza del modelo: $confianzaTexto'),
          if (creada.totalCotizacionMxn != null) ...[
            const SizedBox(height: 8),
            Text(
              'Cotización estimada: '
              '\$${creada.totalCotizacionMxn!.toStringAsFixed(2)} MXN',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          if (creada.recomendacion['corregido'] == true)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Las reglas de viabilidad ajustaron la primera opción del modelo.'),
            ),
        ],
      ),
    );
  }
}
