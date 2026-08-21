import 'package:comprafacil/core/database/app_database.dart';
import 'package:drift/native.dart';

/// Banco em memória para testes.
///
/// sqlite3 3.x resolve o binário nativo via native assets (hooks) — não
/// precisa mais de override manual de DLL como nas versões 2.x.
AppDatabase createTestDb() => AppDatabase.forTesting(NativeDatabase.memory());
