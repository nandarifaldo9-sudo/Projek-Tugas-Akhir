import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_tugas_akhir/widgets/charts.dart';

void main() {
  testWidgets('tapping a donut segment selects that segment', (tester) async {
    var selectedIndex = -1;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(
              child: DonutChart(
                values: const [60, 40],
                size: 200,
                center: Text('Selected $selectedIndex'),
                onSegmentTap: (index) => setState(() => selectedIndex = index),
              ),
            ),
          ),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(DonutChart));
    await tester.tapAt(center + const Offset(60, -60));
    await tester.pump();

    expect(selectedIndex, 0);
    expect(find.text('Selected 0'), findsOneWidget);
  });
}
