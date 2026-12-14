import '../models/receipt_scan_result.dart';

class ReceiptParserService {
  const ReceiptParserService._();

  static ReceiptScanResult parse(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final upper = text.toUpperCase();
    final risky = RegExp(
      r'\b(ATM|TRANSFER|INVOICE|BELUM DIBAYAR|UNPAID|GAGAL|FAILED|PENDING)\b',
    ).hasMatch(upper);
    return ReceiptScanResult(
      merchant: _merchant(lines),
      date: _date(lines),
      total: _total(lines),
      paymentMethod: RegExp(r'\b(TUNAI|CASH)\b').hasMatch(upper)
          ? 'cash'
          : null,
      needsTypeConfirmation: risky,
    );
  }

  static String? _merchant(List<String> lines) {
    for (final line in lines.take(5)) {
      final value = line.replaceAll(RegExp(r'[^A-Za-z0-9 &.-]'), '').trim();
      if (value.length < 3 || !RegExp(r'[A-Za-z]{3}').hasMatch(value)) continue;
      if (RegExp(
        r'\b(ALAMAT|JL\.?|JALAN|TELP|PHONE|NOTA|STRUK|RECEIPT|TANGGAL|DATE|KASIR|CASHIER)\b',
        caseSensitive: false,
      ).hasMatch(value)) {
        continue;
      }
      if (RegExp(r'\d{2}[/.-]\d{2}[/.-]\d{2,4}').hasMatch(value)) continue;
      return value;
    }
    return null;
  }

  static DateTime? _date(List<String> lines) {
    final local = RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b');
    final iso = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
    for (final line in lines) {
      final isoMatch = iso.firstMatch(line);
      if (isoMatch != null) {
        final result = _validDate(
          int.parse(isoMatch[1]!),
          int.parse(isoMatch[2]!),
          int.parse(isoMatch[3]!),
        );
        if (result != null) return result;
      }
      final match = local.firstMatch(line);
      if (match != null) {
        var year = int.parse(match[3]!);
        if (year < 100) year += 2000;
        final result = _validDate(
          year,
          int.parse(match[2]!),
          int.parse(match[1]!),
        );
        if (result != null) return result;
      }
    }
    return null;
  }

  static DateTime? _validDate(int year, int month, int day) {
    if (year < 2000 || year > 2100) return null;
    final value = DateTime(year, month, day);
    return value.year == year && value.month == month && value.day == day
        ? value
        : null;
  }

  static int? _total(List<String> lines) {
    final candidates = <(int, int)>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].toUpperCase();
      if (RegExp(
            r'\b(SUB\s*TOTAL|DISKON|DISCOUNT|PAJAK|TAX|ITEM|KEMBALI|CHANGE|TUNAI|CASH|BAYAR DENGAN)\b',
          ).hasMatch(line) &&
          !RegExp(r'\b(GRAND TOTAL|TOTAL BAYAR|TOTAL PEMBAYARAN|AMOUNT PAID)\b')
              .hasMatch(line)) {
        continue;
      }
      var priority = 0;
      if (RegExp(r'\b(GRAND TOTAL|TOTAL BAYAR|TOTAL PEMBAYARAN)\b')
          .hasMatch(line)) {
        priority = 3;
      } else if (RegExp(r'\b(AMOUNT PAID|TOTAL)\b').hasMatch(line)) {
        priority = 2;
      } else if (RegExp(r'\bJUMLAH\b').hasMatch(line)) {
        priority = 1;
      }
      if (priority == 0) continue;
      final amount =
          _lastAmount(line) ??
          (i + 1 < lines.length ? _standaloneAmount(lines[i + 1]) : null);
      if (amount != null && amount > 0) candidates.add((priority, amount));
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.$1.compareTo(a.$1));
    final top = candidates
        .where((candidate) => candidate.$1 == candidates.first.$1)
        .map((candidate) => candidate.$2)
        .toSet();
    return top.length == 1 ? top.single : null;
  }

  static int? _standaloneAmount(String line) {
    final value = line.trim().toUpperCase();
    if (!RegExp(r'^(?:RP\s*)?\d[\d.,]*$').hasMatch(value)) return null;
    return normalizeRupiah(value);
  }

  static int? _lastAmount(String line) {
    final numbers = RegExp(r'(?<![A-Z0-9])(?:RP\s*)?\d[\d.,]*(?![A-Z0-9])')
        .allMatches(line.toUpperCase())
        .toList();
    if (numbers.isEmpty) return null;
    return normalizeRupiah(numbers.last.group(0)!);
  }

  static int? normalizeRupiah(String source) {
    var value = source
        .toUpperCase()
        .replaceAll('RP', '')
        .replaceAll(' ', '')
        .trim();
    if (!RegExp(r'^\d[\d.,]*$').hasMatch(value)) return null;
    final lastDot = value.lastIndexOf('.');
    final lastComma = value.lastIndexOf(',');
    final lastSeparator = lastDot > lastComma ? lastDot : lastComma;
    if (lastSeparator >= 0 && value.length - lastSeparator - 1 == 2) {
      value = value.substring(0, lastSeparator);
    }
    final digits = value.replaceAll(RegExp(r'[.,]'), '');
    return int.tryParse(digits);
  }
}
