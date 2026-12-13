import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/providers/app_settings.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/services/backup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'backup restores finance and profile but never imports app settings',
    () async {
      final factory = databaseFactoryFfi;
      final root = await factory.getDatabasesPath();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final sourcePath = path.join(root, 'flowly_backup_source_$stamp.db');
      final targetPath = path.join(root, 'flowly_backup_target_$stamp.db');
      final profileDirectory = Directory.systemTemp.createTempSync(
        'flowly_profile_',
      );
      final source = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: sourcePath),
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        source.dispose();
        target.dispose();
        await factory.deleteDatabase(sourcePath);
        await factory.deleteDatabase(targetPath);
        await profileDirectory.delete(recursive: true);
      });
      await source.load();
      final account = source.accounts.first;
      expect(
        await source.saveCategory(
          const Category(
            name: 'Kopi',
            type: TxType.income,
            iconKey: 'coffee',
            colorValue: 0xFF123456,
          ),
        ),
        isNull,
      );
      final category = source.categories.firstWhere(
        (item) => item.name == 'Kopi',
      );
      expect(
        await source.saveGoal(
          const Goal(
            name: 'Liburan',
            targetAmount: 10000,
            iconKey: 'plane',
            colorValue: 0xFF654321,
          ),
        ),
        isNull,
      );
      final ruleDate = DateTime(2099, 1, 1);
      expect(
        await source.saveRecurringRule(
          RecurringRule(
            type: TxType.income,
            amount: 100,
            accountId: account.id!,
            categoryId: category.id,
            frequency: RecurrenceFrequency.monthly,
            startDate: ruleDate,
            nextDate: ruleDate,
            dayOfMonth: 1,
            note: 'Pemasukan berkala',
          ),
        ),
        isNull,
      );
      final rule = source.recurringRules.single;
      expect(
        await source.addTransaction(
          AppTransaction(
            type: TxType.income,
            amount: 100,
            accountId: account.id!,
            categoryId: category.id,
            recurringRuleId: rule.id,
            occurrenceDate: ruleDate,
            date: ruleDate,
            note: 'Pemasukan berkala',
          ),
        ),
        isNull,
      );

      SharedPreferences.setMockInitialValues({
        'theme_mode': 'dark',
        'language_code': 'en',
        'app_lock_enabled': false,
        'secure_screen_enabled': false,
      });
      final sourceSettings = AppSettings(await SharedPreferences.getInstance());
      addTearDown(sourceSettings.dispose);
      expect(await sourceSettings.setProfileName('Aldo'), isTrue);
      expect(await sourceSettings.setProfilePhotoPath('profile.png'), isTrue);
      final photoBytes = <int>[
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
        0,
        0,
        0,
        13,
        73,
        72,
        68,
        82,
      ];
      final backup = BackupService.buildCsv(
        source,
        settings: sourceSettings,
        profilePhotoBytes: photoBytes,
      );
      expect(backup, contains('_profil'));
      expect(backup, isNot(contains('themeMode')));
      expect(backup, isNot(contains('appLockEnabled')));
      expect(backup, isNot(contains('secureScreenEnabled')));

      SharedPreferences.setMockInitialValues({
        'theme_mode': 'light',
        'language_code': 'id',
        'app_lock_enabled': true,
        'secure_screen_enabled': true,
      });
      final targetSettings = AppSettings(await SharedPreferences.getInstance());
      addTearDown(targetSettings.dispose);
      await target.load();
      final result = await BackupService.importCsv(
        target,
        backup,
        settings: targetSettings,
        profileDirectory: profileDirectory,
      );
      expect(result.unresolvedGoalHistory, 0);
      final restoredCategory = target.categories.firstWhere(
        (c) => c.name == 'Kopi',
      );
      expect(restoredCategory.iconKey, 'coffee');
      expect(restoredCategory.colorValue, 0xFF123456);
      expect(target.goals.single.iconKey, 'plane');
      expect(target.goals.single.colorValue, 0xFF654321);
      expect(target.recurringRules, hasLength(1));
      expect(target.transactions, hasLength(1));
      expect(
        target.transactions.single.recurringRuleId,
        target.recurringRules.single.id,
      );
      expect(target.transactions.single.occurrenceDate, ruleDate);
      expect(targetSettings.profileName, 'Aldo');
      expect(
        await File(targetSettings.profilePhotoPath!).readAsBytes(),
        photoBytes,
      );
      expect(targetSettings.themeMode.name, 'light');
      expect(targetSettings.languageCode, 'id');
      expect(targetSettings.appLockEnabled, isTrue);
      expect(targetSettings.secureScreenEnabled, isTrue);

      await BackupService.importCsv(
        target,
        backup,
        settings: targetSettings,
        profileDirectory: profileDirectory,
      );
      expect(target.transactions, hasLength(1));
      expect(target.recurringRules, hasLength(1));
    },
  );
}
