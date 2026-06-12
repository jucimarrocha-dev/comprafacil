import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/shopping_list/presentation/providers.dart';
import '../database/app_database.dart';

/// Mantém o widget de tela inicial em dia com a lista ativa
/// (a mais recente em planejamento/compras e seus itens pendentes).
final homeWidgetUpdaterProvider = Provider<void>((ref) {
  if (!Platform.isAndroid) return;

  final lists = ref.watch(listsProvider).value;
  if (lists == null) return;

  final active = lists
      .where(
        (l) =>
            l.status == ListStatus.planning ||
            l.status == ListStatus.shopping,
      )
      .firstOrNull;

  String title;
  String body;
  if (active == null) {
    title = 'Lista Fácil';
    body = 'Nenhuma lista ativa.\nToque para criar! 🛒';
  } else {
    title = active.name;
    final items = ref.watch(listItemsProvider(active.id)).value ?? const [];
    final pending = items.where((e) => !e.item.isChecked).toList();
    if (items.isEmpty) {
      body = 'Lista vazia — toque para adicionar itens.';
    } else if (pending.isEmpty) {
      body = 'Tudo comprado! 🎉';
    } else {
      body = [
        for (final e in pending.take(7)) '⬜ ${e.product.name}',
        if (pending.length > 7) '… e mais ${pending.length - 7}',
      ].join('\n');
    }
  }

  // Fire-and-forget: falha no widget nunca afeta o app.
  Future(() async {
    try {
      await HomeWidget.saveWidgetData<String>('title', title);
      await HomeWidget.saveWidgetData<String>('items', body);
      await HomeWidget.updateWidget(androidName: 'ListWidgetProvider');
    } catch (_) {}
  });
});
