import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/mudanza_api.dart';

class NuevaMudanzaDialog extends StatefulWidget {
  const NuevaMudanzaDialog({super.key, required this.api});

  final MudanzaApi api;

  @override
  State<NuevaMudanzaDialog> createState() => _NuevaMudanzaDialogState();
}

class _NuevaMudanzaDialogState extends State<NuevaMudanzaDialog> {
  final _peso = TextEditingController();
  final _largo = TextEditingController();
  final _alto = TextEditingController();
  final _ancho = TextEditingController();
  final _acarreo = TextEditingController(text: '15');
  final _hora = TextEditingController(text: '9');
  final _formKey = GlobalKey<FormState>();
  final List<_Paquete> _paquetes = [];

  String _tipoInmueble = 'estudio';
  String _acceso = 'angosta';
  String _zona = 'centro';
  String _clima = 'despejado';
  String _urgencia = 'programada';
  String _trafico = 'medio';
  int _pisoOrigen = 1;
  int _pisoDestino = 1;
  bool _elevadorOrigen = false;
  bool _elevadorDestino = false;
  bool _fragiles = false;
  bool _embalaje = false;
  bool _calculandoRuta = false;
  bool _guardando = false;
  String? _errorRuta;
  String? _errorGuardado;
  LatLng? _origen;
  LatLng? _destino;
  double? _distanciaKm;
  int _siguientePaquete = 1;
  int _solicitudRuta = 0;
  bool _seleccionandoOrigen = true;

  static const _centroMapa = LatLng(19.7006, -101.1844);

  @override
  void dispose() {
    _peso.dispose();
    _largo.dispose();
    _alto.dispose();
    _ancho.dispose();
    _acarreo.dispose();
    _hora.dispose();
    super.dispose();
  }

  double get _pesoTotal =>
      _paquetes.fold(0, (suma, paquete) => suma + paquete.pesoKg);
  double get _volumenTotal =>
      _paquetes.fold(0, (suma, paquete) => suma + paquete.volumenM3);
  int get _objetosPesados =>
      _paquetes.where((paquete) => paquete.pesoKg > 60).length;

