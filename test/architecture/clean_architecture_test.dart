import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_money/core/design_system/theme/smart_money_theme.dart';

void main() {
  test('domain finance layer has zero Flutter, SQLite, or HTTP imports', () {
    final financeDir = Directory('lib/core/finance');
    expect(financeDir.existsSync(), isTrue);
    for (final file in financeDir.listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final content = file.readAsStringSync();
      expect(
        content.contains("package:flutter/"),
        isFalse,
        reason: '${file.path} imports Flutter!',
      );
      expect(
        content.contains("package:material_ui/"),
        isFalse,
        reason: '${file.path} imports material_ui!',
      );
      expect(
        content.contains("package:sqflite"),
        isFalse,
        reason: '${file.path} imports sqflite!',
      );
      expect(
        content.contains("package:http"),
        isFalse,
        reason: '${file.path} imports http!',
      );
      expect(
        content.contains("package:go_router"),
        isFalse,
        reason: '${file.path} imports go_router!',
      );
    }
  });

  test('presentation layer never imports sqflite directly', () {
    final featuresDir = Directory('lib/features');
    for (final entity
        in featuresDir.listSync(recursive: true).whereType<File>()) {
      if (!entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      expect(
        content.contains('package:sqflite'),
        isFalse,
        reason:
            '${entity.path} violates Clean Architecture by importing sqflite directly!',
      );
    }
  });

  test('all 20 theme appearances (10 families x Light/Dark) are distinct and retain hue', () {
    expect(SmartMoneyThemeFamily.values.length, 10);
    final lightPrimaries = <Color>{};
    final darkBgColors = <Color>{};
    for (final fam in SmartMoneyThemeFamily.values) {
      final light = SmartMoneyThemeEngine.tokensFor(fam, Brightness.light);
      final dark = SmartMoneyThemeEngine.tokensFor(fam, Brightness.dark);
      lightPrimaries.add(light.primary);
      darkBgColors.add(dark.bgGradient.colors.first);
      expect(light.bgGradient.colors.length, 3);
      expect(dark.bgGradient.colors.length, 3);
      expect(light.chromeGradient.colors.length, 3);
      expect(dark.chromeGradient.colors.length, 3);
      expect(dark.bgGradient.colors.first, isNot(Colors.black));
    }
    expect(lightPrimaries.length, 10);
    expect(darkBgColors.length, 10);
  });
}
