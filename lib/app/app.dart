import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/design_system/theme/smart_money_theme.dart';
import 'providers.dart';
import 'routing/app_router.dart';
import 'shell/app_lock_gate.dart';

class SmartMoneyApp extends ConsumerStatefulWidget {
  const SmartMoneyApp({super.key});

  @override
  ConsumerState<SmartMoneyApp> createState() => _SmartMoneyAppState();
}

class _SmartMoneyAppState extends ConsumerState<SmartMoneyApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createSmartMoneyRouter();
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themePref = ref.watch(themePreferenceProvider);
    return MaterialApp.router(
      title: 'Smart Money',
      debugShowCheckedModeBanner: false,
      theme: SmartMoneyThemeEngine.buildTheme(
        themePref.family,
        Brightness.light,
      ),
      darkTheme: SmartMoneyThemeEngine.buildTheme(
        themePref.family,
        Brightness.dark,
      ),
      themeMode: themePref.themeMode,
      routerConfig: _router,
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
