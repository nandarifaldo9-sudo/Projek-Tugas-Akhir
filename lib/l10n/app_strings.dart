import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

final ValueNotifier<int> translationRevision = ValueNotifier(0);

void notifyTranslationChanged() {
  translationRevision.value++;
}

/// Terjemahan Indonesia → Inggris tanpa kode generator.
///
/// Teks sumber di seluruh aplikasi tetap berbahasa Indonesia. Saat bahasa
/// Inggris aktif ([Intl.defaultLocale] == 'en_US'), [tr] mencari terjemahan
/// persis di [_en], lalu di aturan pola [_rules] untuk teks dinamis. Nilai
/// yang disisipkan ke teks tersebut dipertahankan apa adanya.
///
/// Cara menambah terjemahan: tambahkan satu baris `'teks Indonesia': 'English'`
/// pada [_en]. Untuk teks dinamis (mengandung `$variabel`), tambahkan aturan
/// baru pada [_rules].
bool get isEnglish => Intl.defaultLocale == 'en_US';

String tr(String id) {
  if (id.isEmpty || !isEnglish) return id;
  return _translate(id);
}

/// Label navigasi bawah. Beberapa terjemahan dipersingkat agar muat satu
/// baris (mis. "Transactions" terpotong di layar sempit).
String trNav(String id) {
  if (!isEnglish) return id;
  return _enNav[id] ?? tr(id);
}

const Map<String, String> _enNav = {'Transaksi': 'Activity'};

String _translate(String id) {
  final exact = _en[id];
  if (exact != null) return exact;
  for (final rule in _rules) {
    final match = rule.pattern.firstMatch(id);
    if (match != null) return rule.build(match);
  }
  // Teks beberapa baris / paragraf: terjemahkan per bagian.
  if (id.contains('\n\n')) {
    return id.split('\n\n').map(_translate).join('\n\n');
  }
  if (id.contains('\n')) {
    return id.split('\n').map(_translate).join('\n');
  }
  return id;
}

String _plural(String count, String one, String many) =>
    int.tryParse(count) == 1 ? '$count $one' : '$count $many';

class _Rule {
  const _Rule(this.pattern, this.build);

  final RegExp pattern;
  final String Function(Match m) build;
}

const _rp = r'(?:[-−])?Rp.+?';

