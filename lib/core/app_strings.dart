import '../models/account_model.dart';

/// Concise bilingual localization dictionary for ChenJian (Indonesian & English).
class AppStrings {
  const AppStrings({required this.isEn});

  final bool isEn;

  String t(String id, String en) => isEn ? en : id;

  // Navigation & Sync status
  String get navNotes => t('Catatan', 'Notes');
  String get navAccounts => t('Akun', 'Accounts');
  String get navAccountsFull => t('Ruang Akun', 'Account Vault');
  String get navSettings => t('Setelan', 'Settings');
  String get syncSyncing => t('Menyinkronkan...', 'Syncing...');
  String get syncActive => t('Drive Sync Aktif', 'Drive Sync Active');
  String get syncOffline => t('Offline Lokal', 'Local Offline');

  // Common actions
  String get cancel => t('Batal', 'Cancel');
  String get save => t('Simpan', 'Save');
  String get add => t('Tambah', 'Add');
  String get delete => t('Hapus', 'Delete');
  String get edit => t('Edit', 'Edit');
  String get reset => t('Reset', 'Reset');
  String get close => t('Tutup', 'Close');
  String get copy => t('Salin', 'Copy');
  String get restore => t('Pulihkan', 'Restore');
  String get done => t('Selesai', 'Done');
  String get filter => t('Filter', 'Filter');
  String get select => t('Pilih', 'Select');
  String get selectAll => t('Pilih Semua', 'Select All');

  // Notes Dashboard
  String get searchNotesHint =>
      t('Cari catatan atau #tag...', 'Search notes or #tag...');
  String get noMatchingNotes =>
      t('Tidak ada catatan cocok.', 'No matching notes.');
  String get emptyNotes => t('Belum ada catatan.', 'No notes yet.');
  String get emptyPreview => t('Kosong', 'Empty');
  String get untitled => t('Tanpa Judul', 'Untitled');
  String get lockedPreview =>
      t('Terkunci — ketuk untuk membuka', 'Locked — tap to unlock');
  String get newNote => t('Catatan', 'Note');
  String get newChecklist => t('Checklist', 'Checklist');
  String get selectPrompt => t(
    'Pilih catatan atau buat baru',
    'Select a note or create a new one',
  );
  String get viewList => t('Tampilan Daftar', 'List View');
  String get viewGrid => t('Tampilan Grid', 'Grid View');
  String get filterTitle => t('Filter Catatan', 'Filter Notes');
  String get viewSection => t('Tampilan', 'View');
  String get folderSection => t('Folder', 'Folders');
  String get tagSection => t('Tag', 'Tags');
  String get newFolder => t('Folder Baru', 'New Folder');
  String get folderHint =>
      t('Contoh: Kuliah, Proyek', 'e.g. Work, Study');
  String get emptyTrash => t('Kosongkan Sampah', 'Empty Trash');
  String get trashAutoNote =>
      t('Hapus otomatis 30 hari.', 'Auto-clears in 30 days.');
  String selectedCount(int count) =>
      isEn ? '$count selected' : '$count dipilih';
  String get pin => t('Pin', 'Pin');
  String get unpin => t('Lepas Pin', 'Unpin');
  String get moveFolder => t('Pindah Folder', 'Move Folder');
  String get archive => t('Arsip', 'Archive');
  String get unarchive => t('Buka Arsip', 'Unarchive');
  String confirmDeleteBatch(int count, bool permanent) {
    if (permanent) {
      return isEn
          ? 'Permanently delete $count selected notes?'
          : 'Hapus permanen $count catatan terpilih?';
    }
    return isEn
        ? 'Move $count selected notes to Trash?'
        : 'Pindahkan $count catatan ke Sampah?';
  }

  // Note Scopes
  String get scopeAll => t('Semua', 'All');
  String get scopePinned => t('Dipin', 'Pinned');
  String get scopeChecklists => t('Checklist', 'Checklists');
  String get scopeArchived => t('Arsip', 'Archive');
  String get scopeTrash => t('Sampah', 'Trash');

