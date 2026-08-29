import 'package:comprafacil/core/sync/lww.dart';
import 'package:flutter_test/flutter_test.dart';

/// A regra que decide se um lembrete local deve subir para o servidor.
///
/// Existe porque o push era cego: mandava todos os lembretes com o estado
/// local, sempre. Ao disparar um lembrete único o cron marca
/// `enabled = false` no servidor; o app respondia mandando `enabled = true`
/// de volta, com carimbo mais antigo, e o lembrete tocava de novo no minuto
/// seguinte. Foi observado em uso real: uma notificação "uma única vez"
/// chegou duas vezes.
///
/// Espelha `aindaNaoSubiuOuEMaisNovo` em SyncService._push.
bool deveSubir({
  required DateTime? carimboRemoto,
  required DateTime carimboLocal,
}) {
  if (carimboRemoto == null) return true;
  return carimboLocal.isAfter(carimboRemoto);
}

void main() {
  final antes = DateTime(2026, 8, 29, 10, 0);
  final depois = DateTime(2026, 8, 29, 10, 5);

  test('lembrete novo, ainda ausente no servidor, sobe', () {
    expect(
      deveSubir(carimboRemoto: null, carimboLocal: antes),
      isTrue,
    );
  });

  test('edição local mais nova que o servidor sobe', () {
    expect(
      deveSubir(carimboRemoto: antes, carimboLocal: depois),
      isTrue,
    );
  });

  test('NÃO sobe por cima do disparo que o servidor acabou de registrar',
      () {
    // O cron desativou o lembrete às 10:05. O app ainda tem o estado de
    // 10:00 (enabled=true). Subir isso ressuscitaria o lembrete.
    expect(
      deveSubir(carimboRemoto: depois, carimboLocal: antes),
      isFalse,
      reason: 'push cego aqui faz o lembrete unico tocar duas vezes',
    );
  });

  test('empate não sobe (evita reescrita à toa a cada ciclo)', () {
    expect(
      deveSubir(carimboRemoto: antes, carimboLocal: antes),
      isFalse,
    );
  });

  test('a regra de desempate do pull continua valendo', () {
    // O outro lado da mesma moeda: o servidor mais novo vence no pull.
    expect(
      remoteWins(localUpdatedAt: antes, remoteUpdatedAt: depois),
      isTrue,
    );
  });
}
