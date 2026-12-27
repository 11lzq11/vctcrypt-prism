// UI smoke tests for the prism_ui port: every tab on a phone and a
// desktop window, first-launch onboarding, the password generator sheet
// and the Help page must build and lay out without exceptions.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vctcrypt/i18n/strings.dart';
import 'package:vctcrypt/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpApp(
    WidgetTester tester,
    Size size,
    int tab, {
    int glassIndex = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(VCTCryptApp(
      initialLang: AppLanguage.english,
      initialThemeIndex: 0,
      initialAutoLockMinutes: -1,
      initialStartTab: tab,
      initialOnboarded: true,
      initialGlassIndex: glassIndex,
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final entry in {
    'mobile': const Size(400, 800),
    'desktop': const Size(1200, 800),
  }.entries) {
    for (var tab = 0; tab < 5; tab++) {
      testWidgets('home ${entry.key} tab $tab', (tester) async {
        await pumpApp(tester, entry.value, tab);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('onboarding dialog renders on first launch', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(VCTCryptApp(
      initialLang: AppLanguage.english,
      initialThemeIndex: 0,
      initialAutoLockMinutes: -1,
      initialStartTab: 0,
      initialOnboarded: false,
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('password generator sheet opens', (tester) async {
    await pumpApp(tester, const Size(400, 800), 0);
    final s = AppStrings.of(AppLanguage.english);
    await tester.tap(find.byTooltip(s.generatorTitle));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text(s.genRegenerate), findsOneWidget);
  });

  testWidgets('help page opens', (tester) async {
    await pumpApp(tester, const Size(400, 800), 0);
    final s = AppStrings.of(AppLanguage.english);
    await tester.tap(find.byTooltip(s.helpTitle));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text(s.helpTitle), findsWidgets);
  });

  testWidgets('glass strength tiers build and persist', (tester) async {
    await pumpApp(tester, const Size(400, 800), 4);
    final s = AppStrings.of(AppLanguage.english);
    for (final label in [s.glassLiquid, s.glassOff, s.glassFrosted]) {
      final segment = find.text(label).first;
      await tester.ensureVisible(segment);
      await tester.tap(segment);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('glass'), 1);
  });

  testWidgets('liquid tier renders the encrypt screen', (tester) async {
    await pumpApp(tester, const Size(400, 800), 0, glassIndex: 2);
    expect(tester.takeException(), isNull);
  });
}
