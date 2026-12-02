import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class _NominalInputFormatter extends TextInputFormatter {
  static final _nonDigits = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;

    final digits = newValue.text.replaceAll(_nonDigits, '');
    final limitedDigits = digits.length > 12 ? digits.substring(0, 12) : digits;
    final formatted = formatNominalInput(limitedDigits);
    final selection = newValue.selection;
    if (!selection.isValid) {
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection(
        baseOffset: _formattedOffset(
          formatted,
          _digitCountBefore(newValue.text, selection.baseOffset),
        ),
        extentOffset: _formattedOffset(
          formatted,
          _digitCountBefore(newValue.text, selection.extentOffset),
        ),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
    );
  }

  int _digitCountBefore(String text, int offset) {
    final end = offset < 0
        ? 0
        : offset > text.length
        ? text.length
        : offset;
    return text.substring(0, end).replaceAll(_nonDigits, '').length;
  }

  int _formattedOffset(String text, int digitCount) {
    if (digitCount <= 0) return 0;
    var digitsFound = 0;
    for (var index = 0; index < text.length; index++) {
      if (_nonDigits.hasMatch(text[index])) continue;
      digitsFound++;
      if (digitsFound == digitCount) return index + 1;
    }
    return text.length;
  }
}

class AmountFormField extends StatelessWidget {
  const AmountFormField({
    super.key,
    required this.controller,
    required this.label,
    this.allowEmpty = false,
  });

  final TextEditingController controller;
  final String label;
  final bool allowEmpty;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [_NominalInputFormatter()],
      decoration: appInput(label, prefixText: 'Rp '),
      validator: (value) {
        if (allowEmpty && (value == null || value.isEmpty)) return null;
        final amount = tryParseNominal(value);
        if (amount == null || (!allowEmpty && amount <= 0)) {
          return tr('Nominal harus lebih dari 0');
        }
        return null;
      },
    );
  }
}
