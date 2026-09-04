import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Um item da NFC-e, como devolvido pela Edge Function `nfce-parse`.
class NfceParsedItem {
  const NfceParsedItem({
    this.name,
    this.code,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.total,
  });

  factory NfceParsedItem.fromJson(Map<String, dynamic> json) => NfceParsedItem(
        name: json['name'] as String?,
        code: json['code'] as String?,
        quantity: (json['quantity'] as num?)?.toDouble(),
        unit: json['unit'] as String?,
        unitPrice: (json['unitPrice'] as num?)?.toDouble(),
        total: (json['total'] as num?)?.toDouble(),
      );

  final String? name;
  final String? code;
  final double? quantity;
  final String? unit;
  final double? unitPrice;
  final double? total;
}

/// Cupom fiscal (NFC-e) já estruturado, como devolvido pela Edge Function.
class NfceParsedReceipt {
  const NfceParsedReceipt({
    required this.storeName,
    required this.storeCnpj,
    required this.storeAddress,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.emittedAt,
    required this.accessKey,
  });

  factory NfceParsedReceipt.fromJson(Map<String, dynamic> json) {
    final store = json['store'] as Map<String, dynamic>? ?? const {};
    final totals = json['totals'] as Map<String, dynamic>? ?? const {};
    final note = json['note'] as Map<String, dynamic>? ?? const {};
    final items = (json['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(NfceParsedItem.fromJson)
        .toList();
    return NfceParsedReceipt(
      storeName: store['name'] as String?,
      storeCnpj: store['cnpj'] as String?,
      storeAddress: store['address'] as String?,
      items: items,
      subtotal: (totals['subtotal'] as num?)?.toDouble(),
      discount: (totals['discount'] as num?)?.toDouble(),
      total: (totals['total'] as num?)?.toDouble(),
      emittedAt: note['emittedAt'] as String?,
      accessKey: note['accessKey'] as String?,
    );
  }

  final String? storeName;
  final String? storeCnpj;
  final String? storeAddress;
  final List<NfceParsedItem> items;
  final double? subtotal;
  final double? discount;
  final double? total;
  final String? emittedAt;
  final String? accessKey;
}

/// Erro devolvido pela Edge Function (portal não suportado, layout mudou,
/// consulta ao SEFAZ falhou, etc.) -- [code] deixa a tela decidir a
/// mensagem certa em vez de mostrar sempre o mesmo texto genérico.
class NfceParseException implements Exception {
  const NfceParseException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Chama a Edge Function `nfce-parse`, que faz a consulta ao portal da
/// SEFAZ e devolve os itens já estruturados. O parse do HTML nunca
/// acontece no app -- o layout varia por estado, decisão já tomada no
/// roadmap (ver supabase/functions/nfce-parse/index.ts).
abstract final class NfceParseService {
  static Future<NfceParsedReceipt> parse(SupabaseClient client, Uri qrUrl) async {
    final FunctionResponse response;
    try {
      // supabase_flutter não põe timeout nenhum na chamada -- sem isto,
      // uma rede ruim/servidor sem resposta deixa o app "travado" pra
      // sempre, sem exceção nenhuma pra cair no Sentry (foi exatamente
      // o que aconteceu num teste real).
      response = await client.functions
          .invoke('nfce-parse', body: {'url': qrUrl.toString()})
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const NfceParseException(
        'timeout',
        'A consulta ao portal da SEFAZ demorou demais. Tente de novo.',
      );
    } on FunctionException catch (e) {
      final data = e.details;
      final code = (data is Map) ? data['error'] as String? : null;
      final message = (data is Map) ? data['message'] as String? : null;
      throw NfceParseException(
        code ?? 'erro_desconhecido',
        message ?? 'Falha ao consultar o cupom.',
      );
    }
    return NfceParsedReceipt.fromJson(response.data as Map<String, dynamic>);
  }
}
