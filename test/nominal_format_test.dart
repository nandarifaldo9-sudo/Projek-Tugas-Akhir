import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:projek_tugas_akhir/utils/format.dart';
import 'package:projek_tugas_akhir/widgets/amount_form_field.dart';

void main() {
  test('rupiah uses periods for grouping in every app locale', () {
    final previousLocale = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previousLocale);
    Intl.defaultLocale = 'en_US';

    expect(formatNominal(123456789), '123.456.789');
    expect(formatNominalInput('123456789'), '123.456.789');
    expect(parseNominal('123.456.789'), 123456789);
    expect(rupiah(123456789), 'Rp 123.456.789');
  });

  testWidgets('nominal field groups typed digits without changing its value', (
    tester,
  ) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: AmountFormField(controller: controller, label: 'Nominal'),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '123456789');

    expect(controller.text, '123.456.789');
    expect(formKey.currentState!.validate(), isTrue);
    expect(parseNominal(controller.text), 123456789);
  });
}
