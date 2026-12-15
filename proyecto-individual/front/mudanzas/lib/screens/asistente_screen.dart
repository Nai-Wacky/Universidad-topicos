import 'package:flutter/material.dart';

import '../services/mudanza_api.dart';

class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({
    super.key,
    required this.api,
    required this.onClose,
  });

  final MudanzaApi api;
  final VoidCallback onClose;

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _AsistenteScreenState extends State<AsistenteScreen> {
  final _mensajeController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_MensajeChat> _mensajes = [
    const _MensajeChat(
      texto:
          'Hola. Puedo ayudarte a consultar una mudanza, conocer los vehículos disponibles '
          'o explicarte cómo obtener una recomendación.',
      esUsuario: false,
    ),
  ];
  bool _enviando = false;

  @override
  void dispose() {
    _mensajeController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enviarMensaje() async {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty || _enviando) return;

    setState(() {
      _mensajes.add(_MensajeChat(texto: texto, esUsuario: true));
      _mensajeController.clear();
      _enviando = true;
    });
    _desplazarAlFinal();

    try {
      final respuesta = await widget.api.consultarAsistente(texto);
      if (!mounted) return;
      final confianza = respuesta['confianza'];
      final confianzaModelo =
          confianza is num &&
              confianza.isFinite &&
              confianza >= 0 &&
              confianza <= 1
          ? confianza.toDouble()
          : null;
      setState(() {
        _mensajes.add(
          _MensajeChat(
            texto: respuesta['respuesta'] as String,
            esUsuario: false,
            confianza: confianzaModelo,
          ),
        );
        _enviando = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _mensajes.add(
          _MensajeChat(
            texto: 'No se pudo obtener respuesta del asistente: $error',
            esUsuario: false,
            esError: true,
          ),
        );
        _enviando = false;
      });
    }
    _desplazarAlFinal();
  }

  void _desplazarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 60,
          padding: const EdgeInsets.only(left: 16, right: 8),
          decoration: const BoxDecoration(color: Color(0xFF2855AA)),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Asistente',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('assistant-close-button'),
                tooltip: 'Cerrar asistente',
                onPressed: widget.onClose,
                color: Colors.white,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: ColoredBox(
            color: const Color(0xFFF7F7F7),
            child: ListView.separated(
              key: const ValueKey('assistant-message-list'),
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
              itemCount: _mensajes.length + (_enviando ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 20),
              itemBuilder: (context, index) {
                if (_enviando && index == _mensajes.length) {
                  return const _IndicadorEscritura();
                }
                return _BurbujaChat(mensaje: _mensajes[index]);
              },
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFD8E0F2))),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('assistant-message-input'),
                  controller: _mensajeController,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _enviarMensaje(),
                  decoration: InputDecoration(
                    hintText: 'Escribe tu pregunta...',
                    hintStyle: const TextStyle(color: Color(0xFF687895)),
                    contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD8E0F2)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD8E0F2)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                key: const ValueKey('assistant-send-button'),
                tooltip: 'Enviar mensaje',
                onPressed: _enviando ? null : _enviarMensaje,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF2D73D5),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(42, 42),
                ),
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_outlined, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MensajeChat {
  const _MensajeChat({
    required this.texto,
    required this.esUsuario,
    this.esError = false,
    this.confianza,
  });

  final String texto;
  final bool esUsuario;
  final bool esError;
  final double? confianza;
}

class _BurbujaChat extends StatelessWidget {
  const _BurbujaChat({required this.mensaje});

  final _MensajeChat mensaje;

  @override
  Widget build(BuildContext context) {
    final esUsuario = mensaje.esUsuario;
    final color = mensaje.esError
        ? const Color(0xFFFFEFED)
        : esUsuario
        ? const Color(0xFF2D69C8)
        : Colors.white;

    return Align(
      alignment: esUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
      constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: esUsuario || mensaje.esError
              ? null
              : Border.all(color: const Color(0xFFD8E0F2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              mensaje.texto,
              style: TextStyle(
                color: mensaje.esError
                    ? const Color(0xFF87362F)
                    : esUsuario
                    ? Colors.white
                    : const Color(0xFF202124),
                fontSize: 15,
              ),
            ),
            if (!esUsuario && mensaje.confianza != null) ...[
              const SizedBox(height: 6),
              Text(
                'Confianza: ${(mensaje.confianza! * 100).round()}%',
                style: const TextStyle(color: Color(0xFF687895), fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IndicadorEscritura extends StatelessWidget {
  const _IndicadorEscritura();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    );
  }
}
