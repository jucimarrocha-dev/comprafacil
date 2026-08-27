import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../shopping_list/presentation/providers.dart';
import '../voice_parser.dart';

/// Adicionar itens por voz: fala → transcrição → preview → inserir.
Future<void> showVoiceAddSheet(BuildContext context, String listId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: VoiceAddSheet(listId: listId),
    ),
  );
}

class VoiceAddSheet extends ConsumerStatefulWidget {
  const VoiceAddSheet({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<VoiceAddSheet> createState() => _VoiceAddSheetState();
}

class _VoiceAddSheetState extends ConsumerState<VoiceAddSheet> {
  final _speech = SpeechToText();

  bool _available = true;
  bool _listening = false;
  bool _saving = false;
  String _transcript = '';

  List<({double quantity, String name})> get _items =>
      parseVoiceItems(_transcript);

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  Future<void> _start() async {
    final ok = await _speech.initialize(
      onStatus: (status) {
        if (status == 'notListening' && mounted) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _available = false);
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      onResult: (result) {
        if (mounted) {
          setState(() => _transcript = result.recognizedWords);
        }
      },
      // partialResults fica true (padrão): a transcrição aparece enquanto
      // a pessoa fala.
      listenOptions: SpeechListenOptions(localeId: 'pt_BR'),
    );
  }

  Future<void> _stop() async {
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _save() async {
    final items = _items;
    if (items.isEmpty) return;
    setState(() => _saving = true);
    final repo = ref.read(shoppingListRepositoryProvider);
    for (final item in items) {
      await repo.addItem(
        listId: widget.listId,
        productName: item.name,
        quantity: item.quantity,
      );
    }
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${items.length} itens adicionados!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Adicionar por voz',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _available
                ? (_listening
                    ? 'Pode falar! Ex.: "leite, café e dois quilos de arroz"'
                    : 'Toque no microfone para falar')
                : 'Reconhecimento de voz indisponível neste aparelho.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: _listening ? _stop : _start,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                child: Icon(
                  _listening ? Icons.mic : Icons.mic_none,
                  size: 44,
                  color: _listening
                      ? Theme.of(context).colorScheme.onPrimary
                      : null,
                ),
              ),
            ),
          ),
          if (_transcript.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '"$_transcript"',
              textAlign: TextAlign.center,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
          if (items.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Itens reconhecidos',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final item in items)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(item.name),
                      trailing: item.quantity != 1
                          ? Text(
                              'x${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 1)}',
                            )
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.playlist_add_check),
              label: Text('Adicionar ${items.length} '
                  '${items.length == 1 ? 'item' : 'itens'}'),
            ),
          ],
        ],
      ),
    );
  }
}
