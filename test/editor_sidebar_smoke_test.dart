import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:id_animate/core/models/figure.dart';
import 'package:id_animate/core/models/figure_animation.dart';
import 'package:id_animate/core/project_storage.dart';
import 'package:id_animate/core/theme/app_theme.dart';
import 'package:id_animate/features/editor/controllers/editor_controller.dart';
import 'package:id_animate/features/editor/screens/editor_screen.dart';
import 'package:id_animate/features/editor/widgets/editor_buttons.dart';

Figure _fig() {
  final fig = Figure();
  final a0 = fig.addPoint(0, 0);
  final a1 = fig.addPoint(100, 0);
  fig.createSegment('line', a0, a1);
  fig.rootIndices = [a0];
  return fig;
}

Widget _app(EditorController c) => MaterialApp(
  theme: buildAppTheme(Brightness.dark),
  home: EditorScreen(controller: c, onBack: () {}),
);

void main() {
  testWidgets(
    'animate: figure tools are sub-tools of Figure Properties group',
    (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = EditorController(
        editorMode: EditorMode.animate,
        projectType: ProjectType.animation,
        initialFigure: _fig(),
        initialAnimation: FigureAnimation()..duration = 5,
      );
      c.setSelectedSegment(c.figure.segments.first.id);
      await tester.pumpWidget(_app(c));
      await tester.pump();

      // Group buttons on the left sidebar; figure tools hidden until opened.
      expect(find.byTooltip('Figure Properties'), findsOneWidget);
      expect(find.byTooltip('Panels'), findsOneWidget);
      expect(find.byTooltip('Delete / Visibility'), findsNothing);

      // No right-sidebar buttons: their tools appear only inside Panels group.
      await tester.tap(find.byTooltip('Panels'));
      await tester.pump();
      expect(find.byTooltip('Frames'), findsOneWidget);
      expect(find.byTooltip('Animation Settings'), findsOneWidget);
      expect(find.byTooltip('Properties'), findsOneWidget);

      await tester.tap(find.byTooltip('Figure Properties'));
      await tester.pump();
      expect(find.byTooltip('Delete / Visibility'), findsOneWidget);
      expect(find.byTooltip('Paste Pose'), findsOneWidget);

      // Add Figure panel: its ListTiles need a Material ancestor inside
      // the panel itself, otherwise hover/splash ink is painted behind
      // the opaque SideToolPanel background and never shows.
      await tester.tap(find.byTooltip('Add Figure'));
      await tester.pump();
      expect(find.byType(ListTile), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(SideToolPanel).first,
          matching: find.byType(Material),
        ),
        findsOneWidget,
      );
      expect(find.text('Basic Shape'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('figure: Panels group holds Properties and Layers sub-tools', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = EditorController(
      editorMode: EditorMode.figure,
      projectType: ProjectType.figure,
      initialFigure: _fig(),
    );
    await tester.pumpWidget(_app(c));
    await tester.pump();
    expect(find.byTooltip('Panels'), findsOneWidget);
    await tester.tap(find.byTooltip('Panels'));
    await tester.pump();
    expect(find.byTooltip('Properties'), findsOneWidget);
    expect(find.byTooltip('Layers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