  // Note Editor & Insert Tools
  String get readMode => t('Mode Baca', 'Read Mode');
  String get editMode => t('Mode Edit', 'Edit Mode');
  String get insert => t('Sisipkan', 'Insert');
  String get insertChecklist => t('Checklist', 'Checklist');
  String get insertTable => t('Tabel', 'Table');
  String get insertCode => t('Blok Kode', 'Code Block');
  String get insertQuote => t('Kutipan', 'Quote');
  String get insertDivider => t('Garis Pemisah', 'Divider');
  String get insertTimestamp => t('Tanggal & Jam', 'Date & Time');
  String get tableSizeTitle => t('Sisipkan Tabel', 'Insert Table');
  String get rowsLabel => t('Baris', 'Rows');
  String get colsLabel => t('Kolom', 'Columns');
  String get titleHint => t('Judul catatan...', 'Note title...');
  String get bodyHint =>
      t('Tulis catatan, checklist, tabel, atau kode...', 'Write notes, checklists, tables, or code...');
  String get extraBodyHint =>
      t('Catatan tambahan...', 'Additional notes...');
  String get addTag => t('Tag', 'Tag');
  String get tagHint => t('Contoh: kerja, ide', 'e.g. work, idea');
  String get checklistAddHint =>
      t('Tambah item lalu Enter...', 'Add item and press Enter...');
  String get clearCompleted => t('Hapus Selesai', 'Clear Done');
  String get paperColor => t('Warna Kertas', 'Paper Tint');
  String get revisions => t('Riwayat Versi', 'Version History');
  String get noRevisions => t('Belum ada riwayat.', 'No version history yet.');
  String get lockNote => t('Kunci Catatan', 'Lock Note');
  String get unlockNote => t('Buka Kunci Catatan', 'Unlock Note');
  String get encryptedBadge => t('Terenkripsi', 'Encrypted');
  String get lockedNoteTitle => t('Catatan Terkunci', 'Locked Note');
  String get openLockBtn => t('Buka Kunci', 'Unlock');
  String get moveToTrash => t('Hapus ke Sampah', 'Move to Trash');
  String get deletePermanent => t('Hapus Permanen', 'Delete Permanently');
  String get copiedNote => t('Catatan disalin.', 'Note copied.');
  String get copiedCode => t('Kode disalin.', 'Code copied.');
  String get noteLockedSnack => t('Catatan dikunci.', 'Note locked.');
  String get noteUnlockedSnack => t('Kunci dibuka.', 'Note unlocked.');

  // Account Vault
  String get searchAccountsHint =>
      t('Cari layanan, email, API key...', 'Search service, email, API key...');
  String get addAccount => t('Tambah Akun', 'Add Account');
  String get groupByBrand => t('Kelompokkan per Logo', 'Group by Brand');
  String get flatList => t('Daftar Rata', 'Flat List');
  String get lockNow => t('Kunci Sekarang', 'Lock Vault');
  String get filterAccountsTitle => t('Filter Akun', 'Filter Accounts');
  String get favoritesOnly => t('Favorit Saja', 'Favorites Only');
  String get accountTypeSection => t('Jenis Entri', 'Entry Type');
  String get categorySection => t('Kategori', 'Category');
  String get emptyAccounts => t(
    'Belum ada akun tersimpan.',
    'No saved accounts yet.',
  );
  String get noMatchingAccounts =>
      t('Tidak ada akun cocok.', 'No matching accounts.');
  String get selectAccountPrompt => t(
    'Pilih akun atau tambah entri baru',
    'Select an account or add a new entry',
  );
  String entriesCount(int n) => isEn ? '$n entries' : '$n entri';
  String weakNotice(int w, int r, int e) {
    final parts = <String>[
      if (w > 0) isEn ? '$w weak' : '$w sandi lemah',
      if (r > 0) isEn ? '$r reused' : '$r sandi kembar',
      if (e > 0) isEn ? '$e expiring' : '$e kedaluwarsa',
    ];
    return parts.join(' • ');
  }