final List<_Rule> _rules = [
  _Rule(
    RegExp(r'^Akun "(.+)" akan dihapus\.$'),
    (m) => 'Account "${m[1]}" will be deleted.',
  ),
  _Rule(
    RegExp(r'^Kategori "(.+)" akan dihapus\.$'),
    (m) => 'Category "${m[1]}" will be deleted.',
  ),
  _Rule(
    RegExp(r'^Anggaran kategori (.+) akan dihapus\.$'),
    (m) => 'The budget for category ${m[1]} will be deleted.',
  ),
  _Rule(
    RegExp(
      r'^Target "(.+)" dan seluruh riwayat setorannya akan dihapus\. '
      r'Saldo akun akan dipulihkan\.$',
    ),
    (m) =>
        'Goal "${m[1]}" and its deposit history will be deleted. '
        'Account balances will be restored.',
  ),
  _Rule(
    RegExp(r'^Setoran senilai (.+) akan dihapus dan saldo akun dipulihkan\.$'),
    (m) =>
        'The ${m[1]} deposit will be deleted and the account balance restored.',
  ),
  _Rule(
    RegExp(r'^Perlu menabung sekitar (.+) per bulan hingga (.+)\.$'),
    (m) => 'You need to save about ${m[1]} per month until ${m[2]}.',
  ),
  _Rule(
    RegExp(r'^Saldo target tersedia (.+)$'),
    (m) => 'Goal balance available: ${m[1]}',
  ),
  _Rule(
    RegExp(
      r'^Transfer (.+) akan membuat saldo (.+) menjadi negatif\. '
      r'Tetap lanjutkan\?$',
    ),
    (m) =>
        'Transferring ${m[1]} will make the balance of ${m[2]} negative. '
        'Continue anyway?',
  ),
  _Rule(
    RegExp(
      r'^Pengeluaran (.+) akan membuat saldo (.+) menjadi negatif\. '
      r'Tetap lanjutkan\?$',
    ),
    (m) =>
        'Spending ${m[1]} will make the balance of ${m[2]} negative. '
        'Continue anyway?',
  ),
  _Rule(
    RegExp(r'^Setoran ini akan membuat saldo (.+) menjadi negatif\.$'),
    (m) => 'This deposit will make the balance of ${m[1]} negative.',
  ),
  _Rule(
    RegExp(r'^Setoran ini akan melebihi sisa target sebesar (.+)$'),
    (m) => 'This deposit will exceed the remaining goal amount by ${m[1]}',
  ),
  _Rule(RegExp(r'^Setor ke (.+)$'), (m) => 'Deposit to ${m[1]}'),
  _Rule(RegExp('^Saldo ($_rp)\$'), (m) => 'Balance ${m[1]}'),
  _Rule(RegExp('^Melebihi ($_rp)\$'), (m) => 'Over by ${m[1]}'),
  _Rule(RegExp('^Sisa ($_rp)\$'), (m) => '${m[1]} left'),
  _Rule(
    RegExp('^Pengeluaran bulan ini ($_rp)\$'),
    (m) => 'Spent this month ${m[1]}',
  ),
  _Rule(RegExp('^dari ($_rp)\$'), (m) => 'of ${m[1]}'),
  _Rule(RegExp('^($_rp) dari ($_rp)\$'), (m) => '${m[1]} of ${m[2]}'),
  _Rule(RegExp(r'^Target (\d.+)$'), (m) => 'Target date ${m[1]}'),
  _Rule(
    RegExp(r'^(\d+) transaksi · Data di perangkat$'),
    (m) =>
        '${_plural(m[1]!, 'transaction', 'transactions')} · Data on this device',
  ),
  _Rule(RegExp(r'^(\d+) akun$'), (m) => _plural(m[1]!, 'account', 'accounts')),
  _Rule(
    RegExp(r'^(\d+) kategori$'),
    (m) => _plural(m[1]!, 'category', 'categories'),
  ),
  _Rule(
    RegExp(r'^Gagal mengekspor: (.+)$'),
    (m) => 'Failed to export: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Gagal membuat backup: (.+)$'),
    (m) => 'Failed to create the backup: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Kamera gagal dibuka: (.+)$'),
    (m) => 'Failed to open camera: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Gagal mengambil foto: (.+)$'),
    (m) => 'Failed to take photo: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Gagal memproses foto: (.+)$'),
    (m) => 'Failed to process photo: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Gagal mengimpor CSV: (.+)$'),
    (m) => 'Failed to import CSV: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Gagal mengubah layar aman: (.+)$'),
    (m) => 'Failed to change the secure screen: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Autentikasi gagal: (.+)$'),
    (m) => 'Authentication failed: ${m[1]}',
  ),
  _Rule(
    RegExp(r'^Format CSV tidak valid: (.+)$'),
    (m) => 'Invalid CSV format: ${m[1]}',
  ),
  _Rule(
    RegExp(
      r'^Impor selesai: (\d+) ditambahkan, (\d+) dilewati\.'
      r'(?:\n(\d+) riwayat target dilewati karena backup lama tidak '
      r'menyimpan identitas target\.)?$',
    ),
    (m) {
      final summary = 'Import complete: ${m[1]} added, ${m[2]} skipped.';
      if (m[3] == null) return summary;
      final warning = _plural(
        m[3]!,
        'legacy goal-history row was skipped because the backup does not '
            'identify its goal.',
        'legacy goal-history rows were skipped because the backup does not '
            'identify their goals.',
      );
      return '$summary\n$warning';
    },
  ),
  _Rule(RegExp(r'^(.+) · Mingguan$'), (m) => '${m[1]} · Weekly'),
  _Rule(RegExp(r'^(.+) · Harian$'), (m) => '${m[1]} · Daily'),
  _Rule(RegExp(r'^(.+) · Bulanan$'), (m) => '${m[1]} · Monthly'),
  _Rule(RegExp(r'^Berikutnya (.+?) · (.+)$'), (m) => 'Next ${m[1]} · ${m[2]}'),
  _Rule(
    RegExp(r'^(.+) · (Masuk|Keluar)$'),
    (m) => '${m[1]} · ${m[2] == 'Masuk' ? 'Income' : 'Expense'}',
  ),
  _Rule(
    RegExp(r'^Backup: (\d+) hari lalu$'),
    (m) => 'Backup: ${m[1]} days ago',
  ),
  _Rule(RegExp(r'^(\d+) dtk$'), (m) => '${m[1]} sec'),
  _Rule(RegExp(r'^(\d+) mnt$'), (m) => '${m[1]} min'),
  _Rule(
    RegExp(r'^Pengeluaran mencapai (\d+)% anggaran: (.+)$'),
    (m) =>
        'Spending reached ${m[1]}% of the budget: '
        '${m[2]}',
  ),
  _Rule(
    RegExp(
      r'^Peringatan muncul sekali per kategori tiap bulan saat '
      r'pengeluaran mencapai (\d+)% anggaran\.$',
    ),
    (m) =>
        'A warning appears once per category each month when spending '
        'reaches ${m[1]}% of the budget.',
  ),
  _Rule(
    RegExp(r'^Minimal harus ada satu kategori (pemasukan|pengeluaran)\.$'),
    (m) =>
        'There must be at least one '
        '${m[1] == 'pemasukan' ? 'income' : 'expense'} category.',
  ),
  _Rule(RegExp(r'^Batang tertinggi: (.+)$'), (m) => 'Tallest bar: ${m[1]}'),
  // Aturan umum (harus paling akhir): "Nama  Rp 1.000", "A → B", "A · B".
  _Rule(RegExp(r'^(.+?)  ((?:[-−])?Rp.+)$'), (m) => '${m[1]}  ${m[2]}'),
  _Rule(RegExp(r'^(.+) → (.+)$'), (m) => '${m[1]} → ${m[2]}'),
  _Rule(RegExp(r'^(.+?) · (.+)$'), (m) => '${m[1]} · ${m[2]}'),
];

