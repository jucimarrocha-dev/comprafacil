import 'dart:convert';
import 'dart:io';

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
}
