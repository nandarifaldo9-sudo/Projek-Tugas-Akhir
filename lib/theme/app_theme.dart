import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

class AppColors {
  AppColors._();

  static const navy = Color(0xFF142D4E); // primary
  static const teal = Color(0xFF20B8A6); // aksen, tombol aksi
  static const background = Color(0xFFF4F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const income = Color(0xFF16A36A);
  static const expense = Color(0xFFE45B64);
  static const incomeTextOnLight = Color(0xFF0E6B45);
  static const expenseTextOnLight = Color(0xFFB32632);
  static const warningTextOnLight = Color(0xFF7A4A00);
  static const tealTextOnLight = Color(0xFF08796E);
  static const incomeTextOnDark = Color(0xFF61D6A4);
  static const expenseTextOnDark = Color(0xFFFF8A8A);
  static const warningTextOnDark = Color(0xFFFFC56E);
  static const tealTextOnDark = Color(0xFF5ADBCD);

  static const incomeTint = Color(0x1F16A36A);
  static const expenseTint = Color(0x1FE45B64);
  static const tealTint = Color(0x3320B8A6);
  static const textSecondary = Color(0xFF5B6B80);
  static const border = Color(0xFFE3E8EF);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.navy,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.navy,
          onPrimary: Colors.white,
          secondary: AppColors.teal,
          onSecondary: AppColors.navy,
          surface: AppColors.surface,
          onSurface: AppColors.navy,
          error: AppColors.expenseTextOnLight,
        );
    return _build(
      const _Tokens(
        background: AppColors.background,
        surface: AppColors.surface,
        border: AppColors.border,
        ink: AppColors.navy,
        muted: AppColors.textSecondary,
        indicator: AppColors.tealTint,
        segmentedSelected: AppColors.navy,
        segmentedSelectedText: Colors.white,
        snackBar: AppColors.navy,
        snackBarText: Colors.white,
      ),
      scheme,
    );
  }

  static ThemeData get dark {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.teal,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.teal,
          onPrimary: AppColors.navy,
          secondary: AppColors.teal,
          onSecondary: AppColors.navy,
          surface: const Color(0xFF202C3A),
          onSurface: const Color(0xFFF2F5F8),
          error: AppColors.expenseTextOnDark,
        );
    return _build(
      const _Tokens(
        background: Color(0xFF101820),
        surface: Color(0xFF202C3A),
        border: Color(0xFF394757),
        ink: Color(0xFFF2F5F8),
        muted: Color(0xFFAFBAC6),
        indicator: Color(0x5520B8A6),
        segmentedSelected: AppColors.teal,
        segmentedSelectedText: AppColors.navy,
        snackBar: Color(0xFF33445A),
        snackBarText: Color(0xFFF2F5F8),
      ),
      scheme,
    );
  }

  /// Satu pembangun tema untuk terang dan gelap, supaya semua komponen
  /// (tombol, dialog, kolom isian, snackbar, dll.) tampil seragam.
  static ThemeData _build(_Tokens t, ColorScheme scheme) {
    OutlineInputBorder outline(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme.copyWith(
        outlineVariant: t.border,
        onSurfaceVariant: t.muted,
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: t.ink,
          height: 1.2,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: t.ink,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: t.ink,
          height: 1.35,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: t.ink,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: t.ink, height: 1.5),
        bodyMedium: TextStyle(fontSize: 14, color: t.muted, height: 1.45),
        bodySmall: TextStyle(fontSize: 12, color: t.muted, height: 1.4),
      ),
      fontFamily: 'Inter',
      scaffoldBackgroundColor: t.background,
      dividerColor: t.border,
      dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: t.background,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        titleSpacing: 20,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: t.ink,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.teal,
        foregroundColor: AppColors.navy,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        iconColor: scheme.primary,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: t.ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        height: 72,
        indicatorColor: t.indicator,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? t.ink : t.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? t.ink : t.muted);
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? t.segmentedSelected
                : t.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? t.segmentedSelectedText
                : t.ink,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: t.border)),
          shape: WidgetStatePropertyAll(buttonShape),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: AppColors.navy,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          minimumSize: const Size(64, 48),
          side: BorderSide(color: t.border),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: t.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        labelStyle: TextStyle(color: t.muted),
        hintStyle: TextStyle(color: t.muted),
        border: outline(t.border),
        enabledBorder: outline(t.border),
        focusedBorder: outline(AppColors.teal, 2),
        errorBorder: outline(AppColors.expense),
        focusedErrorBorder: outline(AppColors.expense, 2),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.teal,
        selectionHandleColor: AppColors.teal,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: t.ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          height: 1.45,
          color: t.muted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        modalBackgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: t.border,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.snackBar,
        contentTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: t.snackBarText,
          fontSize: 14,
        ),
        actionTextColor: AppColors.teal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.teal,
        linearTrackColor: t.border,
      ),
    );
  }
}

class _Tokens {
  const _Tokens({
    required this.background,
    required this.surface,
    required this.border,
    required this.ink,
    required this.muted,
    required this.indicator,
    required this.segmentedSelected,
    required this.segmentedSelectedText,
    required this.snackBar,
    required this.snackBarText,
  });

  final Color background;
  final Color surface;
  final Color border;
  final Color ink;
  final Color muted;
  final Color indicator;
  final Color segmentedSelected;
  final Color segmentedSelectedText;
  final Color snackBar;
  final Color snackBarText;
}

/// Warna teks/ikon utama yang selalu terbaca, di tema terang maupun gelap.
extension AppColorContext on BuildContext {
  Color get ink => Theme.of(this).colorScheme.onSurface;
  Color get incomeText =>
      Theme.of(this).colorScheme.brightness == Brightness.dark
      ? AppColors.incomeTextOnDark
      : AppColors.incomeTextOnLight;
  Color get expenseText =>
      Theme.of(this).colorScheme.brightness == Brightness.dark
      ? AppColors.expenseTextOnDark
      : AppColors.expenseTextOnLight;
  Color get warningText =>
      Theme.of(this).colorScheme.brightness == Brightness.dark
      ? AppColors.warningTextOnDark
      : AppColors.warningTextOnLight;
  Color get tealText => Theme.of(this).colorScheme.brightness == Brightness.dark
      ? AppColors.tealTextOnDark
      : AppColors.tealTextOnLight;
}

/// Gaya seragam untuk semua kolom isian.
InputDecoration appInput(
  String? label, {
  String? hint,
  String? prefixText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  bool translateLabel = true,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    labelText: label == null
        ? null
        : translateLabel
        ? tr(label)
        : label,
    hintText: hint == null ? null : tr(hint),
    prefixText: prefixText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    filled: true,
    border: border(AppColors.border),
    // Inherit the theme border so dark mode uses the correct contrast.
    focusedBorder: border(AppColors.teal, 2),
    errorBorder: border(AppColors.expense),
    focusedErrorBorder: border(AppColors.expense, 2),
  );
}
