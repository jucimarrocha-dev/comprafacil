import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' show ClientException;
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../features/auth/presentation/providers.dart';
import '../../features/family/presentation/providers.dart';
import '../../features/shopping_list/presentation/providers.dart';
import '../prefs.dart';
import 'sync_service.dart';

enum SyncStatus {
  /// Sem login ou sem família — app 100% local.
  disabled,
  syncing,
  synced,
  error,
}

class SyncController extends Notifier<SyncStatus> {
  SyncService? _service;
  Timer? _timer;

  /// Trava de reentrância. O timer dispara a cada 30s, mas o push sobe as
  /// fotos uma a uma — em rede ruim um sync passa disso e o próximo
  /// começaria por cima, com dois pushes mexendo nas mesmas flags.
  bool _running = false;

  /// Última falha, para a tela de diagnóstico. O ícone de nuvem só diz
  /// "deu erro"; sem isto não sobra nem o motivo.
  Object? lastError;

  @override
  SyncStatus build() {
    ref.onDispose(_stop);
    _stop();

    final session = ref.watch(sessionProvider);
    final family = ref.watch(familyProvider).value;
    if (session == null || family == null) return SyncStatus.disabled;

    _service = SyncService(
      db: ref.watch(appDatabaseProvider),
      client: ref.watch(supabaseClientProvider),
      prefs: ref.watch(sharedPreferencesProvider),
      familyId: family.id,
    );
    _service!.startRealtime();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => syncNow());
    Future.microtask(syncNow);
    return SyncStatus.synced;
  }

  /// Teto de duração de um ciclo. Sem ele, uma requisição que trava (rede
  /// ruim, servidor sem resposta) deixaria [_running] em `true` para
  /// sempre e TODO sync seguinte sairia pela cláusula de guarda — só
  /// reabrir o app destravaria. Melhor abortar e tentar de novo em 30s.
  static const _timeout = Duration(seconds: 90);

  Future<void> syncNow() async {
    final service = _service;
    if (service == null || _running) return;
    _running = true;
    state = SyncStatus.syncing;
    try {
      await service.syncNow().timeout(_timeout);
      lastError = null;
      state = SyncStatus.synced;
    } catch (e, st) {
      // Antes isto era `catch (_)`: o erro sumia e o usuário ficava só com
      // o ícone vermelho. O sync é a parte mais frágil do app; quando ele
      // para de funcionar para alguém da família, precisamos do rastro.
      //
      // Mas "sem internet agora" não é um bug -- é o estado normal de um
      // app offline-first, e o timer de 30s bate nisso o tempo todo (metrô,
      // elevador, mercado sem sinal). Manda pro Sentry só o que não é só
      // "a rede caiu": isso ainda aparece na tela de diagnóstico local.
      lastError = e;
      if (!_isConnectivityError(e)) {
        await Sentry.captureException(e, stackTrace: st);
      }
      state = SyncStatus.error;
    } finally {
      _running = false;
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _service?.dispose();
    _service = null;
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncStatus>(SyncController.new);

/// `true` para exceções que só significam "sem rede agora" -- não vale a
/// pena reportar isso como erro de aplicação.
bool _isConnectivityError(Object e) =>
    e is SocketException || e is ClientException || e is TimeoutException;
