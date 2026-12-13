import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:projek_tugas_akhir/screens/profile_photo_review_screen.dart';
import 'package:projek_tugas_akhir/theme/app_theme.dart';

void main() {
  for (final usePhoto in [false, true]) {
    testWidgets('photo review returns explicit consent: $usePhoto', (tester) async {
      Intl.defaultLocale = 'id_ID';
      final directory = Directory.systemTemp.createTempSync('flowly_review_');
      final photo = File('${directory.path}/photo.png');
      // Valid single-pixel PNG used only to exercise the preview and its buttons.
      photo.writeAsBytesSync([137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1,8,6,0,0,0,31,21,196,137,0,0,0,11,73,68,65,84,120,156,99,96,0,2,0,0,5,0,1,169,245,228,197,0,0,0,0,73,69,78,68,174,66,96,130]);
      addTearDown(() => directory.deleteSync(recursive: true));
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      bool? result;
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Builder(
        builder: (context) => Scaffold(body: TextButton(
          child: const Text('Open'),
          onPressed: () async {
            result = await Navigator.push<bool>(context, MaterialPageRoute(
              builder: (_) => ProfilePhotoReviewScreen(path: photo.path)));
          },
        )),
      )));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final button = find.byIcon(usePhoto ? Icons.check_rounded : Icons.close_rounded);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(result, usePhoto);
      expect(tester.takeException(), isNull);
    });
  }
}
