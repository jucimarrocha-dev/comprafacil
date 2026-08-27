/// Regra única de resolução de conflito do sync (last-write-wins).
///
/// Estava reescrita à mão em cada `_apply*` do [SyncService], com variações
/// sutis entre elas — foi nessas variações que moraram os bugs do orçamento
/// (sobrescrevia sem critério) e dos lembretes. Aqui a regra tem um dono só.
library;

/// O registro remoto deve substituir o local?
///
/// - [remoteUpdatedAt] null: o servidor não sabe quando o registro mudou,
///   então não pode reivindicar vitória. Mantém o local.
/// - [localUpdatedAt] null: registro anterior ao carimbo (schema antigo).
///   O remoto vence, EXCETO se houver alteração local pendente
///   ([localIsDirty]) — sem carimbo não dá para provar que o remoto é mais
///   novo, e descartar a edição do usuário é o pior erro possível.
/// - Empate: mantém o local. Reaplicar o mesmo carimbo só geraria escrita
///   à toa e limparia flags indevidamente.
bool remoteWins({
  required DateTime? localUpdatedAt,
  required DateTime? remoteUpdatedAt,
  bool localIsDirty = false,
}) {
  if (remoteUpdatedAt == null) return false;
  if (localUpdatedAt == null) return !localIsDirty;
  return remoteUpdatedAt.isAfter(localUpdatedAt);
}