  void _agregarPaquete() {
    final peso = double.tryParse(_peso.text.replaceAll(',', '.'));
    final largo = double.tryParse(_largo.text.replaceAll(',', '.'));
    final alto = double.tryParse(_alto.text.replaceAll(',', '.'));
    final ancho = double.tryParse(_ancho.text.replaceAll(',', '.'));
    if (peso == null ||
        largo == null ||
        alto == null ||
        ancho == null ||
        !peso.isFinite ||
        !largo.isFinite ||
        !alto.isFinite ||
        !ancho.isFinite ||
        peso < 0 ||
        largo <= 0 ||
        alto <= 0 ||
        ancho <= 0) {
      _mostrarError('Ingresa un peso válido y dimensiones mayores que cero.');
      return;
    }

    setState(() {
      _paquetes.add(
        _Paquete(
          nombre: 'Paquete $_siguientePaquete',
          pesoKg: peso,
          largoCm: largo,
          altoCm: alto,
          anchoCm: ancho,
        ),
      );
      _siguientePaquete++;
      _peso.clear();
      _largo.clear();
      _alto.clear();
      _ancho.clear();
    });
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  void _seleccionarPunto(LatLng punto) {
    setState(() {
      if (_seleccionandoOrigen) {
        _origen = punto;
      } else {
        _destino = punto;
      }
      _distanciaKm = null;
      _errorRuta = null;
    });
    if (_origen != null && _destino != null) {
      _calcularRuta();
    }
  }

  Future<void> _calcularRuta() async {
    final origen = _origen;
    final destino = _destino;
    if (origen == null || destino == null) return;
    final requestId = ++_solicitudRuta;
    setState(() {
      _calculandoRuta = true;
      _errorRuta = null;
      _distanciaKm = null;
    });
    try {
      final distanciaKm = await widget.api.calcularDistancia(origen, destino);
      if (!mounted || requestId != _solicitudRuta) return;
      setState(() {
        _distanciaKm = distanciaKm;
        _calculandoRuta = false;
      });
    } on Exception catch (error) {
      if (!mounted || requestId != _solicitudRuta) return;
      setState(() {
        _errorRuta = error.toString();
        _calculandoRuta = false;
      });
    }
  }

  Future<void> _crearMudanza() async {
    if (!_formKey.currentState!.validate()) return;
    if (_paquetes.isEmpty) {
      _mostrarError('Agrega al menos un paquete para calcular volumen y peso.');
      return;
    }
    if (_origen == null || _destino == null) {
      _mostrarError('Selecciona el origen y el destino en el mapa.');
      return;
    }
    if (_distanciaKm == null) {
      _mostrarError(
        _errorRuta ?? 'Espera a que se calcule la distancia de la ruta.',
      );
      return;
    }

    setState(() {
      _guardando = true;
      _errorGuardado = null;
    });
    final entrada = <String, dynamic>{
      'volumen_m3': double.parse(_volumenTotal.toStringAsFixed(4)),
      'peso_total_kg': double.parse(_pesoTotal.toStringAsFixed(2)),
      'num_objetos_pesados': _objetosPesados,
      'distancia_km': _distanciaKm!,
      'piso_origen': _pisoOrigen,
      'piso_destino': _pisoDestino,
      'elevador_origen': _elevadorOrigen ? 1 : 0,
      'elevador_destino': _elevadorDestino ? 1 : 0,
      'distancia_acarreo_m': double.parse(_acarreo.text),
      'fragil_alto': _fragiles ? 1 : 0,
      'requiere_embalaje': _embalaje ? 1 : 0,
      'hora_inicio': int.parse(_hora.text),
      'tipo_inmueble': _tipoInmueble,
      'acceso_calle': _acceso,
      'zona': _zona,
      'clima': _clima,
      'urgencia': _urgencia,
      'trafico': _trafico,
      'origen': {'lat': _origen!.latitude, 'lng': _origen!.longitude},
      'destino': {'lat': _destino!.latitude, 'lng': _destino!.longitude},
      'paquetes': [
        for (final paquete in _paquetes)
          {
            'nombre': paquete.nombre,
            'peso_kg': paquete.pesoKg,
            'largo_cm': paquete.largoCm,
            'alto_cm': paquete.altoCm,
            'ancho_cm': paquete.anchoCm,
            'volumen_m3': paquete.volumenM3,
          },
      ],
    };

    try {
      final mudanza = await widget.api.crearMudanza(entrada);
      if (mounted) Navigator.pop(context, mudanza);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _errorGuardado = error.toString();
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: const Color(0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: size.width < 600 ? 8 : 24,
        vertical: size.height < 700 ? 8 : 24,
      ),
      child: SizedBox(
        width: size.width < 1100 ? size.width : 1050,
        height: size.height * 0.94,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 14, 14),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Nueva mudanza',
                      style: TextStyle(
                        color: Color(0xFF1D294F),
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _guardando ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 26),
                  children: [
                    const Text('Datos de la mudanza', style: _tituloSeccion),
                    const SizedBox(height: 16),
                    const Text('Lista de paquetes', style: _etiqueta),
                    const SizedBox(height: 8),
                    _tablaPaquetes(),
                    const SizedBox(height: 14),
                    _resumenPaquetes(),
                    const SizedBox(height: 16),
                    _camposNuevoPaquete(),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: FilledButton.icon(
                        onPressed: _agregarPaquete,
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar paquete'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 20,
                      runSpacing: 4,
                      children: [
                        _check(
                          'Hay paquetes frágiles',
                          _fragiles,
                          (value) => _fragiles = value,
                        ),
                        _check(
                          'Los paquetes requieren embalaje',
                          _embalaje,
                          (value) => _embalaje = value,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _camposPisosYAcceso(),
                    const SizedBox(height: 12),
                    _camposInmueble(),
                    const SizedBox(height: 12),
                    _camposOperacion(),
                    const SizedBox(height: 20),
                    _mapaRutas(),
                    if (_errorGuardado != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBanner(mensaje: _errorGuardado!),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _guardando
                          ? null
                          : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton.icon(
                      onPressed: _guardando ? null : _crearMudanza,
                      icon: _guardando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add),
                      label: Text(_guardando ? 'Creando...' : 'Crear mudanza'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tablaPaquetes() {
    if (_paquetes.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFDCE3F2)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'Aún no se han agregado paquetes',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF7C87A3), fontSize: 14),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              for (var index = 0; index < _paquetes.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _TarjetaPaquete(
                    paquete: _paquetes[index],
                    onEliminar: () => setState(() => _paquetes.removeAt(index)),
                  ),
                ),
            ],
          );
        }

        return Container(
          key: const ValueKey('package-table'),
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFDCE3F2)),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const _FilaPaquete(
                celdas: [
                  'Paquete',
                  'Peso (kg)',
                  'Largo (cm)',
                  'Alto (cm)',
                  'Ancho (cm)',
                  '',
                ],
                encabezado: true,
              ),
              for (var index = 0; index < _paquetes.length; index++)
                _FilaPaquete(
                  celdas: [
                    _paquetes[index].nombre,
                    _paquetes[index].pesoKg.toStringAsFixed(1),
                    _paquetes[index].largoCm.toStringAsFixed(1),
                    _paquetes[index].altoCm.toStringAsFixed(1),
                    _paquetes[index].anchoCm.toStringAsFixed(1),
                    '',
                  ],
                  onEliminar: () => setState(() => _paquetes.removeAt(index)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _resumenPaquetes() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _PillResumen(
          etiqueta: 'Volumen',
          valor: '${_volumenTotal.toStringAsFixed(3)} m³',
        ),
        _PillResumen(
          etiqueta: 'Peso total',
          valor: '${_pesoTotal.toStringAsFixed(1)} kg',
        ),
        _PillResumen(etiqueta: 'Objetos >60 kg', valor: '$_objetosPesados'),
      ],
    );
  }

  Widget _camposPisosYAcceso() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = (constraints.maxWidth - 18) / 2;
        return Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            SizedBox(
              width: fieldWidth,
              child: _dropdown<int>(
                'Piso donde están los paquetes (origen)',
                _pisoOrigen,
                [for (var piso = 0; piso <= 12; piso++) piso],
                _nombrePiso,
                (value) => setState(() => _pisoOrigen = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _dropdown<int>(
                'Piso donde se dejarán los paquetes (destino)',
                _pisoDestino,
                [for (var piso = 0; piso <= 12; piso++) piso],
                _nombrePiso,
                (value) => setState(() => _pisoDestino = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _check(
                'Hay elevador en el inmueble de origen',
                _elevadorOrigen,
                (value) => _elevadorOrigen = value,
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _check(
                'Hay elevador en el inmueble de destino',
                _elevadorDestino,
                (value) => _elevadorDestino = value,
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _campoNumero(
                'Distancia del inmueble al vehículo (m)',
                _acarreo,
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _campoNumero(
                'Hora de inicio (formato 24 h)',
                _hora,
                entero: true,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _camposInmueble() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Tipo de inmueble (origen)',
                _tipoInmueble,
                const [
                  'estudio',
                  'departamento',
                  'casa_chica',
                  'casa_grande',
                  'oficina',
                ],
                _etiquetaCategoria,
                (value) => setState(() => _tipoInmueble = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Acceso a la calle (peor caso)',
                _acceso,
                const ['amplia', 'angosta', 'privada_restringida'],
                _etiquetaCategoria,
                (value) => setState(() => _acceso = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Zona del destino',
                _zona,
                const ['centro', 'residencial', 'periferia', 'foranea'],
                _etiquetaCategoria,
                (value) => setState(() => _zona = value),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _camposOperacion() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Clima',
                _clima,
                const ['despejado', 'lluvia'],
                _etiquetaCategoria,
                (value) => setState(() => _clima = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Urgencia',
                _urgencia,
                const ['programada', 'express', 'mismo_dia'],
                _etiquetaCategoria,
                (value) => setState(() => _urgencia = value),
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: _dropdown<String>(
                'Tráfico',
                _trafico,
                const ['bajo', 'medio', 'alto'],
                _etiquetaCategoria,
                (value) => setState(() => _trafico = value),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _mapaRutas() {
    final markers = <Marker>[
      if (_origen != null)
        Marker(
          point: _origen!,
          width: 42,
          height: 48,
          child: const _MarcadorMapa(etiqueta: 'O', color: Color(0xFF1B8E68)),
        ),
      if (_destino != null)
        Marker(
          point: _destino!,
          width: 42,
          height: 48,
          child: const _MarcadorMapa(etiqueta: 'D', color: Color(0xFFD45A52)),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Selecciona el origen y destino en el mapa',
          style: _tituloSeccion,
        ),
        const SizedBox(height: 5),
        const Text(
          'Elige origen o destino y toca el mapa para colocar o cambiar su marcador. '
          'La distancia por carretera se calcula con OpenRouteService.',
          style: TextStyle(color: Color(0xFF727D98), fontSize: 14),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(
                _origen == null ? 'Seleccionar origen' : 'Origen seleccionado',
              ),
              avatar: const Icon(Icons.trip_origin, size: 17),
              selected: _seleccionandoOrigen,
              onSelected: (_) => setState(() => _seleccionandoOrigen = true),
            ),
            ChoiceChip(
              label: Text(
                _destino == null
                    ? 'Seleccionar destino'
                    : 'Destino seleccionado',
              ),
              avatar: const Icon(Icons.location_on_outlined, size: 17),
              selected: !_seleccionandoOrigen,
              onSelected: (_) => setState(() => _seleccionandoOrigen = false),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 330,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FlutterMap(
              options: MapOptions(
                initialCenter: _centroMapa,
                initialZoom: 10,
                onTap: (_, punto) => _seleccionarPunto(punto),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.mudanzas',
                ),
                MarkerLayer(markers: markers),
                ExpandableAttributionLayer(
                  initialExpansionDuration: Duration.zero,
                  adjacentPersistentChild: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                  expandedBuilder: (_) => const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_calculandoRuta)
          const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Text(
                'Calculando ruta...',
                style: TextStyle(color: Color(0xFF53617E), fontSize: 14),
              ),
            ],
          )
        else if (_distanciaKm != null)
          Row(
            children: [
              const Icon(
                Icons.route_outlined,
                color: Color(0xFF1B8E68),
                size: 19,
              ),
              const SizedBox(width: 7),
              Text(
                'Distancia por carretera: ${_distanciaKm!.toStringAsFixed(2)} km',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF253252),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _calcularRuta,
                icon: const Icon(Icons.refresh, size: 17),
                label: const Text('Recalcular'),
              ),
            ],
          )
        else if (_errorRuta != null)
          _ErrorBanner(
            mensaje: _errorRuta!,
            accion: TextButton(
              onPressed: _calcularRuta,
              child: const Text('Reintentar'),
            ),
          )
        else
          const Text(
            'Falta seleccionar origen y destino.',
            style: TextStyle(color: Color(0xFF727D98), fontSize: 14),
          ),
      ],
    );
  }

  Widget _camposNuevoPaquete() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 650;
        final width = compact
            ? (constraints.maxWidth - 10) / 2
            : (constraints.maxWidth - 30) / 4;
        return Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            SizedBox(
              width: width,
              child: _campoNumero(
                'Peso (kg)',
                _peso,
                decimal: true,
                key: const ValueKey('package-weight'),
              ),
            ),
            SizedBox(
              width: width,
              child: _campoNumero(
                'Largo (cm)',
                _largo,
                decimal: true,
                key: const ValueKey('package-length'),
              ),
            ),
            SizedBox(
              width: width,
              child: _campoNumero(
                'Alto (cm)',
                _alto,
                decimal: true,
                key: const ValueKey('package-height'),
              ),
            ),
            SizedBox(
              width: width,
              child: _campoNumero(
                'Ancho (cm)',
                _ancho,
                decimal: true,
                key: const ValueKey('package-width'),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _campoNumero(
    String etiqueta,
    TextEditingController controller, {
    Key? key,
    bool decimal = false,
    bool entero = false,
    String? Function(String?)? validar,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(
        decimal: decimal,
        signed: false,
      ),
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        labelText: etiqueta,
        labelStyle: const TextStyle(fontSize: 15),
        floatingLabelStyle: const TextStyle(fontSize: 14),
      ),
      validator:
          validar ??
          (valor) {
            final texto = valor?.trim().replaceAll(',', '.') ?? '';
            if (texto.isEmpty) {
              return 'Requerido';
            }
            final numero = entero
                ? int.tryParse(texto)
                : double.tryParse(texto);
            if (numero == null || (numero is double && !numero.isFinite)) {
              return 'Número inválido';
            }
            if (numero < 0) {
              return 'No puede ser negativo';
            }
            if (etiqueta.startsWith('Hora') && numero > 23) {
              return 'Usa 0 a 23';
            }
            return null;
          },
    );
  }

  Widget _check(String texto, bool valor, ValueChanged<bool> cambiar) {
    return InkWell(
      onTap: () => setState(() => cambiar(!valor)),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: valor,
            onChanged: (nuevoValor) =>
                setState(() => cambiar(nuevoValor ?? false)),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          Flexible(
            child: Text(
              texto,
              softWrap: true,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropdown<T>(
    String etiqueta,
    T valor,
    List<T> opciones,
    String Function(T) nombre,
    ValueChanged<T> cambiar,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: _etiqueta),
        const SizedBox(height: 5),
        DropdownButtonFormField<T>(
          initialValue: valor,
          isExpanded: true,
          style: const TextStyle(fontSize: 16),
          decoration: const InputDecoration(isDense: true),
          items: [
            for (final opcion in opciones)
              DropdownMenuItem<T>(
                value: opcion,
                child: Text(
                  nombre(opcion),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
          ],
          onChanged: (nuevoValor) {
            if (nuevoValor != null) cambiar(nuevoValor);
          },
        ),
      ],
    );
  }

  String _nombrePiso(int piso) {
    if (piso == 0) return 'Planta baja';
    if (piso == 1) return '1er piso';
    return '$piso° piso';
  }

  String _etiquetaCategoria(String value) {
    const nombres = {
      'estudio': 'Estudio',
      'departamento': 'Departamento',
      'casa_chica': 'Casa chica',
      'casa_grande': 'Casa grande',
      'oficina': 'Oficina',
      'amplia': 'Amplia',
      'angosta': 'Angosta',
      'privada_restringida': 'Privada restringida',
      'centro': 'Centro',
      'residencial': 'Residencial',
      'periferia': 'Periferia',
      'foranea': 'Foránea',
      'despejado': 'Despejado',
      'lluvia': 'Lluvia',
      'programada': 'Programada',
      'express': 'Express',
      'mismo_dia': 'Mismo día',
      'bajo': 'Bajo',
      'medio': 'Medio',
      'alto': 'Alto',
    };
    return nombres[value] ?? value;
  }
}

const _tituloSeccion = TextStyle(
  color: Color(0xFF1D294F),
  fontSize: 20,
  fontWeight: FontWeight.w800,
);

const _etiqueta = TextStyle(
  color: Color(0xFF253252),
  fontSize: 14,
  fontWeight: FontWeight.w700,
);

class _Paquete {
  const _Paquete({
    required this.nombre,
    required this.pesoKg,
    required this.largoCm,
    required this.altoCm,
    required this.anchoCm,
  });

  final String nombre;
  final double pesoKg;
  final double largoCm;
  final double altoCm;
  final double anchoCm;

  double get volumenM3 => largoCm * altoCm * anchoCm / 1000000;
}

class _FilaPaquete extends StatelessWidget {
  const _FilaPaquete({
    required this.celdas,
    this.encabezado = false,
    this.onEliminar,
  });

  final List<String> celdas;
  final bool encabezado;
  final VoidCallback? onEliminar;

  static const _proporciones = [21, 14, 16, 14, 16, 11];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: encabezado ? const Color(0xFFFCFCFE) : Colors.white,
        border: const Border(bottom: BorderSide(color: Color(0xFFDCE3F2))),
      ),
      child: Row(
        children: [
          for (var index = 0; index < celdas.length; index++)
            Expanded(
              flex: _proporciones[index],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: index == 5 && onEliminar != null
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: onEliminar,
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFB42318),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Eliminar',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    : Text(
                        celdas[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: encabezado ? 15 : 16,
                          color: encabezado
                              ? const Color(0xFF5D6788)
                              : const Color(0xFF293452),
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

class _TarjetaPaquete extends StatelessWidget {
  const _TarjetaPaquete({required this.paquete, required this.onEliminar});

  final _Paquete paquete;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDCE3F2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  paquete.nombre,
                  style: const TextStyle(
                    color: Color(0xFF293452),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: onEliminar,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB42318),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Eliminar',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _DatoPaquete(
                etiqueta: 'Peso',
                valor: '${paquete.pesoKg.toStringAsFixed(1)} kg',
              ),
              _DatoPaquete(
                etiqueta: 'Largo',
                valor: '${paquete.largoCm.toStringAsFixed(1)} cm',
              ),
              _DatoPaquete(
                etiqueta: 'Alto',
                valor: '${paquete.altoCm.toStringAsFixed(1)} cm',
              ),
              _DatoPaquete(
                etiqueta: 'Ancho',
                valor: '${paquete.anchoCm.toStringAsFixed(1)} cm',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DatoPaquete extends StatelessWidget {
  const _DatoPaquete({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$etiqueta: $valor',
      style: const TextStyle(color: Color(0xFF5D6788), fontSize: 14),
    );
  }
}

class _PillResumen extends StatelessWidget {
  const _PillResumen({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5FC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$etiqueta: $valor',
        style: const TextStyle(
          color: Color(0xFF33415F),
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MarcadorMapa extends StatelessWidget {
  const _MarcadorMapa({required this.etiqueta, required this.color});

  final String etiqueta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.location_on,
      color: color,
      size: 40,
      semanticLabel: etiqueta,
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.mensaje, this.accion});

  final String mensaje;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF3CAC6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB63D34), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(color: Color(0xFF87362F), fontSize: 14),
            ),
          ),
          ?accion,
        ],
      ),
    );
  }
}
