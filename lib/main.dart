import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/project_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/editor/controllers/editor_controller.dart';
import 'features/editor/screens/editor_screen.dart';
import 'features/project_management/controllers/app_controller.dart';
import 'features/project_management/screens/main_menu_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = await AppController.load();
  runApp(IdAnimateApp(app: app));
}

String? _lastSystemUiKey;

/// Applies the orientation-dependent system UI:
/// - Portrait: system bars (clock/battery/status + navigation) stay
///   visible with a solid background following the theme
///   (`palette.background`). Edge-to-edge is kept so existing layout
///   insets are unchanged; the opaque bar colours are set here and the
///   solid strips drawn by [IdAnimateApp]'s builder guarantee the themed
///   colour behind the bars even on platforms that force transparent
///   system bars (Android 15+), so app/editor content never bleeds
///   through to the top/bottom system areas.
/// - Landscape: the whole system UI is hidden (immersive-sticky), so
///   the status/navigation bars, clock and battery do not show.
void _scheduleSystemChromeUi(Brightness brightness, Orientation orientation) {
  final key = '${orientation.name}:${brightness.name}';
  if (_lastSystemUiKey == key) return;
  _lastSystemUiKey = key;
  final palette = brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
  final isDark = brightness == Brightness.dark;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(() async {
      try {
        if (orientation == Orientation.landscape) {
          await SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.immersiveSticky,
          );
        } else {
          await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: palette.background,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: palette.background,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarDividerColor: Colors.transparent,
            ),
          );
        }
      } catch (_) {
        // Channel unavailable (web/tests): drawn strips still apply.
      }
    }());
  });
}

class IdAnimateApp extends StatelessWidget {
  final AppController app;

  const IdAnimateApp({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final themeMode = app.themeMode;
        final brightness = app.brightness(context);
        return MaterialApp(
          title: "I'd Animate",
          debugShowCheckedModeBanner: false,
          themeMode: themeMode == 'light'
              ? ThemeMode.light
              : themeMode == 'dark'
              ? ThemeMode.dark
              : ThemeMode.system,
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          home: Root(app: app, brightness: brightness),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            final themeBrightness = Theme.of(context).brightness;
            _scheduleSystemChromeUi(themeBrightness, media.orientation);
            final palette = Theme.of(context).appColors;
            final isPortrait = media.orientation == Orientation.portrait;
            return Stack(
              children: [
                ?child,
                // Solid themed strips behind the system bars (portrait
                // only). They cover exactly the status/navigation inset
                // areas — e.g. in the editor the canvas background no
                // longer shows through behind the clock/battery bar.
                // Landscape hides the system UI entirely, so no strips.
                if (isPortrait && media.padding.top > 0)
                  Positioned(
                    key: const ValueKey('systemBarTopBg'),
                    top: 0,
                    left: 0,
                    right: 0,
                    height: media.padding.top,
                    child: IgnorePointer(
                      child: ColoredBox(color: palette.background),
                    ),
                  ),
                if (isPortrait && media.padding.bottom > 0)
                  Positioned(
                    key: const ValueKey('systemBarBottomBg'),
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: media.padding.bottom,
                    child: IgnorePointer(
                      child: ColoredBox(color: palette.background),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class Root extends StatefulWidget {
  final AppController app;
  final Brightness brightness;

  const Root({super.key, required this.app, required this.brightness});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  EditorController? _editor;
  bool _loadingEditor = false;
  ProjectType _lastTab = ProjectType.animation;

  Future<void> _openProject(String id, ProjectType type) async {
    setState(() => _loadingEditor = true);
    final controller = await EditorController.load(
      mode: type == ProjectType.figure ? EditorMode.figure : EditorMode.animate,
      projectId: id,
      projectType: type,
    );
    if (!mounted) return;
    setState(() {
      _loadingEditor = false;
      _editor = controller;
    });
  }

  void _closeEditor() {
    final editor = _editor;
    setState(() => _editor = null);
    if (editor != null) {
      editor.disposeSave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final editor = _editor;
    if (_loadingEditor) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (editor != null) {
      return EditorScreen(controller: editor, onBack: _closeEditor);
    }
    return MainMenuScreen(
      app: widget.app,
      onOpenProject: _openProject,
      initialTab: _lastTab,
      onTabChanged: (t) => _lastTab = t,
    );
  }
}
