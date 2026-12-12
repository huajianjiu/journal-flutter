import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:journal/core/app_theme_colors.dart';
import 'package:journal/pages/tabbar_layout/ai_floating_ball.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    Get.put<SharedPreferences>(preferences);
  });

  tearDown(Get.reset);

  testWidgets('AI orb renders its static mark', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: const [
            AppThemeColors(
              backgroundColor: Colors.white,
              primaryText: Color(0xFF2D3436),
              secondaryText: Color(0xFF697279),
              cardBackground: Colors.white,
              chartLine: Color(0xFF1677FF),
              chartPalette: [Color(0xFF1677FF)],
              navActive: Color(0xFF1677FF),
              navInactive: Color(0xFF697279),
              mainButtonBg: Color(0xFF1677FF),
              mainButtonIcon: Colors.white,
              brandColor: Color(0xFF1677FF),
              onBrandColor: Colors.white,
              dangerColor: Color(0xFFFF4757),
              outlineBorder: Color(0xFFE6F4FF),
            ),
          ],
        ),
        home: const Scaffold(body: AiFloatingBall()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.byKey(const ValueKey('ai-orb-static-mark')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