  String copiedSecretToast(String label) => isEn
      ? '$label copied (auto-clears in 30s).'
      : '$label disalin (otomatis bersih 30 detik).';

  // Vault Gate
  String get setupVaultTitle => t('Buat Master PIN', 'Set Up Master PIN');
  String get lockedVaultTitle => t('Ruang Akun Terkunci', 'Vault Locked');
  String get masterPinLabel =>
      t('Master PIN / Password', 'Master PIN / Password');
  String get confirmPinLabel =>
      t('Ulangi Master PIN', 'Confirm Master PIN');
  String get enableBiometric =>
      t('Sidik Jari / Windows Hello', 'Biometrics / Windows Hello');
  String get activateVault => t('Aktifkan', 'Activate');
  String get unlockVault => t('Buka Kunci', 'Unlock');
  String get unlockBiometric =>
      t('Buka dengan Biometrik', 'Unlock with Biometrics');
  String get pinTooShort =>
      t('Minimal 4 karakter.', 'Minimum 4 characters.');
  String get pinMismatch =>
      t('Konfirmasi tidak sama.', 'Confirmation does not match.');
  String get pinEmpty =>
      t('Masukkan Master PIN.', 'Enter Master PIN.');
  String get pinWrong =>
      t('Master PIN / Password salah.', 'Incorrect Master PIN / Password.');
  String savedCountLabel(int count) =>
      isEn ? '$count encrypted entries' : '$count entri terenkripsi';

  // Account Detail & Form
  String get addEntryTitle => t('Tambah Akun', 'New Account');
  String get editEntryTitle => t('Edit Akun', 'Edit Account');
  String get changeLogo => t('Ubah Logo', 'Change Logo');
  String get pickLogoTitle => t('Pilih Logo', 'Pick Brand Logo');
  String get uploadImage => t('Upload Gambar', 'Upload Image');
  String get serviceNameLabel => t(
    'Nama Layanan (Google, BCA, OpenAI)',
    'Service Name (Google, BCA, OpenAI)',
  );
  String get providerNameLabel => t(
    'Provider / Layanan (OpenAI, AWS, GitHub)',
    'Provider (OpenAI, AWS, GitHub)',
  );
  String get aliasLabel => t('Label (Utama, Kerja)', 'Label (Main, Work)');
  String get credentialsHeader => t('Kredensial', 'Credentials');
  String get financeHeader => t('Rekening & PIN', 'Account & PIN');
  String get apiHeader => t('API & Secret Key', 'API & Secret Key');
  String get ssoHeader => t('Relasi Login', 'Login Relation');
  String get loginMethodLabel => t('Metode Login', 'Login Method');
  String get linkedAccountLabel => t('Akun Induk', 'Parent Account');
  String get notLinked => t('Tidak ditautkan', 'Not linked');
  String get totpSection => t('2FA (TOTP) & Recovery', '2FA (TOTP) & Recovery');
  String get totpFieldLabel =>
      t('Secret Key 2FA (Base32 / otpauth://)', '2FA Secret Key (Base32 / otpauth://)');
  String get recoveryFieldLabel =>
      t('Recovery Codes (1 per baris)', 'Recovery Codes (1 per line)');
  String get customFieldsSection => t('Kolom Tambahan', 'Custom Fields');
  String get addField => t('Tambah Kolom', 'Add Field');
  String get fieldName => t('Nama Kolom', 'Field Name');
  String get fieldValue => t('Isi', 'Value');
  String get accountNotesSection => t('Catatan', 'Notes');
  String get totpLiveTitle => t('Kode 2FA (TOTP)', '2FA Code (TOTP)');
  String get copyOtp => t('Salin OTP', 'Copy OTP');
  String get relationSection => t('Relasi Login', 'Login Relation');
  String usedByAccounts(int count) => isEn
      ? 'Used to sign in by ($count):'
      : 'Dipakai login oleh ($count):';
  String get recoveryTitle => t('Recovery Codes', 'Recovery Codes');
  String get copyActiveRecovery => t('Salin Aktif', 'Copy Active');
  String get recoveryUsed => t('Sudah dipakai', 'Used');
  String get deleteConfirmTitle => t('Hapus Entri?', 'Delete Entry?');
  String deleteConfirmBody(String name) => isEn
      ? 'Delete "$name" permanently?'
      : 'Hapus "$name" secara permanen?';
  String get serviceRequired =>
      t('Nama layanan wajib diisi.', 'Service name is required.');