const Map<String, String> _en = {
  'Scan struk': 'Scan receipt',
  'Pindai struk': 'Scan a receipt',
  'Foto atau pilih gambar untuk mengisi transaksi.':
      'Take or choose a photo to fill in a transaction.',
  'Pilih sumber gambar': 'Choose image source',
  'Pindai ulang': 'Scan again',
  'Foto struk baru': 'Take a new receipt photo',
  'Foto tersimpan': 'Saved photo',
  'Beberapa data tidak terbaca. Lengkapi di formulir.':
      'Some details could not be read. Complete them in the form.',
  'Pindai struk dengan kamera atau pilih gambar dari galeri.':
      'Scan a receipt with the camera or choose an image from the gallery.',
  'Ambil foto struk': 'Take receipt photo',
  'Membaca struk...': 'Reading receipt...',
  'Gagal membaca struk. Coba gambar yang lebih jelas.':
      'Could not read the receipt. Try a clearer image.',
  'Hasil pemindaian': 'Scan result',
  'Toko': 'Merchant',
  'Pembayaran': 'Payment',
  'Periksa hasil scan sebelum menyimpan transaksi.':
      'Check the scan result before saving the transaction.',
  'Dokumen ini mungkin bukan struk pengeluaran. Pastikan status pembayarannya.':
      'This may not be an expense receipt. Check the payment status.',
  'Teks terbaca': 'Recognized text',
  'Input manual': 'Enter manually',
  'Gunakan hasil': 'Use result',
  'Gunakan sebagai pengeluaran': 'Use as expense',
  'Tanggal struk tidak terbaca. Periksa tanggal, nominal, kategori, dan akun.': 'Receipt date was not recognized. Check the date, amount, category, and account.',
  'Periksa nominal, tanggal, kategori, dan akun sebelum menyimpan.':
      'Check the amount, date, category, and account before saving.',
  'Pratinjau foto': 'Photo preview',
  'Gunakan sebagai foto profil?': 'Use as your profile photo?',
  'Foto hanya disimpan di perangkat ini.': 'Your photo stays on this device.',
  'Gunakan foto': 'Use photo',
  'Profil personal': 'Personal profile',
  'Nama dan foto untuk profilmu': 'Your profile name and photo',
  // ── Umum
  'Batal': 'Cancel',
  'Hapus': 'Delete',
  'Simpan': 'Save',
  'Menyimpan...': 'Saving...',
  'Tutup': 'Close',
  'Terapkan': 'Apply',
  'Lanjut': 'Next',
  'Lewati': 'Skip',
  'Lanjutkan': 'Continue',
  'Tetap lanjutkan?': 'Continue anyway?',
  'Tetap simpan': 'Save anyway',
  'Tetap setor': 'Deposit anyway',
  'Pilih file': 'Choose file',
  'Tanggal': 'Date',
  'Nominal': 'Amount',
  'Akun': 'Account',
  'Kategori': 'Category',
  'Pilih akun': 'Choose an account',
  'Pilih kategori': 'Choose a category',
  'Catatan (opsional)': 'Note (optional)',
  'Masuk': 'Income',
  'Keluar': 'Expense',
  'Pemasukan': 'Income',
  'Pengeluaran': 'Expenses',
  'Transfer': 'Transfer',
  'Semua': 'All',
  'Data': 'Data',
  'Mingguan': 'Weekly',
  'Harian': 'Daily',
  'Bulanan': 'Monthly',
  'URUNGKAN': 'UNDO',
  'Perubahan berhasil dipulihkan.': 'The change was restored.',
  'Nominal harus lebih dari 0': 'Amount must be greater than 0',
  'Nominal maksimal 12 digit': 'Amount can contain at most 12 digits',
  'Gagal memeriksa peringatan anggaran.': 'Failed to check budget alerts.',
  'Gagal menambahkan data contoh.': 'Failed to add sample data.',

  // ── Navigasi & sapaan
  'Beranda': 'Home',
  'Transaksi': 'Transactions',
  'Akun dan kategori': 'Account and category',
  'Tanggal dan catatan': 'Date and note',
  'Ikon dan warna': 'Icon and color',
  'Jadwal': 'Schedule',
  'Laporan': 'Reports',
  'Target': 'Goals',
  'Profil': 'Profile',
  'Pilih dari galeri': 'Choose from gallery',
  'Ketuk untuk mengubah profil': 'Tap to edit your profile',
  'Ambil foto': 'Take a photo',
  'Nyalakan senter': 'Turn on flashlight',
  'Matikan senter': 'Turn off flashlight',
  'Senter hanya tersedia di kamera belakang':
      'Flashlight is only available on the rear camera',
  'Senter tidak tersedia di perangkat ini.':
      'Flashlight is unavailable on this device.',
  'Hapus foto': 'Remove photo',
  'Ubah nama': 'Edit name',
  'Nama': 'Name',
  'Nama (opsional)': 'Name (optional)',
  'Tambah transaksi': 'Add transaction',
  'Hapus pencarian': 'Clear search',
  'Tampilkan semua transaksi': 'Show all transactions',
  'Selamat pagi': 'Good morning',
  'Selamat siang': 'Good afternoon',
  'Selamat sore': 'Good evening',
  'Selamat malam': 'Good night',

  // ── Beranda
  'Gagal memuat data': 'Failed to load data',
  'Ringkasan keuangan': 'Financial summary',
  'Masuk bulan ini': 'Income this month',
  'Keluar bulan ini': 'Expenses this month',
  'Transaksi terbaru': 'Recent transactions',
  'Lihat semua': 'See all',
  'Belum ada transaksi': 'No transactions yet',
  'Tekan + untuk mencatat transaksi pertama.':
      'Tap + to record your first transaction.',
  'Tekan + untuk mencatat transaksi.': 'Tap + to record a transaction.',
  'Total saldo': 'Total balance',
  'Tampilkan saldo': 'Show balance',
  'Sembunyikan saldo': 'Hide balance',
  'Akses cepat': 'Quick actions',
  'Status anggaran bulan ini': 'Monthly budget status',
  'Target aktif': 'Active goal',
  'Berulang': 'Recurring',
  'Lihat': 'See',
  'Pilih warna': 'Choose color',

  // ── Pengantar
  'Kelola uang dengan tenang': 'Manage your money calmly',
  'Catat uang masuk, keluar, dan transfer.':
      'Track income, expenses, and transfers.',
  'Tetapkan anggaran': 'Set budgets',
  'Pantau pengeluaran dan sisa anggaran.':
      'Track spending and your remaining budget.',
  'Data tetap milikmu': 'Your data stays yours',
  'Data tersimpan di perangkat. Cadangkan secara berkala.':
      'Your data stays on this device. Back it up regularly.',
  'Mulai menggunakan Flowly': 'Start using Flowly',

  // ── Kunci aplikasi
  'Verifikasi untuk membuka Flowly': 'Verify to open Flowly',
  'Verifikasi untuk mengaktifkan kunci Flowly':
      'Verify to enable the Flowly lock',
  'Selamat datang kembali': 'Welcome back',
  'Verifikasi untuk melanjutkan.': 'Verify to continue.',
  'Menunggu verifikasi...': 'Waiting for verification...',
  'Buka Flowly': 'Open Flowly',
  'Matikan kunci aplikasi': 'Turn off app lock',
  'Pengaturan kunci gagal disimpan.': 'Failed to save the lock setting.',
  'Atur PIN, pola, atau sandi layar di pengaturan perangkat, lalu coba lagi.': 'Set up a PIN, pattern, or password in your device settings, then try again.',
  'Verifikasi dibatalkan. Coba lagi untuk membuka Flowly.':
      'Verification cancelled. Try again to open Flowly.',

  // ── Transaksi
  'Ubah Transaksi': 'Edit Transaction',
  'Tambah Transaksi': 'Add Transaction',
  'Akun asal': 'From account',
  'Akun tujuan': 'To account',
  'Pilih akun tujuan': 'Choose a destination account',
  'Akun tujuan harus berbeda': 'Destination must be different',
  'Saldo akun tidak cukup': 'Insufficient account balance',
  'Transaksi dihapus.': 'Transaction deleted.',
  'Hapus transaksi?': 'Delete transaction?',
  'Saldo akan dihitung ulang setelah transaksi ini dihapus.':
      'Balances will be recalculated after this transaction is deleted.',
  'Filter transaksi': 'Filter transactions',
  'Cari transaksi': 'Search transactions',
  'Bulan ini': 'This month',
  'Pilih rentang': 'Choose range',
  'Semua tanggal': 'All dates',
  'Hapus rentang tanggal': 'Clear date range',
  'Semua akun': 'All accounts',
  'Semua kategori': 'All categories',
  'Hapus filter': 'Clear filters',
  'Tidak ada yang cocok': 'No matches',
  'Coba ubah kata kunci atau filter.': 'Try changing the keywords or filters.',

  // ── Akun
  'Kelola Akun': 'Manage Accounts',
  'Tambah akun': 'Add account',
  'Ubah akun': 'Edit account',
  'Hapus akun?': 'Delete account?',
  'Akun dihapus.': 'Account deleted.',
  'Nama akun': 'Account name',
  'Contoh: E-wallet': 'Example: E-wallet',
  'Nama akun wajib diisi': 'Account name is required',
  'Saldo awal (opsional)': 'Starting balance (optional)',
  'Saldo dihitung otomatis dari transaksi dan dana target.':
      'Balance is calculated from transactions and goal funds.',

  // ── Kategori
  'Kelola Kategori': 'Manage Categories',
  'Tambah kategori': 'Add category',
  'Ubah kategori': 'Edit category',
  'Hapus kategori?': 'Delete category?',
  'Kategori dihapus.': 'Category deleted.',
  'Nama kategori': 'Category name',
  'Nama kategori wajib diisi': 'Category name is required',
  'Ikon': 'Icon',
  'Warna': 'Color',

  // ── Anggaran
  'Anggaran': 'Budgets',
  'Anggaran bulanan': 'Monthly budgets',
  'Atur anggaran': 'Set budget',
  'Ubah anggaran': 'Edit budget',
  'Hapus anggaran': 'Delete budget',
  'Hapus anggaran?': 'Delete budget?',
  'Belum diatur': 'Not set',
  'Anggaran habis': 'Budget used up',
  'Hampir habis': 'Almost used up',

  // ── Target
  'Target baru': 'New goal',
  'Target Baru': 'New Goal',
  'Ubah Target': 'Edit Goal',
  'Detail Target': 'Goal Details',
  'Belum ada target': 'No goals yet',
  'Buat target, lalu catat setoranmu.':
      'Create a goal, then record your deposits.',
  'Belum ada setoran. Tambahkan setoran lewat tombol di atas.':
      'No deposits yet. Add one using the button above.',
  'Nama target': 'Goal name',
  'Contoh: Laptop baru': 'Example: New laptop',
  'Nama target wajib diisi': 'Goal name is required',
  'Nominal target': 'Goal amount',
  'Tanggal target (opsional)': 'Target date (optional)',
  'Hapus tanggal': 'Clear date',
  'Tanpa batas waktu': 'No deadline',
  'Ubah target': 'Edit goal',
  'Hapus target': 'Delete goal',
  'Hapus target?': 'Delete goal?',
  'Target dan histori setorannya dihapus.':
      'Goal and its deposit history deleted.',
  'Target tercapai': 'Goal reached',
  'Total tabungan target': 'Total saved toward goals',
  'Tambah setoran': 'Add deposit',
  'Tarik dana': 'Withdraw funds',
  'Riwayat Setoran': 'Deposit History',
  'Riwayat Penarikan': 'Withdrawal History',
  'Belum ada penarikan.': 'No withdrawals yet.',
  'Hapus setoran?': 'Delete deposit?',
  'Setoran dihapus.': 'Deposit deleted.',
  'Batalkan penarikan?': 'Cancel withdrawal?',
  'Batalkan penarikan': 'Cancel withdrawal',
  'Penarikan ini dihapus dan saldo target dipulihkan.':
      'This withdrawal will be deleted and the goal balance restored.',
  'Penarikan dibatalkan.': 'Withdrawal cancelled.',
  'Periksa setoran': 'Review deposit',
  'Ubah setoran': 'Edit deposit',
  'Nominal setoran': 'Deposit amount',
  'Diambil dari akun': 'Taken from account',
  'Simpan setoran': 'Save deposit',
  'Simpan perubahan': 'Save changes',
  'Tarik dana target': 'Withdraw goal funds',
  'Ubah penarikan': 'Edit withdrawal',
  'Nominal penarikan': 'Withdrawal amount',
  'Masukkan kembali ke akun': 'Return to account',
  'Pilih akun penerima': 'Choose receiving account',
  'Simpan penarikan': 'Save withdrawal',

  // ── Transaksi berulang
  'Transaksi berulang': 'Recurring transactions',
  'Jadwalkan transaksi otomatis': 'Schedule automatic transactions',
  'Tambah jadwal': 'Add schedule',
  'Ubah jadwal': 'Edit schedule',
  'Jadwal baru': 'New schedule',
  'Hapus jadwal': 'Delete schedule',
  'Hapus jadwal berulang?': 'Delete recurring schedule?',
  'Transaksi yang sudah dibuat tetap tersimpan.':
      'Transactions already created are kept.',
  'Jadwal diproses saat aplikasi dibuka setelah jatuh tempo.':
      'Schedules run when you open the app after they are due.',
  'Mulai berikutnya': 'Next occurrence',
  'Simpan jadwal': 'Save schedule',

  // ── Laporan
  'Bulan sebelumnya': 'Previous month',
  'Bulan berikutnya': 'Next month',
  'Pengeluaran per kategori': 'Spending by category',
  'Pemasukan per kategori': 'Income by category',
  'Belum ada pemasukan di bulan ini.': 'No income this month.',
  'Arus kas bersih': 'Net cash flow',
  'Saving rate': 'Savings rate',
  'Hari ini': 'Today',
  'Kemarin': 'Yesterday',
  'Net': 'Net',
  'Belum ada pengeluaran di bulan ini.': 'No expenses this month yet.',
  'Tren 6 bulan': '6-month trend',
  'Tren pemasukan dan pengeluaran enam bulan':
      'Income and expense trend over six months',
  'masuk': 'income',
  'keluar': 'expense',
  'Total': 'Total',

  // ── Profil
  'Kelola': 'Manage',
  'Aplikasi': 'App',
  'Cadangkan data keuangan untuk dipulihkan':
      'Back up financial data for recovery',
  'Gabungkan data dari berkas backup': 'Merge data from a backup file',
  'Kelola akun': 'Manage accounts',
  'Kelola kategori': 'Manage categories',
  'Anggaran kategori': 'Category budgets',
  'Batas pengeluaran per kategori': 'Spending limit per category',
  'Pengaturan': 'Settings',
  'Tampilan, privasi, anggaran & data': 'Appearance, privacy, budgets & data',
  'Backup data (CSV)': 'Back up data (CSV)',
  'Cadangkan atau pulihkan data': 'Back up or restore your data',
  'Buat backup CSV': 'Create CSV backup',
  'Impor backup': 'Import backup',
  'Impor backup?': 'Import backup?',
  'Data keuangan digabung. Profil dan tampilan dipulihkan; keamanan tetap mengikuti HP ini.': 'Financial data is merged. Profile and appearance are restored; security stays on this phone.',
  'Ekspor riwayat Excel': 'Export Excel history',
  'Transaksi dan target dalam Excel': 'Transactions and goals in Excel',
  'Belum ada data untuk diekspor.': 'There is no data to export yet.',
  'Tentang Flowly': 'About Flowly',
  'Keluar dari aplikasi': 'Log out',
  'Keluar dari Flowly?': 'Log out of Flowly?',
  'Kunci Flowly sekarang': 'Lock Flowly now',
  'Aplikasi akan terkunci. Data tetap tersimpan di perangkat.':
      'The app will lock. Your data stays on this device.',
  'Gagal mengunci aplikasi. Coba lagi.': 'Could not lock the app. Try again.',
  'Gagal membuka sesi. Coba lagi.': 'Could not unlock the session. Try again.',
  'Sesuaikan foto': 'Adjust photo',
  'Coba lagi': 'Try again',
  'Ganti kamera': 'Switch camera',
  'Izin kamera ditolak.': 'Camera permission was denied.',
  'Aktifkan izin kamera di pengaturan perangkat.':
      'Enable camera permission in device settings.',
  'Kamera tidak ditemukan.': 'No camera was found.',
  'Flowly mencatat transaksi, anggaran, dan target tabungan. Data tersimpan di perangkat dan bisa dicadangkan sebagai CSV.': 'Flowly tracks transactions, budgets, and savings goals. Data stays on your device and can be backed up as CSV.',
  'Pencatat keuangan offline. Data tersimpan di perangkat.':
      'Offline finance tracker. Data is stored on your device.',
  'Format CSV Flowly tidak dikenali.': 'Unrecognized Flowly CSV format.',

  // ── Pengaturan
  'Pengaturan aplikasi': 'App settings',
  'Atur tampilan, privasi, dan data.': 'Manage appearance, privacy, and data.',
  'Tampilan': 'Appearance',
  'Terang': 'Light',
  'Gelap': 'Dark',
  'Sistem': 'System',
  'Bahasa': 'Language',
  'Sembunyikan saldo beranda': 'Hide the Home balance',
  'Privasi': 'Privacy',
  'Kunci aplikasi': 'App lock',
  'Kunci otomatis': 'Auto lock',
  'Saat kembali ke aplikasi': 'When returning to the app',
  'Biometrik atau kunci layar': 'Biometrics or screen lock',
  'Waktu kunci otomatis': 'Auto-lock time',
  'Layar aman': 'Secure screen',
  'Blokir screenshot': 'Block screenshots',
  'Pengaturan layar aman gagal disimpan.':
      'Failed to save the secure screen setting.',
  'Akun default': 'Default account',
  'Akun pertama': 'First account',
  'Peringatan saat pengeluaran mencapai': 'Warn when spending reaches',
  'Backup lama. Buat yang baru.': 'Old backup. Create a new one.',
  'Buat backup CSV berkala': 'Back up CSV regularly',
  'Belum ada backup': 'No backup yet',
  'Backup: hari ini': 'Backup: today',
  'Backup: 1 hari lalu': 'Backup: 1 day ago',
  'Buat backup': 'Create backup',
  'Zona berbahaya': 'Danger zone',
  'Hapus semua data': 'Delete all data',
  'Hapus semua data?': 'Delete all data?',
  'Hapus seluruh data aplikasi': 'Delete all app data',
  'Semua transaksi, akun, kategori, target, anggaran, dan jadwal akan dihapus permanen.': 'All transactions, accounts, categories, goals, budgets, and schedules will be permanently deleted.',
  'Semua data sudah dihapus.': 'All data has been deleted.',
  'Konfirmasi terakhir': 'Final confirmation',
  'HAPUS': 'DELETE',
  'Ketik HAPUS': 'Type DELETE',
  'Ketik HAPUS untuk menghapus semua data.': 'Type DELETE to delete all data.',
  'Hapus permanen': 'Delete permanently',

  // ── Data bawaan
  'Tunai': 'Cash',
  'Makanan': 'Food',
  'Belanja': 'Shopping',
  'Tagihan': 'Bills',
  'Hiburan': 'Entertainment',
  'Kesehatan': 'Health',
  'Pendidikan': 'Education',
  'Lainnya': 'Other',
  'Gaji': 'Salary',

  // ── Pesan dari provider
  'Gagal memproses transaksi berulang.':
      'Failed to process recurring transactions.',
  'Nominal harus lebih dari 0.': 'Amount must be greater than 0.',
  'Akun asal tidak ditemukan.': 'Source account not found.',
  'Pilih akun tujuan transfer.':
      'Choose a destination account for the transfer.',
  'Akun asal dan tujuan harus berbeda.':
      'Source and destination accounts must differ.',
  'Transfer tidak menggunakan kategori.': 'Transfers do not use a category.',
  'Pilih kategori yang sesuai dengan jenis transaksi.':
      'Choose a category that matches the transaction type.',
  'Transaksi ini tidak memiliki akun tujuan.':
      'This transaction has no destination account.',
  'Gagal menyimpan transaksi.': 'Failed to save the transaction.',
  'Transaksi tidak ditemukan.': 'Transaction not found.',
  'Gagal mengubah transaksi.': 'Failed to update the transaction.',
  'Gagal menghapus transaksi.': 'Failed to delete the transaction.',
  'Nama akun wajib diisi.': 'Account name is required.',
  'Akun tidak ditemukan.': 'Account not found.',
  'Nama akun sudah dipakai.': 'Account name is already in use.',
  'Gagal menyimpan akun.': 'Failed to save the account.',
  'Akun tidak dapat dipulihkan karena namanya sudah dipakai.':
      "The account can't be restored because its name is already in use.",
  'Gagal memulihkan akun.': 'Failed to restore the account.',
  'Minimal harus ada satu akun.': 'There must be at least one account.',
  'Akun ini sudah dipakai transaksi, target, atau jadwal berulang, jadi tidak bisa dihapus.': "This account is used by transactions, goals, or recurring schedules, so it can't be deleted.",
  'Gagal menghapus akun.': 'Failed to delete the account.',
  'Nama kategori wajib diisi.': 'Category name is required.',
  'Kategori tidak ditemukan.': 'Category not found.',
  'Nama kategori sudah ada.': 'Category name already exists.',
  'Gagal menyimpan kategori.': 'Failed to save the category.',
  'Kategori tidak dapat dipulihkan karena namanya sudah dipakai.':
      "The category can't be restored because its name is already in use.",
  'Gagal memulihkan kategori.': 'Failed to restore the category.',
  'Kategori ini sudah dipakai transaksi, anggaran, atau jadwal berulang, jadi tidak bisa dihapus.': "This category is used by transactions, budgets, or recurring schedules, so it can't be deleted.",
  'Gagal menghapus kategori.': 'Failed to delete the category.',
  'Nama target wajib diisi.': 'Goal name is required.',
  'Nominal target harus lebih dari 0.': 'Goal amount must be greater than 0.',
  'Target tidak ditemukan.': 'Goal not found.',
  'Gagal menyimpan target.': 'Failed to save the goal.',
  'Gagal menghapus target.': 'Failed to delete the goal.',
  'Target tidak dapat dipulihkan.': "The goal can't be restored.",
  'Nominal setoran harus lebih dari 0.':
      'Deposit amount must be greater than 0.',
  'Akun setoran tidak ditemukan.': 'Deposit account not found.',
  'Gagal menyimpan setoran.': 'Failed to save the deposit.',
  'Setoran ini membuat riwayat penarikan melebihi saldo target.':
      'This deposit would make the withdrawal history exceed the goal balance.',
  'Setoran tidak ditemukan.': 'Deposit not found.',
  'Gagal mengubah setoran.': 'Failed to update the deposit.',
  'Setoran ini diperlukan untuk menutup riwayat penarikan.':
      'This deposit is needed to cover the withdrawal history.',
  'Gagal menghapus setoran.': 'Failed to delete the deposit.',
  'Gagal menyimpan penarikan.': 'Failed to save the withdrawal.',
  'Penarikan tidak ditemukan.': 'Withdrawal not found.',
  'Gagal mengubah penarikan.': 'Failed to update the withdrawal.',
  'Nominal penarikan harus lebih dari 0.':
      'Withdrawal amount must be greater than 0.',
  'Akun tujuan penarikan tidak ditemukan.':
      'Withdrawal destination account not found.',
  'Penarikan melebihi saldo target yang tersedia pada tanggal itu.':
      'The withdrawal exceeds the goal balance available on that date.',
  'Gagal menghapus penarikan.': 'Failed to delete the withdrawal.',
  'Nominal anggaran harus lebih dari 0.':
      'Budget amount must be greater than 0.',
  'Pilih kategori pengeluaran yang valid.': 'Choose a valid expense category.',
  'Gagal menyimpan anggaran.': 'Failed to save the budget.',
  'Gagal menghapus anggaran.': 'Failed to delete the budget.',
  'Gagal menghapus data.': 'Failed to delete the data.',
  'Gagal menyimpan transaksi berulang.':
      'Failed to save the recurring transaction.',
  'Jadwal tidak ditemukan.': 'Schedule not found.',
  'Gagal menghapus jadwal berulang.':
      'Failed to delete the recurring schedule.',
  'Gagal mengubah status transaksi berulang.':
      'Failed to change the recurring transaction status.',
};
