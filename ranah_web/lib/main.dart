import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import 'app/ranah_app.dart';
import 'pages/welcome_page.dart';
import 'theme/ranah_theme.dart';
import 'widgets/ranah_viewport.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _showWelcome = true;

  @override
  void initState() {
    super.initState();
    ranahThemeController.load();
  }

  void _finishWelcome() {
    if (!mounted || !_showWelcome) return;
    setState(() => _showWelcome = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ranahThemeController,
      builder: (context, _) => MaterialApp(
        title: 'RANAH',
        debugShowCheckedModeBanner: false,
        theme: RanahTheme.light,
        darkTheme: RanahTheme.dark,
        themeMode: ranahThemeController.mode,
        themeAnimationDuration: Duration.zero,
        home: Builder(
          builder: (context) => AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 420),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.015),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: _showWelcome
                ? WelcomePage(
                    key: const ValueKey('web-welcome'),
                    onFinished: _finishWelcome,
                  )
                : const RanahShell(key: ValueKey('ranah-shell')),
          ),
        ),
        builder: (context, child) => RanahViewport(
          builder: (context) => RanahThemeTransitionHost(
            controller: ranahThemeController,
            child: RanahTextSize(
              child: RanahGlobalSimulationHost(
                child: RanahTooltipFocus(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
