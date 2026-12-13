import 'package:flutter/material.dart' hide Text;

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../theme/category_visuals.dart';

class VisualPicker extends StatelessWidget {
  const VisualPicker({
    super.key,
    required this.icons,
    required this.selectedIcon,
    required this.selectedColor,
    required this.onIconSelected,
    required this.onColorSelected,
  });

  final Map<String, IconData> icons;
  final String? selectedIcon;
  final int? selectedColor;
  final ValueChanged<String> onIconSelected;
  final ValueChanged<int> onColorSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ikon',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: icons.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemBuilder: (context, index) {
            final entry = icons.entries.elementAt(index);
            final selected = entry.key == selectedIcon;
            return IconButton(
              tooltip: entry.key,
              onPressed: () => onIconSelected(entry.key),
              style: IconButton.styleFrom(
                backgroundColor: selected
                    ? scheme.secondaryContainer
                    : scheme.surfaceContainerHighest,
                foregroundColor: selected
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: selected ? scheme.primary : Colors.transparent,
                  ),
                ),
              ),
              icon: Icon(entry.value),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Warna',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final color in visualColorPalette)
              Semantics(
                button: true,
                selected: color.toARGB32() == selectedColor,
                label:
                    '${tr('Pilih warna')} ${color.toARGB32().toRadixString(16)}',
                child: InkWell(
                  onTap: () => onColorSelected(color.toARGB32()),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color.toARGB32() == selectedColor
                            ? scheme.onSurface
                            : scheme.outlineVariant,
                        width: color.toARGB32() == selectedColor ? 3 : 1,
                      ),
                    ),
                    child: color.toARGB32() == selectedColor
                        ? const Icon(Icons.check_rounded, color: Colors.white)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
