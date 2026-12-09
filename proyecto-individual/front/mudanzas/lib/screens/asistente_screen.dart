import 'package:flutter/material.dart';

import '../services/mudanza_api.dart';

class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key, required this.api});

  final MudanzaApi api;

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
      setState(() {
        _mensajes.add(
          _MensajeChat(
            texto: respuesta['respuesta'] as String,
            esUsuario: false,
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
          padding: const EdgeInsets.fromLTRB(28, 28, 28, 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE6EAF3))),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Asistente virtual',
                style: TextStyle(
                  color: Color(0xFF1D294F),
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Pregunta sobre tu mudanza',
                style: TextStyle(color: Color(0xFF7C87A3), fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            itemCount: _mensajes.length + (_enviando ? 1 : 0),
            separatorBuilder: (context, index) => const SizedBox(height: 22),
            itemBuilder: (context, index) {
              if (_enviando && index == _mensajes.length) {
                return const _IndicadorEscritura();
              }
              return _BurbujaChat(mensaje: _mensajes[index]);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
          child: TextField(
            key: const ValueKey('assistant-message-input'),
            controller: _mensajeController,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _enviarMensaje(),
            decoration: InputDecoration(
              hintText: 'Escribe un mensaje',
              hintStyle: const TextStyle(color: Color(0xFF9BA6BD)),
              contentPadding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(4),
                child: IconButton.filled(
                  key: const ValueKey('assistant-send-button'),
                  tooltip: 'Enviar mensaje',
                  onPressed: _enviando ? null : _enviarMensaje,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF2D73D5),
                    foregroundColor: Colors.white,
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
              ),
            ),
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
  });

  final String texto;
  final bool esUsuario;
  final bool esError;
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
        : const Color(0xFFDDEEFF);

    return Align(
      alignment: esUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.62,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          mensaje.texto,
          style: TextStyle(
            color: mensaje.esError
                ? const Color(0xFF87362F)
                : esUsuario
                ? Colors.white
                : const Color(0xFF253252),
            fontSize: 15,
          ),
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
          color: Color(0xFFDDEEFF),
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
