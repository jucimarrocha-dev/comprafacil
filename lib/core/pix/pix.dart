/// Gerador de "PIX Copia e Cola" (BR Code estático, padrão EMV MPM do BCB).
///
/// O mesmo payload alimenta o QR Code e o botão de copiar — uma única fonte
/// de verdade. Doação é voluntária e NÃO desbloqueia nada no app (exigência
/// da política de pagamentos do Google Play para pagamento entre pessoas).
library;

/// Dados do recebedor do PIX. Preencha com a sua chave real.
class PixConfig {
  const PixConfig({
    required this.key,
    required this.merchantName,
    required this.merchantCity,
    this.amount,
    this.description,
  });

  /// Chave PIX: e-mail, telefone (+5511...), CPF (só dígitos) ou aleatória.
  final String key;

  /// Nome do recebedor (máx. 25 caracteres, sem acentos no QR).
  final String merchantName;

  /// Cidade do recebedor (máx. 15 caracteres, sem acentos no QR).
  final String merchantCity;

  /// Valor fixo opcional (ex.: 5.00). Deixe nulo para o doador escolher.
  final double? amount;

  /// Descrição curta opcional (ex.: "Apoio Lista Facil").
  final String? description;
}

/// Configuração do desenvolvedor (chave CPF — só dígitos no padrão PIX).
const kDevPix = PixConfig(
  key: '08324942912',
  merchantName: 'Jucimar Dieferson Rocha',
  merchantCity: 'Cascavel',
  // amount: null  -> doador escolhe o valor (recomendado para doação)
  description: 'Apoio Lista Facil',
);

/// Monta o payload "Copia e Cola" a partir da configuração.
String buildPixPayload(PixConfig c) {
  String tlv(String id, String value) =>
      id + value.length.toString().padLeft(2, '0') + value;

  // Merchant Account Information (ID 26): GUI + chave (+ descrição opcional).
  final gui = tlv('00', 'br.gov.bcb.pix');
  final keyField = tlv('01', c.key);
  final descField =
      (c.description != null && c.description!.isNotEmpty)
          ? tlv('02', _sanitize(c.description!, 25))
          : '';
  final merchantAccount = tlv('26', '$gui$keyField$descField');

  final amountField = (c.amount != null && c.amount! > 0)
      ? tlv('54', c.amount!.toStringAsFixed(2))
      : '';

  // Additional data: reference label "***" = sem identificador.
  final additionalData = tlv('62', tlv('05', '***'));

  final payload = StringBuffer()
    ..write(tlv('00', '01')) // Payload Format Indicator
    ..write(merchantAccount)
    ..write(tlv('52', '0000')) // Merchant Category Code
    ..write(tlv('53', '986')) // Moeda: BRL
    ..write(amountField)
    ..write(tlv('58', 'BR')) // País
    ..write(tlv('59', _sanitize(c.merchantName, 25)))
    ..write(tlv('60', _sanitize(c.merchantCity, 15)))
    ..write(additionalData);

  // CRC16 calculado sobre tudo + "6304".
  final partial = '${payload}6304';
  final crc = _crc16(partial).toRadixString(16).toUpperCase().padLeft(4, '0');
  return '${payload}6304$crc';
}

/// Remove acentos e caracteres não-ASCII e corta no tamanho máximo (o QR PIX
/// só aceita ASCII em nome/cidade/descrição).
String _sanitize(String input, int maxLen) {
  const from = ' áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const to = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buf = StringBuffer();
  for (final ch in input.split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  final ascii = buf.toString().replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  return ascii.length > maxLen ? ascii.substring(0, maxLen) : ascii;
}

/// CRC16/CCITT-FALSE (poly 0x1021, init 0xFFFF) — exigido pelo padrão BR Code.
int _crc16(String str) {
  var crc = 0xFFFF;
  for (final byte in str.codeUnits) {
    crc ^= byte << 8;
    for (var i = 0; i < 8; i++) {
      crc = ((crc & 0x8000) != 0) ? (crc << 1) ^ 0x1021 : crc << 1;
      crc &= 0xFFFF;
    }
  }
  return crc;
}
