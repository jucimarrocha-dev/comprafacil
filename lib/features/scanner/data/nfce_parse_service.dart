import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// O JSON decodificado pelo supabase_flutter roda numa isolate separada
/// (pra não travar a UI): ao atravessar essa fronteira, o Map/List
/// original perde o argumento de tipo genérico e vira um Map/List
/// genérico -- um cast direto pro tipo tipado quebra em runtime
/// (silenciosamente, sem cair em nenhum `catch` específico). Copiar com
/// `.from(...)` funciona não importa o tipo genérico de origem.
Map<String, dynamic> _asStringMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : const {};

List<Object?> _asList(Object? v) => v is List ? v : const [];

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
    final store = _asStringMap(json['store']);
    final totals = _asStringMap(json['totals']);
    final note = _asStringMap(json['note']);
    final items = _asList(json['items'])
        .map((e) => NfceParsedItem.fromJson(_asStringMap(e)))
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
    return NfceParsedReceipt.fromJson(_asStringMap(response.data));
  }
}
