import 'package:intl/intl.dart';

String _locale() => Intl.defaultLocale == 'en_US' ? 'en_US' : 'id_ID';

String formatNominal(int value) {
  final digits = value.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return value < 0 ? '-$grouped' : grouped;
}

String formatNominalInput(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  return digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
}

int? tryParseNominal(String? value) {
  if (value == null) return null;
  return int.tryParse(value.replaceAll('.', ''));
}

int parseNominal(String value) {
  final amount = tryParseNominal(value);
  if (amount == null) throw FormatException('Nominal tidak valid', value);
  return amount;
}

String rupiah(int value) => value < 0
    ? '-Rp ${formatNominal(value.abs())}'
    : 'Rp ${formatNominal(value)}';

String tanggal(DateTime date) =>
    DateFormat('d MMM yyyy', _locale()).format(date);

String tanggalLengkap(DateTime date) =>
    DateFormat('EEEE, d MMMM yyyy', _locale()).format(date);

String bulanTahun(DateTime date) =>
    DateFormat('MMMM yyyy', _locale()).format(date);

String bulanSingkat(DateTime date) => DateFormat('MMM', _locale()).format(date);
