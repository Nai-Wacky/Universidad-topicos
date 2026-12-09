import 'package:flutter/material.dart';

import '../models/servicio_mudanza.dart';
import '../services/mudanza_api.dart';

class VehiculosScreen extends StatefulWidget {
  const VehiculosScreen({super.key, required this.api});

  final MudanzaApi api;

  @override
  State<VehiculosScreen> createState() => _VehiculosScreenState();
}

class _VehiculosScreenState extends State<VehiculosScreen> {
  List<ServicioMudanza> _servicios = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarServicios();
  }

  Future<void> _cargarServicios() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final servicios = await widget.api.listarServicios();
      if (!mounted) return;
      setState(() {
        _servicios = servicios;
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

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vehículos de servicio',
            style: const TextStyle(
              color: Color(0xFF1D294F),
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_servicios.length} ${_servicios.length == 1 ? 'tipo' : 'tipos'} '
            '${_servicios.length == 1 ? 'de vehículo' : 'de vehículos'}',
            style: const TextStyle(color: Color(0xFF7C87A3), fontSize: 13),
          ),
          const SizedBox(height: 22),
          _contenido(),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return _MensajeVehiculos(
        icono: Icons.cloud_off_outlined,
        titulo: 'No se pudieron cargar los vehículos',
        mensaje: _error!,
        accion: TextButton.icon(
          onPressed: _cargarServicios,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }
    if (_servicios.isEmpty) {
      return const _MensajeVehiculos(
        icono: Icons.local_shipping_outlined,
        titulo: 'No hay vehículos disponibles',
        mensaje: 'El catálogo de servicios no contiene vehículos activos.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              for (final servicio in _servicios)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TarjetaVehiculo(servicio: servicio),
                ),
            ],
          );
        }

        return Container(
          key: const ValueKey('vehicles-table'),
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFDCE3F2)),
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const _FilaVehiculo(
                encabezado: true,
                celdas: [
                  'ID',
                  'Nombre',
                  'Volumen max.',
                  'Peso max.',
                  'Kilómetros max.',
                ],
              ),
              for (final servicio in _servicios)
                _FilaVehiculo(
                  celdas: [
                    servicio.id.toString(),
                    servicio.nombre,
                    _formatearNumero(servicio.volumenMaximoM3),
                    _formatearNumero(servicio.pesoMaximoKg),
                    _formatearNumero(servicio.distanciaMaximaKm),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FilaVehiculo extends StatelessWidget {
  const _FilaVehiculo({required this.celdas, this.encabezado = false});

  final List<String> celdas;
  final bool encabezado;

  static const _proporciones = [14, 28, 19, 17, 22];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE6EAF3))),
      ),
      child: Row(
        children: [
          for (var index = 0; index < celdas.length; index++)
            Expanded(
              flex: _proporciones[index],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Text(
                  celdas[index],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: encabezado
                        ? const Color(0xFF6D7896)
                        : const Color(0xFF293452),
                    fontSize: encabezado ? 13 : 14,
                    fontWeight: encabezado || index == 0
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

class _TarjetaVehiculo extends StatelessWidget {
  const _TarjetaVehiculo({required this.servicio});

  final ServicioMudanza servicio;

  @override
  Widget build(BuildContext context) {
    final datos = [
      ('Volumen max.', '${_formatearNumero(servicio.volumenMaximoM3)} m³'),
      ('Peso max.', '${_formatearNumero(servicio.pesoMaximoKg)} kg'),
      ('Kilómetros max.', '${_formatearNumero(servicio.distanciaMaximaKm)} km'),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDCE3F2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${servicio.id}. ${servicio.nombre}',
            style: const TextStyle(
              color: Color(0xFF293452),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final dato in datos)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      dato.$1,
                      style: const TextStyle(
                        color: Color(0xFF6D7896),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Text(
                    dato.$2,
                    style: const TextStyle(
                      color: Color(0xFF293452),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MensajeVehiculos extends StatelessWidget {
  const _MensajeVehiculos({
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
          Text(
            titulo,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF77819B)),
          ),
          if (accion != null) ...[const SizedBox(height: 10), accion!],
        ],
      ),
    );
  }
}

String _formatearNumero(double valor) {
  if (valor == valor.roundToDouble()) return valor.toInt().toString();
  return valor.toStringAsFixed(1);
}
