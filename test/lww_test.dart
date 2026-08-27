import 'package:comprafacil/core/sync/lww.dart';
import 'package:flutter_test/flutter_test.dart';

/// A regra de desempate do sync. Cada caso aqui corresponde a uma forma
/// real de perder dados que já aconteceu no projeto.
void main() {
  final antigo = DateTime(2026, 1, 1);
  final novo = DateTime(2026, 6, 1);

  test('remoto mais novo vence', () {
    expect(
      remoteWins(localUpdatedAt: antigo, remoteUpdatedAt: novo),
      isTrue,
    );
  });

  test('remoto mais velho perde', () {
    expect(
      remoteWins(localUpdatedAt: novo, remoteUpdatedAt: antigo),
      isFalse,
    );
  });

  test('empate mantém o local (não reescreve à toa)', () {
    expect(
      remoteWins(localUpdatedAt: novo, remoteUpdatedAt: novo),
      isFalse,
    );
  });

  test('remoto sem carimbo nunca vence', () {
    // Era o caso do orçamento: o pull sobrescrevia o local sem ter como
    // provar que era mais novo.
    expect(
      remoteWins(localUpdatedAt: antigo, remoteUpdatedAt: null),
      isFalse,
    );
    expect(
      remoteWins(localUpdatedAt: null, remoteUpdatedAt: null),
      isFalse,
    );
  });

  test('local sem carimbo cede para o remoto', () {
    // Registro anterior à migração: o servidor é a melhor fonte.
    expect(
      remoteWins(localUpdatedAt: null, remoteUpdatedAt: novo),
      isTrue,
    );
  });

  test('local sem carimbo MAS com alteração pendente é preservado', () {
    // O caso perigoso: sem carimbo local e com edição que ainda não subiu,
    // deixar o remoto vencer descarta o que o usuário acabou de digitar.
    expect(
      remoteWins(
        localUpdatedAt: null,
        remoteUpdatedAt: novo,
        localIsDirty: true,
      ),
      isFalse,
    );
  });
}
