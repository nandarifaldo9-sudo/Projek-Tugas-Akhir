import 'package:flutter_test/flutter_test.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/services/category_matcher_service.dart';
import 'package:projek_tugas_akhir/services/receipt_parser_service.dart';

void main() {
  test('grand total wins over cash, subtotal, and change', () {
    const receipt = '''CAFE FLOWLY
14/12/2026 19:30
SUBTOTAL 100.000
PAJAK 10.000
GRAND TOTAL 110.000
CASH 150.000
KEMBALI 40.000''';
    final result = ReceiptParserService.parse(receipt);
    expect(result.merchant, 'CAFE FLOWLY');
    expect(result.date, DateTime(2026, 12, 14));
    expect(result.total, 110000);
    expect(result.paymentMethod, 'cash');
    expect(result.needsTypeConfirmation, isFalse);
  });

  test('formats Indonesian and international Rupiah amounts', () {
    expect(ReceiptParserService.normalizeRupiah('Rp45.000'), 45000);
    expect(ReceiptParserService.normalizeRupiah('45.000,00'), 45000);
    expect(ReceiptParserService.normalizeRupiah('45,000.00'), 45000);
    expect(ReceiptParserService.normalizeRupiah('45000'), 45000);
  });

  test('a blank total does not borrow the following cash amount', () {
    final result = ReceiptParserService.parse('TOKO\nTOTAL\nTUNAI 50.000');
    expect(result.total, isNull);
    final amountBelow = ReceiptParserService.parse('TOKO\nTOTAL\n45.000');
    expect(amountBelow.total, 45000);
  });

  test('ambiguous totals are left blank for manual correction', () {
    final result = ReceiptParserService.parse(
      'TOKO X\\nTOTAL 10.000\\nTOTAL 12.000',
    );
    expect(result.total, isNull);
  });

  test('transfer and failed payment require explicit expense confirmation', () {
    final result = ReceiptParserService.parse(
      'BUKTI TRANSFER\\n14-12-2026\\nTOTAL BAYAR 50.000\\nGAGAL',
    );
    expect(result.needsTypeConfirmation, isTrue);
  });

  test('category suggestion uses an existing expense category only', () {
    const categories = [
      Category(id: 1, name: 'Makanan', type: TxType.expense),
      Category(id: 2, name: 'Belanja kebutuhan', type: TxType.expense),
      Category(id: 3, name: 'Belanja', type: TxType.income),
    ];
    expect(CategoryMatcherService.suggest('INDOMARET', categories), 2);
    expect(CategoryMatcherService.suggest('CAFE FLOWLY', categories), 1);
    expect(CategoryMatcherService.suggest('UNKNOWN', categories), isNull);
  });
}
