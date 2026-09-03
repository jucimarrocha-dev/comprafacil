import 'package:flutter/material.dart';

import '../help/help_content.dart';

/// Botão "Como faço?" — ajuda contextual sempre no mesmo lugar (AppBar),
/// em vez de um tutorial visto uma vez só e esquecido.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key, required this.topic});

  /// Chave em [kHelpContent]. Falta de conteúdo é erro de programação
  /// (chave errada ao copiar o botão para uma tela nova), não estado
  /// esperado em produção — por isso o assert em vez de silenciar.
  final String topic;

  @override
  Widget build(BuildContext context) {
    assert(
      kHelpContent.containsKey(topic),
      'HelpButton: tópico "$topic" não existe em kHelpContent',
    );
    return IconButton(
      tooltip: 'Como faço?',
      icon: const Icon(Icons.help_outline),
      onPressed: () => _show(context),
    );
  }

  void _show(BuildContext context) {
    final content = kHelpContent[topic];
    if (content == null) return;
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.help_outline),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      content.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                content.body,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
