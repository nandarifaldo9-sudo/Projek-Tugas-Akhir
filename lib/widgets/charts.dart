import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Warna irisan diagram lingkaran (berulang bila kategori lebih dari 8).
const chartPalette = <Color>[
  Color(0xFF142D4E),
  Color(0xFF20B8A6),
  Color(0xFFF2A541),
  Color(0xFFE45B64),
  Color(0xFF6C8EBF),
  Color(0xFF8E7CC3),
  Color(0xFF7BC47F),
  Color(0xFFB0B8C4),
];

class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.values,
    this.size = 170,
    this.center,
    this.semanticLabel,
    this.colors,
    this.selectedIndex,
    this.onSegmentTap,
  });

  final List<int> values;
  final double size;
  final Widget? center;
  final String? semanticLabel;
  final List<Color>? colors;
  final int? selectedIndex;
  final ValueChanged<int>? onSegmentTap;

  @override
  Widget build(BuildContext context) {
    final chart = GestureDetector(
      onTapUp: onSegmentTap == null
          ? null
          : (details) {
              final index = _hitTest(details.localPosition);
              if (index != null) onSegmentTap!(index);
            },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _DonutPainter(
                values,
                colors: colors,
                selectedIndex: selectedIndex,
              ),
            ),
            ?center,
          ],
        ),
      ),
    );
    if (semanticLabel == null) return chart;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: chart,
    );
  }

  int? _hitTest(Offset position) {
    final dx = position.dx - size / 2;
    final dy = position.dy - size / 2;
    final distance = math.sqrt(dx * dx + dy * dy);
    final innerRadius = size * 0.39;
    final outerRadius = size * 0.5;
    if (distance < innerRadius || distance > outerRadius) return null;

    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total <= 0) return null;
    var angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    var accumulated = 0.0;
    for (var index = 0; index < values.length; index++) {
      final sweep = 2 * math.pi * values[index] / total;
      if (angle >= accumulated && angle < accumulated + sweep) return index;
      accumulated += sweep;
    }
    return null;
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, {this.colors, this.selectedIndex});

  final List<int> values;
  final List<Color>? colors;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (a, b) => a + b);
    if (total == 0) return;

    const gap = 0.025;
    final baseStroke = size.width * 0.22;
    final paint = Paint()..style = PaintingStyle.stroke;

    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = 2 * math.pi * values[i] / total;
      final stroke = baseStroke + (i == selectedIndex ? 5 : 0);
      final rect = Rect.fromLTWH(
        stroke / 2,
        stroke / 2,
        size.width - stroke,
        size.height - stroke,
      );
      paint
        ..strokeWidth = stroke
        ..color = (colors ?? chartPalette)[i % (colors ?? chartPalette).length];
      final actualGap = math.min(gap, sweep * 0.2);
      canvas.drawArc(
        rect,
        start + actualGap / 2,
        math.max(0, sweep - actualGap),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    if (values.length != oldDelegate.values.length) return true;
    for (var i = 0; i < values.length; i++) {
      if (values[i] != oldDelegate.values[i]) return true;
    }
    if (selectedIndex != oldDelegate.selectedIndex) return true;
    final oldColors = oldDelegate.colors ?? chartPalette;
    final currentColors = colors ?? chartPalette;
    if (currentColors.length != oldColors.length) return true;
    for (var i = 0; i < currentColors.length; i++) {
      if (currentColors[i] != oldColors[i]) return true;
    }
    return false;
  }
}

/// Diagram batang: pemasukan (hijau) dan pengeluaran (merah) per bulan.
class TrendBarChart extends StatefulWidget {
  const TrendBarChart({super.key, required this.data});

  final List<MonthTotal> data;

  @override
  State<TrendBarChart> createState() => _TrendBarChartState();
}

class _TrendBarChartState extends State<TrendBarChart> {
  static const double _barArea = 140;
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    var maxValue = 0;
    for (final m in widget.data) {
      if (m.income > maxValue) maxValue = m.income;
      if (m.expense > maxValue) maxValue = m.expense;
    }

    double heightOf(int v) {
      if (maxValue == 0 || v == 0) return 0;
      return math.max(3.0, _barArea * v / maxValue);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < widget.data.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _selectedIndex = i),
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    children: [
                      SizedBox(
                        height: _barArea,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _GridlinePainter(
                                  Theme.of(context).colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _Bar(
                                    heightOf(widget.data[i].income),
                                    AppColors.income,
                                  ),
                                  const SizedBox(width: 4),
                                  _Bar(
                                    heightOf(widget.data[i].expense),
                                    AppColors.expense,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bulanSingkat(widget.data[i].month),
                        style: TextStyle(
                          fontSize: 11,
                          color:
                              i == _selectedIndex || i == widget.data.length - 1
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight:
                              i == _selectedIndex || i == widget.data.length - 1
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            _LegendDot(AppColors.income, 'Masuk'),
            SizedBox(width: 16),
            _LegendDot(AppColors.expense, 'Keluar'),
          ],
        ),
        if (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < widget.data.length) ...[
          const SizedBox(height: 8),
          Text(
            '${bulanTahun(widget.data[_selectedIndex!].month)} · '
            '${tr('Masuk')} ${rupiah(widget.data[_selectedIndex!].income)} · '
            '${tr('Keluar')} ${rupiah(widget.data[_selectedIndex!].expense)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ],
        if (maxValue > 0) ...[
          const SizedBox(height: 4),
          Text(
            'Batang tertinggi: ${rupiah(maxValue)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.height, this.color);

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: 14,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    );
  }
}

class _GridlinePainter extends CustomPainter {
  const _GridlinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 0.7;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(
        Offset.zero.translate(0, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GridlinePainter oldDelegate) =>
      color != oldDelegate.color;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
