import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';

/// Exporta e restaura todos os dados em JSON (Documentos do app).
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  /// Monta o conteúdo do backup.
  ///
  /// Separado da escrita em disco para o teste poder exercitar o formato
  /// de verdade — `getApplicationDocumentsDirectory()` depende de canal
  /// de plataforma e não existe em `flutter test`.
  Future<Map<String, Object?>> buildBackupData() async {
    return <String, Object?>{
      'app': 'CompraFacil',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'categories':
          (await _db.select(_db.categories).get()).map((e) => e.toJson()).toList(),
      'products':
          (await _db.select(_db.products).get()).map((e) => e.toJson()).toList(),
      'stores':
          (await _db.select(_db.stores).get()).map((e) => e.toJson()).toList(),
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
      'reminders': (await _db.select(_db.reminders).get())
          .map((e) => e.toJson())
          .toList(),
    };
  }

  Future<String> exportToJson() async {
    final data = await buildBackupData();
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/comprafacil_backup_$stamp.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    return file.path;
  }

  /// Backups disponíveis em Documentos (mais recentes primeiro).
  Future<List<File>> listBackups() async {
    final dir = await getApplicationDocumentsDirectory();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) {
          final name = f.uri.pathSegments.last;
          return name.startsWith('comprafacil_backup_') &&
              name.endsWith('.json');
        })
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Restaura um backup JSON.
  ///
  /// Semântica: upsert por id. Nada é apagado, mas registro existente com
  /// o mesmo id é SOBRESCRITO pelo do backup — restaurar um backup antigo
  /// por cima de dados novos desfaz o que veio depois. É restauração, não
  /// mesclagem por data.
  Future<void> importFromJson(String path) async {
    final data =
        jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;

    List<Map<String, dynamic>> rows(String key) =>
        ((data[key] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .toList();

    await _db.transaction(() async {
      for (final m in rows('categories')) {
        await _db
            .into(_db.categories)
            .insertOnConflictUpdate(Category.fromJson(m));
      }
      for (final m in rows('products')) {
        await _db
            .into(_db.products)
            .insertOnConflictUpdate(Product.fromJson(m));
      }
      for (final m in rows('stores')) {
        await _db.into(_db.stores).insertOnConflictUpdate(Store.fromJson(m));
      }
      for (final m in rows('shoppingLists')) {
        await _db
            .into(_db.shoppingLists)
            .insertOnConflictUpdate(ShoppingList.fromJson(m));
      }
      for (final m in rows('listItems')) {
        await _db
            .into(_db.listItems)
            .insertOnConflictUpdate(ListItem.fromJson(m));
      }
      for (final m in rows('inventoryItems')) {
        await _db
            .into(_db.inventoryItems)
            .insertOnConflictUpdate(InventoryItem.fromJson(m));
      }
      for (final m in rows('priceRecords')) {
        await _db
            .into(_db.priceRecords)
            .insertOnConflictUpdate(PriceRecord.fromJson(m));
      }
      for (final m in rows('monthlyBudgets')) {
        await _db
            .into(_db.monthlyBudgets)
            .insertOnConflictUpdate(MonthlyBudget.fromJson(m));
      }
      for (final m in rows('reminders')) {
        await _db
            .into(_db.reminders)
            .insertOnConflictUpdate(Reminder.fromJson(m));
      }
    });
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
        // Arquivada não é "não comprada" -- só saiu da tela inicial
        // (limpeza automática 24h depois de concluída).
        (_db.shoppingLists.status.equalsValue(ListStatus.done) |
                _db.shoppingLists.status.equalsValue(ListStatus.archived)) &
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
