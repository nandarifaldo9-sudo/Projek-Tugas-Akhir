import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_tugas_akhir/theme/app_theme.dart';
import 'package:projek_tugas_akhir/theme/category_visuals.dart';

void main() {
  testWidgets('semantic text colors meet 4.5:1 contrast in both themes', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      late Map<String, Color> textColors;
      await tester.pumpWidget(
        MaterialApp(
          home: Theme(
            data: theme,
            child: Builder(
              builder: (context) {
                textColors = {
                  'income': context.incomeText,
                  'expense': context.expenseText,
                  'warning': context.warningText,
                  'teal': context.tealText,
                  'error': Theme.of(context).colorScheme.error,
                };
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      for (final entry in textColors.entries) {
        expect(
          _contrast(entry.value, theme.colorScheme.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} ${entry.key} on surface',
        );
        expect(
          _contrast(entry.value, theme.scaffoldBackgroundColor),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} ${entry.key} on background',
        );
      }
    }
  });

  testWidgets('category icons keep readable contrast in both themes', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      late List<(Color, Color)> colors;
      await tester.pumpWidget(
        MaterialApp(
          home: Theme(
            data: theme,
            child: Builder(
              builder: (context) {
                colors = [
                  for (final color in visualColorPalette)
                    (
                      CategoryVisual(
                        icon: Icons.category,
                        color: color,
                      ).iconColor(context),
                      Color.alphaBlend(
                        color.withValues(alpha: 0.14),
                        theme.colorScheme.surface,
                      ),
                    ),
                ];
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      for (final (foreground, background) in colors) {
        expect(_contrast(foreground, background), greaterThanOrEqualTo(3));
      }
    }
  });
}

double _contrast(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}
