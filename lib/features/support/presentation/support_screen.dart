import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/pix/pix.dart';

/// Tela "Ajude o desenvolvedor" — doação voluntária via PIX.
///
/// Importante: é um agradecimento opcional e NÃO desbloqueia nenhuma função do
/// app. Isso mantém a doação como pagamento entre pessoas, permitido fora do
/// Google Play Billing.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final payload = buildPixPayload(kDevPix);
    final configured = !kDevPix.key.startsWith('SUA_CHAVE');

    return Scaffold(
      appBar: AppBar(title: const Text('Ajude o desenvolvedor')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(Icons.favorite, size: 56, color: scheme.primary),
          const SizedBox(height: 12),
          Text(
            'Gostou do Lista Fácil?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'O app é gratuito, sem anúncios e sem venda de dados. Ele é feito '
            'por uma família, nas horas vagas. Se ele te ajuda no dia a dia, '
            'você pode pagar um cafezinho ☕ via PIX — totalmente opcional e '
            'sem desbloquear nada. Obrigado de coração! 💚',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 28),
          if (!configured)
            Card(
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Chave PIX ainda não configurada. Edite lib/core/pix/pix.dart '
                  '(kDevPix) com a sua chave real.',
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            )
          else ...[
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: payload,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Aponte a câmera do seu banco para o QR Code, ou use o '
              'PIX Copia e Cola:',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  payload,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(fontFamily: 'monospace'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _copy(context, payload, 'PIX Copia e Cola'),
              icon: const Icon(Icons.copy_all),
              label: const Text('Copiar PIX Copia e Cola'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _copy(context, kDevPix.key, 'Chave PIX'),
              icon: const Icon(Icons.key),
              label: Text('Copiar a chave (${kDevPix.key})'),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _copy(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copiado! 💚')),
    );
  }
}
