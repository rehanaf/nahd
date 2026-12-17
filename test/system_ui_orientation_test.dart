import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:id_animate/features/project_management/controllers/app_controller.dart';
import 'package:id_animate/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('portrait: solid themed strips behind system bars', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(IdAnimateApp(app: AppController()));
    await tester.pump();

    expect(find.byKey(const ValueKey('systemBarTopBg')), findsOneWidget);
    expect(find.byKey(const ValueKey('systemBarBottomBg')), findsOneWidget);
    final topRect = tester.getRect(
      find.byKey(const ValueKey('systemBarTopBg')),
    );
    expect(topRect.height, 24);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape: no system bar strips (system UI hidden)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(IdAnimateApp(app: AppController()));
    await tester.pump();

    expect(find.byKey(const ValueKey('systemBarTopBg')), findsNothing);
    expect(find.byKey(const ValueKey('systemBarBottomBg')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
