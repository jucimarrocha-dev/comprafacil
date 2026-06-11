import 'dart:ffi';
import 'dart:io';

import 'package:comprafacil/core/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/open.dart';

/// Banco em memória para testes.
///
/// No Windows, o Dart de testes não encontra o sqlite3.dll sozinho —
/// reaproveitamos o dll gerado pelo build do app (rode `flutter run -d
/// windows` ao menos uma vez antes de `flutter test`).
AppDatabase createTestDb() {
  _setupSqlite();
  return AppDatabase.forTesting(NativeDatabase.memory());
}

bool _configured = false;

void _setupSqlite() {
  if (_configured) return;
  _configured = true;
  if (!Platform.isWindows) return;
  for (final path in const [
    'build/windows/x64/runner/Debug/sqlite3.dll',
    'build/windows/x64/runner/Release/sqlite3.dll',
  ]) {
    final file = File(path);
    if (file.existsSync()) {
      final absolute = file.absolute.path;
      open.overrideFor(
        OperatingSystem.windows,
        () => DynamicLibrary.open(absolute),
      );
      return;
    }
  }
}
