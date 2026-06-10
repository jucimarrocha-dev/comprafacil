import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  Future<void> syncNow() async {
    final service = _service;
    if (service == null) return;
    state = SyncStatus.syncing;
    try {
      await service.syncNow();
      state = SyncStatus.synced;
    } catch (_) {
      state = SyncStatus.error;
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
