import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/mudanza.dart';

class MudanzaDetailScreen extends StatelessWidget {
  const MudanzaDetailScreen({
    super.key,
    required this.mudanza,
    required this.onBack,
  });

  final Mudanza mudanza;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final zona = mudanza.entrada['zona']?.toString() ?? 'local';
    return ColoredBox(
      color: const Color(0xFFF3F5FB),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compacto = constraints.maxWidth < 760;
          return SingleChildScrollView(
            padding: EdgeInsets.all(compacto ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: onBack,
                  style: TextButton.styleFrom(
                    foregroundColor: _azul,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.chevron_left, size: 18),
                  label: const Text('Volver a mudanzas'),
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mudanza ${mudanza.folio}',
                          style: const TextStyle(
                            color: _tinta,
                            fontSize: 26,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          mudanza.creadaEn == null
                              ? 'Fecha de registro no disponible'
                              : 'Registrada ${_fechaLarga(mudanza.creadaEn!)}',
                          style: const TextStyle(
                            color: _secundario,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    _Badge(text: 'Mudanza ${_nombreZona(zona)}'),
                  ],
                ),
                const SizedBox(height: 18),
                if (compacto)
                  Column(
                    children: [
                      _columnaIzquierda(),
                      const SizedBox(height: 16),
                      _columnaDerecha(),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 11, child: _columnaIzquierda()),
                      const SizedBox(width: 16),
                      Expanded(flex: 10, child: _columnaDerecha()),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _columnaIzquierda() => Column(
    children: [
      _RutaCard(mudanza: mudanza),
      const SizedBox(height: 14),
      _CondicionesCard(mudanza: mudanza),
      const SizedBox(height: 14),
      _PaquetesCard(mudanza: mudanza),
    ],
  );

  Widget _columnaDerecha() => Column(
    children: [
      _RecomendacionCard(mudanza: mudanza),
      const SizedBox(height: 14),
      _CotizacionCard(mudanza: mudanza),
    ],
  );
}

const _azul = Color(0xFF2855AA);
const _tinta = Color(0xFF202B4D);
const _secundario = Color(0xFF77819E);
const _borde = Color(0xFFDCE4F3);

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFEEF6FC),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: _azul,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: _borde),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: _tinta,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _RutaCard extends StatelessWidget {
  const _RutaCard({required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final origen = mudanza.entrada['origen'];
    final destino = mudanza.entrada['destino'];
    final coordenadaOrigen = _latLng(origen);
    final coordenadaDestino = _latLng(destino);
    return _DetailCard(
      title: 'Ruta',
      trailing: _Badge(text: '${mudanza.distanciaKm.toStringAsFixed(3)} km'),
      child: Column(
        children: [
          if (coordenadaOrigen != null && coordenadaDestino != null)
            SizedBox(
              height: 190,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: FlutterMap(
                  options: MapOptions(
                    initialCameraFit: CameraFit.coordinates(
                      coordinates: [coordenadaOrigen, coordenadaDestino],
                      padding: const EdgeInsets.all(40),
                      maxZoom: 15,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.mudanzas',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: coordenadaOrigen,
                          width: 42,
                          height: 48,
                          child: const _MarcadorRuta(
                            etiqueta: 'O',
                            color: Color(0xFF1B8E68),
                          ),
                        ),
                        Marker(
                          point: coordenadaDestino,
                          width: 42,
                          height: 48,
                          child: const _MarcadorRuta(
                            etiqueta: 'D',
                            color: Color(0xFFD45A52),
                          ),
                        ),
                      ],
                    ),
                    ExpandableAttributionLayer(
                      initialExpansionDuration: Duration.zero,
                      expandedBuilder: (_) => const Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              height: 120,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7FC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'No hay coordenadas disponibles para mostrar el mapa.',
                style: TextStyle(color: _secundario, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RutaPuntoTexto(
                  titulo: 'A · Origen',
                  coordenada: _coordenada(origen),
                  detalle: _direccion(mudanza.entrada, 'origen'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RutaPuntoTexto(
                  titulo: 'B · Destino',
                  coordenada: _coordenada(destino),
                  detalle: _direccion(mudanza.entrada, 'destino'),
                ),
              ),
            ],
          ),
          const Divider(height: 18, color: _borde),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Hora de inicio',
                  style: TextStyle(color: _secundario, fontSize: 12),
                ),
              ),
              Text(
                _hora(mudanza.entrada['hora_inicio']),
                style: const TextStyle(
                  color: _tinta,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MarcadorRuta extends StatelessWidget {
  const _MarcadorRuta({required this.etiqueta, required this.color});

  final String etiqueta;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
      ],
    ),
    child: Text(
      etiqueta,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _RutaPuntoTexto extends StatelessWidget {
  const _RutaPuntoTexto({
    required this.titulo,
    required this.coordenada,
    required this.detalle,
  });

  final String titulo;
  final String coordenada;
  final String detalle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        titulo,
        style: const TextStyle(
          color: _tinta,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        coordenada,
        style: const TextStyle(color: _secundario, fontSize: 12),
      ),
      const SizedBox(height: 2),
      Text(detalle, style: const TextStyle(color: _secundario, fontSize: 12)),
    ],
  );
}

class _CondicionesCard extends StatelessWidget {
  const _CondicionesCard({required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final entrada = mudanza.entrada;
    final datos = [
      ('Tipo de inmueble', _nombreValor(entrada['tipo_inmueble'])),
      ('Acceso a la calle', _nombreValor(entrada['acceso_calle'])),
      ('Tráfico', _nombreValor(entrada['trafico'])),
      ('Distancia de acarreo', '${_numero(entrada['distancia_acarreo_m'])} m'),
      (
        'Fragilidad',
        entrada['fragil_alto'] == 1 || entrada['fragil_alto'] == true
            ? 'Alta'
            : 'Normal',
      ),
      ('Requiere embalaje', _siNo(entrada['requiere_embalaje'])),
    ];
    return _DetailCard(
      title: 'Condiciones de la mudanza',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columnas = constraints.maxWidth < 360 ? 2 : 3;
          return Wrap(
            runSpacing: 12,
            children: [
              for (final (label, value) in datos)
                SizedBox(
                  width: constraints.maxWidth / columnas,
                  child: _DatoGrid(etiqueta: label, valor: value),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DatoGrid extends StatelessWidget {
  const _DatoGrid({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(color: _secundario, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          valor,
          style: const TextStyle(
            color: _tinta,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _PaquetesCard extends StatelessWidget {
  const _PaquetesCard({required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final paquetes = mudanza.entrada['paquetes'] is List
        ? (mudanza.entrada['paquetes'] as List)
              .whereType<Map>()
              .map((paquete) => Map<String, dynamic>.from(paquete))
              .toList()
        : <Map<String, dynamic>>[];
    final pesados = _numero(mudanza.entrada['num_objetos_pesados']);
    return _DetailCard(
      title: 'Paquetes',
      trailing: _Badge(text: '${paquetes.length} paquetes'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${mudanza.pesoKg.toStringAsFixed(0)} kg de peso total  ·  '
            '${mudanza.volumenM3.toStringAsFixed(2)} m³ de volumen total  ·  '
            '${pesados.toStringAsFixed(0)} objetos pesados',
            style: const TextStyle(
              color: _secundario,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (paquetes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'No hay información de paquetes.',
                style: TextStyle(color: _secundario, fontSize: 12),
              ),
            )
          else ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 420) {
                  return Column(
                    children: [
                      for (var index = 0; index < paquetes.length; index++)
                        _PaqueteCompacto(
                          index: index,
                          paquete: paquetes[index],
                        ),
                    ],
                  );
                }
                return _TablaPaquetes(paquetes: paquetes);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _TablaPaquetes extends StatelessWidget {
  const _TablaPaquetes({required this.paquetes});

  final List<Map<String, dynamic>> paquetes;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Table(
      columnWidths: const {
        0: FlexColumnWidth(1.05),
        1: FlexColumnWidth(0.65),
        2: FlexColumnWidth(1.55),
        3: FlexColumnWidth(0.6),
      },
      border: TableBorder.all(color: _borde, width: 0.7),
      children: [
        _filaTabla([
          'Paquete',
          'Peso',
          'Largo × alto × ancho',
          'Volumen',
        ], encabezado: true),
        for (var index = 0; index < paquetes.length; index++)
          _filaTabla([
            paquetes[index]['nombre']?.toString() ?? 'Paquete ${index + 1}',
            '${_numero(paquetes[index]['peso_kg']).toStringAsFixed(0)} kg',
            '${_numero(paquetes[index]['largo_cm']).toStringAsFixed(0)} × '
                '${_numero(paquetes[index]['alto_cm']).toStringAsFixed(0)} × '
                '${_numero(paquetes[index]['ancho_cm']).toStringAsFixed(0)} cm',
            '${_numero(paquetes[index]['volumen_m3']).toStringAsFixed(1)} m³',
          ]),
      ],
    ),
  );

  TableRow _filaTabla(List<String> values, {bool encabezado = false}) =>
      TableRow(
        decoration: BoxDecoration(
          color: encabezado ? const Color(0xFFF0F7FC) : Colors.white,
        ),
        children: [
          for (final value in values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              child: Text(
                value,
                style: TextStyle(
                  color: encabezado ? _secundario : _tinta,
                  fontSize: 11,
                  fontWeight: encabezado ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
        ],
      );
}

class _PaqueteCompacto extends StatelessWidget {
  const _PaqueteCompacto({required this.index, required this.paquete});

  final int index;
  final Map<String, dynamic> paquete;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F9FD),
      border: Border.all(color: _borde),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          paquete['nombre']?.toString() ?? 'Paquete ${index + 1}',
          style: const TextStyle(
            color: _tinta,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Peso: ${_numero(paquete['peso_kg']).toStringAsFixed(0)} kg  ·  '
          '${_numero(paquete['largo_cm']).toStringAsFixed(0)} × '
          '${_numero(paquete['alto_cm']).toStringAsFixed(0)} × '
          '${_numero(paquete['ancho_cm']).toStringAsFixed(0)} cm  ·  '
          '${_numero(paquete['volumen_m3']).toStringAsFixed(1)} m³',
          style: const TextStyle(color: _secundario, fontSize: 11),
        ),
      ],
    ),
  );
}

class _RecomendacionCard extends StatelessWidget {
  const _RecomendacionCard({required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final recomendacion = mudanza.recomendacion;
    final servicio = mudanza.servicio;
    final ranking = recomendacion['ranking'] is List
        ? (recomendacion['ranking'] as List).whereType<Map>().toList()
        : const <Map>[];
    final clave =
        servicio['clave']?.toString() ??
        recomendacion['servicio']?.toString() ??
        '';
    final confianza = recomendacion['confianza'];
    final confianzaTexto = confianza is num
        ? '${(confianza * 100).toStringAsFixed(1)}% de confianza'
        : 'Confianza no disponible';
    final descripcion = servicio['descripcion']?.toString();
    return _DetailCard(
      title: 'Servicio recomendado',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF7FAFE),
              border: Border.all(color: const Color(0xFF6592FF)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        servicio['nombre']?.toString() ??
                            _nombreServicio(clave),
                        style: const TextStyle(
                          color: _tinta,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _Badge(text: confianzaTexto),
                  ],
                ),
                if (descripcion != null && descripcion.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    descripcion,
                    style: const TextStyle(color: _secundario, fontSize: 12),
                  ),
                ],
                const Divider(height: 18, color: _borde),
                Row(
                  children: [
                    _Capacidad(
                      etiqueta: 'Volumen máx.',
                      valor: _capacidad(servicio['capacidad_volumen_m3'], 'm³'),
                    ),
                    _Capacidad(
                      etiqueta: 'Peso máx.',
                      valor: _capacidad(servicio['capacidad_peso_kg'], 'kg'),
                    ),
                    _Capacidad(
                      etiqueta: 'Distancia máx.',
                      valor: _capacidad(servicio['distancia_maxima_km'], 'km'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (ranking.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'Otras opciones',
                    style: TextStyle(
                      color: _tinta,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  'Confianza',
                  style: TextStyle(color: _secundario, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 5),
            for (final opcion in ranking)
              if (opcion['servicio']?.toString() != clave)
                _OpcionRanking(opcion: opcion),
            const SizedBox(height: 6),
            Text(
              recomendacion['corregido'] == true
                  ? 'Recomendación ajustada por reglas de viabilidad'
                  : 'Recomendación sin corrección',
              style: const TextStyle(color: _secundario, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class _Capacidad extends StatelessWidget {
  const _Capacidad({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(color: _secundario, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          valor,
          style: const TextStyle(
            color: _tinta,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _OpcionRanking extends StatelessWidget {
  const _OpcionRanking({required this.opcion});

  final Map opcion;

  @override
  Widget build(BuildContext context) {
    final confianza = opcion['confianza'];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: _borde),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _nombreServicio(opcion['servicio']?.toString() ?? ''),
              style: const TextStyle(color: _tinta, fontSize: 11),
            ),
          ),
          Text(
            confianza is num ? '${(confianza * 100).toStringAsFixed(1)}%' : '—',
            style: const TextStyle(
              color: _secundario,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CotizacionCard extends StatelessWidget {
  const _CotizacionCard({required this.mudanza});

  final Mudanza mudanza;

  @override
  Widget build(BuildContext context) {
    final cotizacion = mudanza.cotizacion;
    final desglose = cotizacion?['desglose'] is Map
        ? Map<String, dynamic>.from(cotizacion!['desglose'] as Map)
        : const <String, dynamic>{};
    return _DetailCard(
      title: 'Cotización',
      child: Column(
        children: [
          const _FilaCotizacion(
            concepto: 'Concepto',
            importe: 'Importe (MXN)',
            encabezado: true,
          ),
          if (cotizacion == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Cotización no disponible para esta solicitud.',
                style: TextStyle(color: _secundario, fontSize: 12),
              ),
            )
          else ...[
            for (final concepto in desglose.entries)
              _FilaCotizacion(
                concepto: _conceptosCotizacion[concepto.key] ?? concepto.key,
                importe: _monto(concepto.value),
              ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF6FC),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total cotizado',
                      style: TextStyle(
                        color: _tinta,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_monto(cotizacion['total_mxn'])} MXN',
                    style: const TextStyle(
                      color: _azul,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilaCotizacion extends StatelessWidget {
  const _FilaCotizacion({
    required this.concepto,
    required this.importe,
    this.encabezado = false,
  });

  final String concepto;
  final String importe;
  final bool encabezado;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _borde, width: 0.7)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            concepto,
            style: TextStyle(
              color: encabezado ? _tinta : _secundario,
              fontSize: 11,
              fontWeight: encabezado ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          importe,
          style: TextStyle(
            color: encabezado ? _tinta : _tinta,
            fontSize: 11,
            fontWeight: encabezado ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

const _conceptosCotizacion = {
  'base_unidad_cuadrilla': 'Unidad y cuadrilla',
  'traslado_km': 'Traslado por distancia',
  'carga_descarga_volumen': 'Carga y descarga por volumen',
  'objetos_pesados': 'Objetos pesados',
  'pisos_sin_elevador': 'Pisos sin elevador',
  'acarreo_largo': 'Acarreo largo',
  'embalaje': 'Embalaje',
  'manejo_fragil': 'Manejo de carga frágil',
  'foraneo_casetas_viaticos': 'Servicio foráneo, casetas y viáticos',
};

const _nombresServicios = {
  'van_2p': 'Van + 2 personas',
  'camion_3_5t_3p': 'Camión 3.5 t + 3 personas',
  'camion_5t_4p': 'Camión 5 t + 4 personas',
  'torton_6p': 'Tortón + 6 personas',
};

String _nombreServicio(String clave) => _nombresServicios[clave] ?? clave;

String _nombreZona(String zona) => zona == 'foranea' ? 'foránea' : 'local';

String _nombreValor(dynamic valor) {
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
  if (valor == null) return '—';
  return nombres[valor.toString()] ?? valor.toString();
}

String _siNo(dynamic valor) => valor == 1 || valor == true ? 'Sí' : 'No';

String _capacidad(dynamic valor, String unidad) =>
    valor is num ? '${valor.toStringAsFixed(0)} $unidad' : '—';

double _numero(dynamic valor) {
  if (valor is num) return valor.toDouble();
  return double.tryParse(valor?.toString() ?? '') ?? 0;
}

String _monto(dynamic valor) =>
    valor is num ? '\$${valor.toStringAsFixed(2)}' : '—';

String _coordenada(dynamic valor) {
  final coordenada = _latLng(valor);
  if (coordenada == null) return 'Coordenadas no disponibles';
  return '${coordenada.latitude.toStringAsFixed(6)}, '
      '${coordenada.longitude.toStringAsFixed(6)}';
}

LatLng? _latLng(dynamic valor) {
  if (valor is! Map) return null;
  final lat = double.tryParse(valor['lat']?.toString() ?? '');
  final lng = double.tryParse(valor['lng']?.toString() ?? '');
  if (lat == null ||
      lng == null ||
      !lat.isFinite ||
      !lng.isFinite ||
      lat < -90 ||
      lat > 90 ||
      lng < -180 ||
      lng > 180) {
    return null;
  }
  return LatLng(lat, lng);
}

String _direccion(Map<String, dynamic> entrada, String extremo) {
  final piso = _numero(entrada['piso_$extremo']).toInt();
  final elevador = entrada['elevador_$extremo'] == 1
      ? 'Con elevador'
      : 'Sin elevador';
  return 'Piso $piso · $elevador';
}

String _hora(dynamic valor) =>
    '${_numero(valor).toInt().toString().padLeft(2, '0')}:00';

String _fechaLarga(DateTime fecha) {
  const meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  final local = fecha.toLocal();
  final hora = local.hour.toString().padLeft(2, '0');
  final minuto = local.minute.toString().padLeft(2, '0');
  final offset = local.timeZoneOffset;
  final signo = offset.isNegative ? '-' : '+';
  final horasOffset = offset.inHours.abs().toString().padLeft(2, '0');
  final minutosOffset = (offset.inMinutes.abs() % 60).toString().padLeft(
    2,
    '0',
  );
  final zona = minutosOffset == '00'
      ? 'UTC$signo${offset.inHours.abs()}'
      : 'UTC$signo$horasOffset:$minutosOffset';
  return 'el ${local.day} de ${meses[local.month - 1]} de ${local.year} '
      'a las $hora:$minuto ($zona)';
}
