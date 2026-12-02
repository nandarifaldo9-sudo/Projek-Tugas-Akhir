import 'package:flutter/widgets.dart' as w;

import 'app_strings.dart';

/// Pengganti `Text` bawaan Flutter yang menerjemahkan isinya lewat [tr].
///
/// Pakai dengan: `import 'package:flutter/material.dart' hide Text;` lalu
/// `import '../l10n/translated_text.dart';`. Gunakan `translate: false` untuk
/// teks yang berasal dari data pengguna.
class Text extends w.StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
    this.translate = true,
  });

  final String data;
  final w.TextStyle? style;
  final w.StrutStyle? strutStyle;
  final w.TextAlign? textAlign;
  final w.TextDirection? textDirection;
  final w.Locale? locale;
  final bool? softWrap;
  final w.TextOverflow? overflow;
  final w.TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final w.TextWidthBasis? textWidthBasis;
  final w.TextHeightBehavior? textHeightBehavior;
  final w.Color? selectionColor;
  final bool translate;

  @override
  w.Widget build(w.BuildContext context) {
    return w.ValueListenableBuilder<int>(
      valueListenable: translationRevision,
      builder: (context, revision, child) => w.Text(
        translate ? tr(data) : data,
        style: style,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior,
        selectionColor: selectionColor,
      ),
    );
  }
}
