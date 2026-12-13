import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/services/export_service.dart';

void main() {
  test(
    'Excel contains typed transactions, goal summary and goal movements',
    () {
      final provider = _ExportFinanceProvider(
        testTransactions: [
          AppTransaction(
            id: 1,
            type: TxType.transfer,
            amount: 500,
            accountId: 1,
            toAccountId: 2,
            categoryId: null,
            date: DateTime(2025, 3, 11),
            note: 'Pindah uang',
          ),
        ],
        testGoals: [const Goal(id: 7, name: 'Target', targetAmount: 1000)],
        testWithdrawals: [
          GoalWithdrawal(
            goalId: 7,
            accountId: 2,
            amount: 300,
            date: DateTime(2025, 3, 10),
            note: 'Tarik untuk kebutuhan',
          ),
        ],
      );
      addTearDown(provider.dispose);

      final bytes = ExportService.buildHistoryWorkbook(provider);
      expect(bytes.take(2), [0x50, 0x4b]); // ZIP container of a real XLSX.
      final excel = Excel.decodeBytes(bytes);
      expect(
        excel.sheets.keys,
        containsAll(['Transaksi', 'Target', 'Riwayat Target']),
      );
      expect(excel['Transaksi'].rows[1][1]?.value, TextCellValue('Transfer'));
      expect(excel['Transaksi'].rows[1][4]?.value, TextCellValue('Tunai'));
      expect(excel['Transaksi'].rows[1][5]?.value, IntCellValue(500));
      expect(excel['Target'].rows[1][2]?.value, IntCellValue(400));
      expect(
        excel['Riwayat Target'].rows[1][1]?.value,
        TextCellValue('Penarikan'),
      );
      expect(excel['Riwayat Target'].rows[1][4]?.value, IntCellValue(300));
    },
  );

  test('Excel keeps formula-like notes as literal text', () {
    final provider = _ExportFinanceProvider(
      testTransactions: [
        AppTransaction(
          type: TxType.expense,
          amount: 100,
          accountId: 1,
          categoryId: 1,
          date: DateTime(2025, 3, 10),
          note: '=1+1',
        ),
      ],
    );
    addTearDown(provider.dispose);

    final excel = Excel.decodeBytes(
      ExportService.buildHistoryWorkbook(provider),
    );
    final note = excel['Transaksi'].rows[1][6]?.value;
    expect(note, isA<TextCellValue>());
    expect(note, TextCellValue('=1+1'));
    expect(note, isNot(isA<FormulaCellValue>()));
  });
}

class _ExportFinanceProvider extends FinanceProvider {
  _ExportFinanceProvider({
    required this.testTransactions,
    this.testGoals = const [],
    this.testWithdrawals = const [],
  });

  final List<AppTransaction> testTransactions;
  final List<Goal> testGoals;
  final List<GoalWithdrawal> testWithdrawals;

  @override
  List<AppTransaction> get transactions => testTransactions;
  @override
  List<Goal> get goals => testGoals;
  @override
  List<GoalDeposit> get deposits => const [];
  @override
  List<GoalWithdrawal> get withdrawals => testWithdrawals;
  @override
  int savedFor(int goalId, {DateTime? asOf, int? excludingDepositId}) => 400;
  @override
  String categoryName(int? id) => 'Makanan';
  @override
  String accountName(int? id) => id == 1 ? 'Bank' : 'Tunai';
  @override
  String goalName(int? id) => 'Target';
}