  // Settings
  String get settingsTitle => t('Setelan', 'Settings');
  String get syncSection => t('Sinkronisasi Google Drive', 'Google Drive Sync');
  String get connectedLabel => t('Terhubung', 'Connected');
  String get notConnectedLabel => t('Belum terhubung', 'Not connected');
  String get lastSyncLabel => t('Terakhir', 'Last sync');
  String get neverSynced => t('Belum pernah', 'Never');
  String get connectBtn => t('Hubungkan', 'Connect');
  String get disconnectBtn => t('Putuskan', 'Disconnect');
  String get connectingBtn => t('Menghubungkan...', 'Connecting...');
  String get autoSyncLabel => t('Auto-Sync saat ada perubahan', 'Auto-Sync on changes');
  String get syncNowBtn => t('Sinkronkan', 'Sync Now');
  String get backupSection => t('Cadangan (.cjvault)', 'Backup (.cjvault)');
  String get exportBackup => t('Ekspor .cjvault', 'Export .cjvault');
  String get importBackup => t('Impor .cjvault', 'Import .cjvault');
  String get backupExported => t('Backup disimpan.', 'Backup saved.');
  String backupImported(int n) =>
      isEn ? '$n entries merged.' : '$n entri digabungkan.';
  String get securitySection => t('Keamanan & Password', 'Security & Password');
  String get autoLockLabel => t('Kunci Otomatis', 'Auto-Lock');
  String get immediate => t('Langsung', 'Immediate');
  String secondsLabel(int s) => isEn ? '${s}s' : '$s Detik';
  String minutesLabel(int m) => isEn ? '${m}m' : '$m Menit';
  String get changeMasterPin => t('Ubah Master PIN', 'Change Master PIN');
  String get quickPasswordGen => t('Password Cepat', 'Quick Password');
  String get appearanceSection => t('Tampilan & Bahasa', 'Appearance & Language');
  String get languageLabel => t('Bahasa / Language', 'Language / Bahasa');
  String get themeLabel => t('Tema', 'Theme');
  String get themeSystem => t('Sistem', 'System');
  String get themeLight => t('Terang', 'Light');
  String get themeDark => t('Gelap', 'Dark');
  String get autoSortChecklistLabel =>
      t('Checklist selesai otomatis turun', 'Move completed items to bottom');
  String get manageFoldersLabel => t('Folder', 'Folders');

  String kindLabel(AccountKind k) {
    return switch (k) {
      AccountKind.general => t('Akun Umum', 'General'),
      AccountKind.finance => t('Bank & E-Wallet', 'Bank & Wallet'),
      AccountKind.apiKey => t('API & Secret Key', 'API & Secret Key'),
    };
  }

  String categoryLabel(AccountCategory c) {
    return switch (c) {
      AccountCategory.email => 'Email',
      AccountCategory.social => t('Sosmed', 'Social'),
      AccountCategory.finance => t('Finansial', 'Finance'),
      AccountCategory.developer => 'Developer & API',
      AccountCategory.shopping => t('Belanja', 'Shopping'),
      AccountCategory.gaming => 'Game',
      AccountCategory.work => t('Kerja', 'Work'),
      AccountCategory.entertainment => t('Hiburan', 'Media'),
      AccountCategory.government => t('Publik', 'Public'),
      AccountCategory.other => t('Lainnya', 'Other'),
    };
  }
}
