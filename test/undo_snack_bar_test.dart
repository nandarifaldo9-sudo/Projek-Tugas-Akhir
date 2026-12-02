import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_tugas_akhir/widgets/undo_snack_bar.dart';

void main() {
  testWidgets('undo snackbar shows the full message above its action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late ScaffoldMessengerState messenger;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              messenger = ScaffoldMessenger.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    const message = 'Target dan histori setorannya berhasil dihapus.';
    showUndoSnackBar(messenger, message: message, onUndo: () async => null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final messageText = tester.widget<Text>(find.text(message));
    final messageRect = tester.getRect(find.text(message));
    final actionRect = tester.getRect(find.text('URUNGKAN'));

    expect(messageText.maxLines, isNull);
    expect(actionRect.top, greaterThanOrEqualTo(messageRect.bottom));
  });
}
