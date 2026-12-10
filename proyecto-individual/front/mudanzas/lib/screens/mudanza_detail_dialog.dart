import 'package:flutter/material.dart';

import '../models/mudanza.dart';

class MudanzaDetailDialog extends StatelessWidget {
  const MudanzaDetailDialog({super.key, required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final recomendacion = mudanza.recomendacion;
    final cotizacion = mudanza.cotizacion;
    final desglose = cotizacion?['desglose'] is Map
        ? Map<String, dynamic>.from(cotizacion!['desglose'] as Map)
        : const <String, dynamic>{};
    final ranking = recomendacion['ranking'] is List
        ? (recomendacion['ranking'] as List).whereType<Map>().toList()
        : const <Map>[];
    return Dialog(
      backgroundColor: const Color(0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 780),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detalle de mudanza',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          mudanza.folio,
                          style: const TextStyle(
                            color: Color(0xFF2855AA),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _SeccionDetalle(
                    titulo: 'Resumen y recomendación',
                    children: [
                      _DatoDetalle(
                        'Servicio',
                        mudanza.servicio['nombre']?.toString() ?? '—',
                      ),
                      _DatoDetalle(
                        'Volumen total',
                        '${mudanza.volumenM3.toStringAsFixed(2)} m³',
                      ),
                      _DatoDetalle(
                        'Peso total',
                        '${mudanza.pesoKg.toStringAsFixed(1)} kg',
                      ),
                      _DatoDetalle(
                        'Objetos pesados (>60 kg)',
                        '${mudanza.entrada['num_objetos_pesados'] ?? 0}',
                      ),
                      _DatoDetalle(
                        'Distancia de ruta',
                        '${mudanza.distanciaKm.toStringAsFixed(2)} km',
                      ),
                      _DatoDetalle(
                        'Confianza',
                        recomendacion['confianza'] is num
                            ? '${((recomendacion['confianza'] as num) * 100).round()}%'
                            : '—',
                      ),
                      _DatoDetalle(
                        'Ajustada por reglas',
                        recomendacion['corregido'] == true ? 'Sí' : 'No',
                      ),
                      if (mudanza.creadaEn != null)
                        _DatoDetalle(
                          'Fecha de registro',
                          _formatearFecha(mudanza.creadaEn!),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SeccionDetalle(
                    titulo: 'Cotización estimada (MXN)',
                    children: [
                      if (cotizacion == null)
                        const _DatoDetalle(
                          'Estado',
                          'No disponible para esta solicitud',
                        )
                      else ...[
                        _DatoDetalle(
                          'Total estimado',
                          _formatearMonto(cotizacion['total_mxn']),
                        ),
                        for (final concepto in desglose.entries)
                          _DatoDetalle(
                            _conceptosCotizacion[concepto.key] ?? concepto.key,
                            _formatearMonto(concepto.value),
                          ),
                      ],
                    ],
                  ),
                  if (ranking.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _SeccionDetalle(
                      titulo: 'Ranking de alternativas',
                      children: [
                        for (final alternativa in ranking)
                          _DatoDetalle(
                            alternativa['servicio']?.toString() ?? 'Servicio',
                            alternativa['confianza'] is num
                                ? '${((alternativa['confianza'] as num) * 100).round()}%'
                                : '—',
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  _SeccionDetalle(
                    titulo: 'Datos de la mudanza',
                    children: [
                      for (final campo in _camposEntrada.entries)
                        if (mudanza.entrada.containsKey(campo.key))
                          _DatoDetalle(
                            campo.value,
                            _formatearEntrada(
                              campo.key,
                              mudanza.entrada[campo.key],
                            ),
                          ),
                      if (mudanza.entrada['origen'] is Map)
                        _DatoDetalle(
                          'Origen',
                          _formatearCoordenada(mudanza.entrada['origen']),
                        ),
                      if (mudanza.entrada['destino'] is Map)
                        _DatoDetalle(
                          'Destino',
                          _formatearCoordenada(mudanza.entrada['destino']),
                        ),
                    ],
                  ),
                  if (mudanza.entrada['paquetes'] is List &&
                      (mudanza.entrada['paquetes'] as List).isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _SeccionDetalle(
                      titulo: 'Paquetes',
                      children: [
                        for (final paquete
                            in mudanza.entrada['paquetes'] as List)
                          if (paquete is Map)
                            _DatoDetalle(
                              paquete['nombre']?.toString() ?? 'Paquete',
                              '${paquete['peso_kg']} kg · ${paquete['largo_cm']} × '
                              '${paquete['alto_cm']} × ${paquete['ancho_cm']} cm',
                            ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _camposEntrada = {
  'tipo_inmueble': 'Tipo de inmueble',
  'acceso_calle': 'Acceso a la calle',
  'zona': 'Zona',
  'trafico': 'Tráfico',
  'piso_origen': 'Piso de origen',
  'piso_destino': 'Piso de destino',
  'elevador_origen': 'Elevador en origen',
  'elevador_destino': 'Elevador en destino',
  'distancia_acarreo_m': 'Distancia de acarreo',
  'hora_inicio': 'Hora de inicio',
  'fragil_alto': 'Paquetes frágiles',
  'requiere_embalaje': 'Requiere embalaje',
};

String _formatearEntrada(String campo, dynamic valor) {
  if (campo == 'elevador_origen' ||
      campo == 'elevador_destino' ||
      campo == 'fragil_alto' ||
      campo == 'requiere_embalaje') {
    return valor == 1 ? 'Sí' : 'No';
  }
  if (campo == 'piso_origen' || campo == 'piso_destino') {
    final piso = valor is num
        ? valor.toInt()
        : int.tryParse(valor.toString()) ?? 0;
    if (piso == 0) return 'Planta baja';
    if (piso == 1) return '1er piso';
    return '$piso° piso';
  }
  if (campo == 'hora_inicio') {
    final hora = valor is num
        ? valor.toInt()
        : int.tryParse(valor.toString()) ?? 0;
    return '${hora.toString().padLeft(2, '0')}:00';
  }
  if (campo == 'distancia_acarreo_m') return '$valor m';

  const nombres = {
    'estudio': 'Estudio',
    'departamento': 'Departamento',
    'casa_chica': 'Casa chica',
    'casa_grande': 'Casa grande',
    'oficina': 'Oficina',
    'amplia': 'Amplia',
    'angosta': 'Angosta',
    'privada_restringida': 'Privada restringida',
    'local': 'Local',
    'foranea': 'Foránea',
    'bajo': 'Bajo',
    'medio': 'Medio',
    'alto': 'Alto',
  };
  return nombres[valor] ?? valor?.toString() ?? '—';
}

const _conceptosCotizacion = {
  'base_unidad_cuadrilla': 'Tarifa base',
  'traslado_km': 'Traslado por kilómetro',
  'carga_descarga_volumen': 'Carga y descarga por volumen',
  'objetos_pesados': 'Objetos pesados',
  'pisos_sin_elevador': 'Pisos sin elevador',
  'acarreo_largo': 'Acarreo mayor a 20 m',
  'embalaje': 'Embalaje',
  'manejo_fragil': 'Manejo de objetos frágiles',
  'foraneo_casetas_viaticos': 'Casetas y viáticos (foránea)',
};

String _formatearMonto(dynamic valor) =>
    valor is num ? '\$${valor.toStringAsFixed(2)} MXN' : '—';

String _formatearCoordenada(dynamic valor) {
  if (valor is! Map) return '—';
  return '${valor['lat']}, ${valor['lng']}';
}

String _formatearFecha(DateTime fecha) {
  final local = fecha.toLocal();
  final dia = local.day.toString().padLeft(2, '0');
  final mes = local.month.toString().padLeft(2, '0');
  final hora = local.hour.toString().padLeft(2, '0');
  final minuto = local.minute.toString().padLeft(2, '0');
  return '$dia/$mes/${local.year} $hora:$minuto';
}

class _SeccionDetalle extends StatelessWidget {
  const _SeccionDetalle({required this.titulo, required this.children});

  final String titulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE0E6F2)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _DatoDetalle extends StatelessWidget {
  const _DatoDetalle(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              etiqueta,
              style: const TextStyle(color: Color(0xFF707B96)),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              valor,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Color(0xFF253252),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
