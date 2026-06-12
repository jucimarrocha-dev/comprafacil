import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/prefs.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

/// Tema claro/escuro, persistido em shared_preferences.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'themeMode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(sharedPreferencesProvider).setString(_key, state.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class CompraFacilApp extends ConsumerWidget {
  const CompraFacilApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Material You: no Android 12+ usa as cores do papel de parede do
    // usuário; nos demais, o verde da marca.
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp.router(
        title: 'Lista Fácil',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.fromDynamic(Brightness.light, lightDynamic),
        darkTheme: AppTheme.fromDynamic(Brightness.dark, darkDynamic),
        themeMode: ref.watch(themeModeProvider),
        routerConfig: ref.watch(appRouterProvider),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('pt', 'BR')],
        locale: const Locale('pt', 'BR'),
      ),
    );
  }
}
