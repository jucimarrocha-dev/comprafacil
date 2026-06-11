import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';

/// Exporta todos os dados para um arquivo JSON em Documentos.
/// TODO Sprint futuro: importação/restauração do backup.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  Future<String> exportToJson() async {
    final data = <String, Object?>{
      'app': 'CompraFacil',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'categories':
          (await _db.select(_db.categories).get()).map((e) => e.toJson()).toList(),
      'products':
          (await _db.select(_db.products).get()).map((e) => e.toJson()).toList(),
      'shoppingLists': (await _db.select(_db.shoppingLists).get())
          .map((e) => e.toJson())
          .toList(),
      'listItems':
          (await _db.select(_db.listItems).get()).map((e) => e.toJson()).toList(),
      'inventoryItems': (await _db.select(_db.inventoryItems).get())
          .map((e) => e.toJson())
          .toList(),
      'priceRecords': (await _db.select(_db.priceRecords).get())
          .map((e) => e.toJson())
          .toList(),
      'monthlyBudgets': (await _db.select(_db.monthlyBudgets).get())
          .map((e) => e.toJson())
          .toList(),
    };

    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/comprafacil_backup_$stamp.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    return file.path;
  }

  /// Exporta o histórico de compras em CSV compatível com Excel pt-BR
  /// (separador ';', decimais com vírgula, UTF-8 com BOM).
  Future<String> exportPurchasesCsv() async {
    final query = (_db.select(_db.listItems)
          ..where(
            (t) => t.deletedAt.isNull() & t.isChecked.equals(true),
          ))
        .join([
      innerJoin(
        _db.shoppingLists,
        _db.shoppingLists.id.equalsExp(_db.listItems.listId),
      ),
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.listItems.productId),
      ),
      leftOuterJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.products.categoryId),
      ),
    ])
      ..where(
        _db.shoppingLists.status.equalsValue(ListStatus.done) &
            _db.shoppingLists.completedAt.isNotNull(),
      )
      ..orderBy([OrderingTerm.desc(_db.shoppingLists.completedAt)]);

    final rows = await query.get();

    String esc(String? v) {
      final s = v ?? '';
      if (s.contains(';') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    String num(double? v) =>
        v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

    final buffer = StringBuffer('﻿') // BOM: Excel reconhece acentos
      ..writeln(
        'Data;Lista;Mercado;Produto;Categoria;Quantidade;'
        'Preço unitário;Total',
      );
    final dateFormat = DateFormat('dd/MM/yyyy');
    for (final row in rows) {
      final item = row.readTable(_db.listItems);
      final list = row.readTable(_db.shoppingLists);
      final product = row.readTable(_db.products);
      final category = row.readTableOrNull(_db.categories);
      buffer.writeln(
        [
          dateFormat.format(list.completedAt!),
          esc(list.name),
          esc(list.storeName),
          esc(product.name),
          esc(category?.name ?? 'Outros'),
          num(item.quantity),
          num(item.unitPrice),
          num(item.unitPrice == null
              ? null
              : item.quantity * item.unitPrice!),
        ].join(';'),
      );
    }

    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/comprafacil_compras_$stamp.csv');
    await file.writeAsString(buffer.toString());
    return file.path;
  }
}
