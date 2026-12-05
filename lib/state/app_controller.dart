import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';

import '../config/oauth_config.dart';
import '../core/app_strings.dart';
import '../core/crypto_service.dart';
import '../core/hlc.dart';
import '../core/platform_security.dart';
import '../data/local_db.dart';
import '../models/account_model.dart';
import '../models/note_model.dart';
import '../sync/gdrive_sync_service.dart';

enum NoteFilterScope { all, pinned, checklists, archived, trash }

class AppController extends ChangeNotifier {
  AppController._(this._db, this._hlc, this._syncService);

  final LocalDatabase _db;
  final HlcClock _hlc;
  final GoogleDriveSyncService _syncService;

  // Navigation & Theme
  int _activeTabIndex = 0; // 0: Catatan, 1: Akun, 2: Setelan
  ThemeMode _themeMode = ThemeMode.system;
  String _localeCode = 'id';
  bool _isGridMode = false;
  bool _autoSortChecklist = true;
  int _autoLockSeconds = 60; // 0 = immediate, 30, 60, 300

  // Notes state
  List<NoteItem> _allNotes = <NoteItem>[];
  List<String> _folders = <String>['Umum', 'Pribadi', 'Kerja', 'Ide'];
  NoteFilterScope _noteScope = NoteFilterScope.all;
  String? _selectedFolder;
  String? _selectedTag;
  String _noteSearchQuery = '';
  String? _selectedNoteId;
  final Set<String> _sessionUnlockedNoteIds = <String>{};

  // Vault / Accounts state
  bool _isVaultInitialized = false;
  bool _isVaultUnlocked = false;
  bool _biometricUnlockEnabled = false;
  bool _canUseBiometrics = false;
  Uint8List? _activeDekBytes;
  List<AccountItem> _unlockedAccounts = <AccountItem>[];
  int _lockedVaultCount = 0;
  bool _groupAccountsByBrand = false;
  AccountCategory? _selectedAccountCategory;
  AccountKind? _selectedAccountKind;
  bool _onlyFavoriteAccounts = false;
  String _accountSearchQuery = '';
  String? _selectedAccountId;

  // Sync state
  bool _autoSyncEnabled = true;
  bool _isSyncing = false;
  int? _lastSyncedAtMs;
  String? _lastSyncError;
  Timer? _syncDebounceTimer;
  DateTime? _backgroundedAt;

  // Getters
  int get activeTabIndex => _activeTabIndex;
  ThemeMode get themeMode => _themeMode;
  String get localeCode => _localeCode;
  AppStrings get s => AppStrings(isEn: _localeCode == 'en');
  bool get isGridMode => _isGridMode;
  bool get autoSortChecklist => _autoSortChecklist;
  int get autoLockSeconds => _autoLockSeconds;

  List<String> get folders => List<String>.unmodifiable(_folders);
  NoteFilterScope get noteScope => _noteScope;
  String? get selectedFolder => _selectedFolder;
  String? get selectedTag => _selectedTag;
  String get noteSearchQuery => _noteSearchQuery;
  String? get selectedNoteId => _selectedNoteId;

  bool get isVaultInitialized => _isVaultInitialized;
  bool get isVaultUnlocked => _isVaultUnlocked;
  bool get biometricUnlockEnabled => _biometricUnlockEnabled;
  bool get canUseBiometrics => _canUseBiometrics;
  int get totalVaultCount =>
      _isVaultUnlocked ? _unlockedAccounts.length : _lockedVaultCount;
  bool get groupAccountsByBrand => _groupAccountsByBrand;
  AccountCategory? get selectedAccountCategory => _selectedAccountCategory;
  AccountKind? get selectedAccountKind => _selectedAccountKind;
  bool get onlyFavoriteAccounts => _onlyFavoriteAccounts;
  String get accountSearchQuery => _accountSearchQuery;
  String? get selectedAccountId => _selectedAccountId;

  bool get autoSyncEnabled => _autoSyncEnabled;
  bool get isSyncing => _isSyncing;
  int? get lastSyncedAtMs => _lastSyncedAtMs;
  String? get lastSyncError => _lastSyncError;
  String? get connectedGoogleEmail => _syncService.connectedEmail;
  bool get isGoogleConnected => _syncService.connectedEmail != null;

  static Future<AppController> initialize() async {
    final db = await LocalDatabase.open();
    String? nodeId = db.getMeta('node_id');
    if (nodeId == null || nodeId.isEmpty) {
      nodeId = IdGenerator.newNodeId();
      db.setMeta('node_id', nodeId);
    }
    final lastHlc = db.getMeta('last_hlc');
    final hlc = HlcClock(nodeId: nodeId, initialHlc: lastHlc);
    final oauth = await OAuthConfig.load();
    final syncSvc = GoogleDriveSyncService(oauthConfig: oauth);

    final ctrl = AppController._(db, hlc, syncSvc);
    await ctrl._loadInitialState();
    return ctrl;
  }

  Future<void> _loadInitialState() async {
    final themeStr = _db.getMeta('theme_mode');
    if (themeStr == 'light') _themeMode = ThemeMode.light;
    if (themeStr == 'dark') _themeMode = ThemeMode.dark;

    final locStr = _db.getMeta('app_locale');
    if (locStr == 'en' || locStr == 'id') _localeCode = locStr!;

    _isGridMode = _db.getMeta('notes_grid_mode') == 'true';
    _autoSortChecklist = _db.getMeta('auto_sort_checklist') != 'false';
    _autoLockSeconds = int.tryParse(_db.getMeta('auto_lock_sec') ?? '') ?? 60;
    _autoSyncEnabled = _db.getMeta('auto_sync_enabled') != 'false';
    _groupAccountsByBrand = _db.getMeta('group_by_brand') == 'true';
    _lastSyncedAtMs = int.tryParse(_db.getMeta('last_synced_ms') ?? '');

    final rawFolders = _db.getMeta('custom_folders');
    if (rawFolders != null && rawFolders.isNotEmpty) {
      try {
        final decoded = (jsonDecode(rawFolders) as List<dynamic>)
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
        if (decoded.isNotEmpty) _folders = decoded;
      } catch (_) {}
    }

    _allNotes = _db.loadAllNotes();
    _purgeExpiredTrash();

    final salt = _db.getMeta('vault_salt');
    final wrappedDek = _db.getMeta('vault_wrapped_dek');
    final verifier = _db.getMeta('vault_verifier');
    _isVaultInitialized =
        salt != null && wrappedDek != null && verifier != null;
    _lockedVaultCount = _db.countActiveVaultRecords();

    _canUseBiometrics = await PlatformSecurity.canUseBiometrics();
    final bioDek = await PlatformSecurity.readBiometricDek();
    _biometricUnlockEnabled = bioDek != null && bioDek.isNotEmpty;

    // Seed one helpful starter note on first install if database is completely empty
    if (_allNotes.isEmpty && !_isVaultInitialized) {
      await _seedWelcomeNote();
    }

    notifyListeners();

    // Restore Google Drive session silently & sync in background
    unawaited(_restoreSyncOnStartup());
  }

  Future<void> _restoreSyncOnStartup() async {
    await _syncService.restoreSessionSilently();
    notifyListeners();
    if (isGoogleConnected && _autoSyncEnabled) {
      await syncNow(silent: true);
    }
  }

  Future<void> _seedWelcomeNote() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = _nextHlc();
    final welcome = NoteItem(
      id: IdGenerator.newId(),
      title: 'Selamat Datang di ChenJian (陈笺)',
      body:
          'Ruang Catatan ini langsung terbuka instan untuk mencatat ide harian, daftar tugas, hingga potongan kode.\n\n'
          'Untuk menyimpan Akun Google, Sosial Media, PIN Bank/E-Wallet, maupun API Key & Secret Key secara terpisah dan berlogo resmi, buka tab Ruang Akun.',
      checklist: <ChecklistEntry>[
        ChecklistEntry(
          id: IdGenerator.newId(),
          text: 'Coba buat catatan cepat atau checklist harian',
          done: true,
        ),
        ChecklistEntry(
          id: IdGenerator.newId(),
          text: 'Siapkan Master PIN di tab Ruang Akun',
          done: false,
        ),
        ChecklistEntry(
          id: IdGenerator.newId(),
          text: 'Hubungkan Auto-Sync Google Drive di Setelan',
          done: false,
        ),
      ],
      isChecklistMode: false,
      folder: 'Umum',
      tags: const <String>['panduan'],
      isPinned: true,
      createdAtMs: now,
      updatedAtMs: now,
      hlc: hlc,
    );
    _db.upsertNote(welcome);
    _allNotes = _db.loadAllNotes();
    _selectedNoteId = welcome.id;
  }

  String _nextHlc() {
    final next = _hlc.now();
    _db.setMeta('last_hlc', next);
    return next;
  }

  // --- Navigation, Lifecycle & Screen Protection ---

  void setActiveTab(int index) {
    if (_activeTabIndex == index) return;
    _activeTabIndex = index;
    _updateScreenSecurityFlag();
    notifyListeners();
  }

  void _updateScreenSecurityFlag() {
    final viewingVault = _activeTabIndex == 1;
    final selectedNote = getNoteById(_selectedNoteId);
    final viewingLockedNote =
        _activeTabIndex == 0 && (selectedNote?.isLocked ?? false);
    PlatformSecurity.setSecureScreen(viewingVault || viewingLockedNote);
  }

  void handleAppLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _backgroundedAt ??= DateTime.now();
      if (_autoLockSeconds == 0 && _isVaultUnlocked) {
        lockVault();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_backgroundedAt != null && _isVaultUnlocked) {
        final elapsed = DateTime.now().difference(_backgroundedAt!).inSeconds;
        if (elapsed >= _autoLockSeconds) {
          lockVault();
        }
      }
      _backgroundedAt = null;
      _updateScreenSecurityFlag();
      if (isGoogleConnected && _autoSyncEnabled) {
        unawaited(syncNow(silent: true));
      }
    }
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    final str = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    _db.setMeta('theme_mode', str);
    notifyListeners();
  }

  void setLocaleCode(String code) {
    if (code != 'id' && code != 'en') return;
    _localeCode = code;
    _db.setMeta('app_locale', code);
    notifyListeners();
  }

  void toggleGridMode() {
    _isGridMode = !_isGridMode;
    _db.setMeta('notes_grid_mode', _isGridMode.toString());
    notifyListeners();
  }

  void setAutoSortChecklist(bool value) {
    _autoSortChecklist = value;
    _db.setMeta('auto_sort_checklist', value.toString());
    notifyListeners();
  }

  void setAutoLockSeconds(int seconds) {
    _autoLockSeconds = seconds;
    _db.setMeta('auto_lock_sec', seconds.toString());
    notifyListeners();
  }

  // --- Notes Filtering & CRUD ---

  List<String> get allTags {
    final set = <String>{};
    for (final n in _allNotes) {
      if (!n.isTrashed) set.addAll(n.tags);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<NoteItem> get filteredNotes {
    final q = _noteSearchQuery.trim().toLowerCase();
    final filtered = _allNotes.where((NoteItem n) {
      if (_noteScope == NoteFilterScope.trash) {
        if (!n.isTrashed) return false;
      } else if (_noteScope == NoteFilterScope.archived) {
        if (n.isTrashed || !n.isArchived) return false;
      } else {
        if (n.isTrashed || n.isArchived) return false;
        if (_noteScope == NoteFilterScope.pinned && !n.isPinned) return false;
        if (_noteScope == NoteFilterScope.checklists && !n.isChecklistMode) {
          return false;
        }
      }

      if (_selectedFolder != null && n.folder != _selectedFolder) return false;
      if (_selectedTag != null && !n.tags.contains(_selectedTag)) return false;

      if (q.isNotEmpty) {
        final inTitle = n.title.toLowerCase().contains(q);
        final inFolder = n.folder.toLowerCase().contains(q);
        final inTags = n.tags.any((t) => t.toLowerCase().contains(q));
        if (n.isLocked && !isNoteUnlockedInSession(n.id)) {
          return inTitle || inFolder || inTags;
        }
        final inBody = n.body.toLowerCase().contains(q);
        final inList =
            n.checklist.any((c) => c.text.toLowerCase().contains(q));
        return inTitle || inBody || inList || inFolder || inTags;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (_noteScope != NoteFilterScope.trash && a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAtMs.compareTo(a.updatedAtMs);
    });
    return filtered;
  }

  NoteItem? getNoteById(String? id) {
    if (id == null) return null;
    for (final n in _allNotes) {
      if (n.id == id) return n;
    }
    return null;
  }

  bool isNoteUnlockedInSession(String noteId) =>
      _isVaultUnlocked || _sessionUnlockedNoteIds.contains(noteId);

  void selectNote(String? id) {
    _selectedNoteId = id;
    _updateScreenSecurityFlag();
    notifyListeners();
  }

  void setNoteFilter({
    NoteFilterScope? scope,
    String? folder,
    bool clearFolder = false,
    String? tag,
    bool clearTag = false,
  }) {
    if (scope != null) _noteScope = scope;
    if (clearFolder) {
      _selectedFolder = null;
    } else if (folder != null) {
      _selectedFolder = folder;
    }
    if (clearTag) {
      _selectedTag = null;
    } else if (tag != null) {
      _selectedTag = tag;
    }
    notifyListeners();
  }

  void setNoteSearchQuery(String query) {
    _noteSearchQuery = query;
    notifyListeners();
  }

  void addFolder(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _folders.contains(trimmed)) return;
    _folders = <String>[..._folders, trimmed];
    _db.setMeta('custom_folders', jsonEncode(_folders));
    notifyListeners();
    _scheduleAutoSync();
  }

  void removeFolder(String name) {
    if (name == 'Umum') return;
    _folders = _folders.where((f) => f != name).toList();
    if (_selectedFolder == name) _selectedFolder = null;
    _db.setMeta('custom_folders', jsonEncode(_folders));
    for (final n in _allNotes.where((e) => e.folder == name)) {
      saveNote(n.copyWith(folder: 'Umum'));
    }
    notifyListeners();
    _scheduleAutoSync();
  }

  NoteItem createNote({bool checklistMode = false}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = _nextHlc();
    final folder = _selectedFolder ?? 'Umum';
    final note = NoteItem(
      id: IdGenerator.newId(),
      title: '',
      body: '',
      checklist: checklistMode
          ? <ChecklistEntry>[ChecklistEntry(id: IdGenerator.newId(), text: '')]
          : const <ChecklistEntry>[],
      isChecklistMode: checklistMode,
      folder: folder,
      tags: _selectedTag != null ? <String>[_selectedTag!] : const <String>[],
      createdAtMs: now,
      updatedAtMs: now,
      hlc: hlc,
    );
    _db.upsertNote(note);
    _allNotes = <NoteItem>[note, ..._allNotes];
    _selectedNoteId = note.id;
    if (_noteScope == NoteFilterScope.trash ||
        _noteScope == NoteFilterScope.archived) {
      _noteScope = NoteFilterScope.all;
    }
    notifyListeners();
    _scheduleAutoSync();
    return note;
  }

  Future<void> saveNote(NoteItem updated, {bool recordRevision = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = _nextHlc();
    final existing = getNoteById(updated.id);

    List<NoteRevision> revisions = updated.revisions;
    if (recordRevision &&
        existing != null &&
        existing.body.trim().isNotEmpty &&
        existing.body.trim() != updated.body.trim() &&
        !updated.isLocked) {
      final lastSaved = revisions.isNotEmpty ? revisions.first.savedAtMs : 0;
      if (now - lastSaved >= 20000) {
        revisions = <NoteRevision>[
          NoteRevision(
            savedAtMs: existing.updatedAtMs,
            title: existing.title,
            body: existing.body,
          ),
          ...revisions,
        ].take(8).toList();
      }
    }

    NoteItem toPersist = updated.copyWith(
      revisions: revisions,
      updatedAtMs: now,
      hlc: hlc,
    );

    // If note is locked and DEK is unlocked in session, encrypt body & checklist on disk
    if (toPersist.isLocked && _activeDekBytes != null) {
      final secretPayload = jsonEncode(<String, dynamic>{
        'body': toPersist.body,
        'checklist': toPersist.checklist.map((e) => e.toJson()).toList(),
      });
      final enc = await CryptoService.encryptString(
        plaintext: secretPayload,
        key: SecretKey(_activeDekBytes!),
      );
      final diskCopy = toPersist.copyWith(
        body: '',
        checklist: const <ChecklistEntry>[],
        revisions: const <NoteRevision>[],
        encryptedPayload: enc,
      );
      _db.upsertNote(diskCopy);
      toPersist = toPersist.copyWith(encryptedPayload: enc);
    } else {
      _db.upsertNote(toPersist);
    }

    final idx = _allNotes.indexWhere((e) => e.id == toPersist.id);
    if (idx >= 0) {
      _allNotes[idx] = toPersist;
    } else {
      _allNotes.insert(0, toPersist);
    }
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<bool> toggleNoteLock(NoteItem note) async {
    if (_activeDekBytes == null) return false;
    if (note.isLocked) {
      NoteItem unlocked = note;
      if (note.body.isEmpty &&
          note.checklist.isEmpty &&
          note.encryptedPayload != null) {
        unlocked = await _decryptLockedNote(note, _activeDekBytes!);
      }
      await saveNote(
        unlocked.copyWith(isLocked: false, clearEncryptedPayload: true),
      );
      _sessionUnlockedNoteIds.remove(note.id);
    } else {
      _sessionUnlockedNoteIds.add(note.id);
      await saveNote(note.copyWith(isLocked: true));
    }
    _updateScreenSecurityFlag();
    return true;
  }

  Future<NoteItem> _decryptLockedNote(NoteItem note, Uint8List dekBytes) async {
    if (!note.isLocked || note.encryptedPayload == null) return note;
    try {
      final clear = await CryptoService.decryptString(
        packedCiphertext: note.encryptedPayload!,
        key: SecretKey(dekBytes),
      );
      final map = jsonDecode(clear) as Map<String, dynamic>;
      final rawList = map['checklist'] as List<dynamic>? ?? const <dynamic>[];
      return note.copyWith(
        body: map['body'] as String? ?? '',
        checklist: rawList
            .map((e) => ChecklistEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
    } catch (_) {
      return note;
    }
  }

  Future<void> moveToTrash(NoteItem note) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await saveNote(
      note.copyWith(isTrashed: true, trashedAtMs: now, isPinned: false),
    );
    if (_selectedNoteId == note.id) _selectedNoteId = null;
    notifyListeners();
  }

  Future<void> restoreFromTrash(NoteItem note) async {
    await saveNote(note.copyWith(isTrashed: false, clearTrashedAt: true));
  }

  Future<void> deleteNotePermanently(String noteId) async {
    final existing = getNoteById(noteId);
    if (existing == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final tombstone = NoteItem(
      id: existing.id,
      title: '',
      body: '',
      createdAtMs: existing.createdAtMs,
      updatedAtMs: now,
      hlc: _nextHlc(),
      isDeleted: true,
    );
    _db.upsertNote(tombstone);
    _allNotes.removeWhere((n) => n.id == noteId);
    if (_selectedNoteId == noteId) _selectedNoteId = null;
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> emptyTrash() async {
    final trashedIds =
        _allNotes.where((n) => n.isTrashed).map((n) => n.id).toList();
    for (final id in trashedIds) {
      await deleteNotePermanently(id);
    }
  }

  Future<void> batchTogglePin(Set<String> ids) async {
    final targets = _allNotes.where((n) => ids.contains(n.id)).toList();
    if (targets.isEmpty) return;
    final shouldPin = targets.any((n) => !n.isPinned);
    for (final n in targets) {
      await saveNote(n.copyWith(isPinned: shouldPin));
    }
  }

  Future<void> batchMoveToFolder(Set<String> ids, String folder) async {
    final targets = _allNotes.where((n) => ids.contains(n.id)).toList();
    for (final n in targets) {
      await saveNote(n.copyWith(folder: folder));
    }
  }

  Future<void> batchArchive(Set<String> ids, {required bool archive}) async {
    final targets = _allNotes.where((n) => ids.contains(n.id)).toList();
    for (final n in targets) {
      await saveNote(n.copyWith(isArchived: archive, isPinned: false));
    }
  }

  Future<void> batchMoveToTrash(Set<String> ids) async {
    for (final id in ids.toList()) {
      final note = getNoteById(id);
      if (note != null) {
        await moveToTrash(note);
      }
    }
  }

  Future<void> batchDeletePermanently(Set<String> ids) async {
    for (final id in ids.toList()) {
      await deleteNotePermanently(id);
    }
  }

  void _purgeExpiredTrash() {
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final expired = _allNotes.where(
      (n) => n.isTrashed && (n.trashedAtMs ?? n.updatedAtMs) < cutoff,
    ).toList();
    for (final n in expired) {
      deleteNotePermanently(n.id);
    }
  }

  // --- Vault Initialization, Lock/Unlock & Accounts CRUD ---

  Future<void> setupNewVault({
    required String masterSecret,
    required bool enableBiometric,
  }) async {
    final keys = await CryptoService.createNewVaultKeys(masterSecret);
    final hlc = _nextHlc();
    _db.setMeta('vault_salt', keys.saltBase64);
    _db.setMeta('vault_wrapped_dek', keys.wrappedDek);
    _db.setMeta('vault_verifier', keys.verifier);
    _db.setMeta('vault_header_hlc', hlc);

    _activeDekBytes = keys.dekBytes;
    _isVaultInitialized = true;
    _isVaultUnlocked = true;

    if (enableBiometric && _canUseBiometrics) {
      await PlatformSecurity.saveBiometricDek(base64Encode(keys.dekBytes));
      _biometricUnlockEnabled = true;
    } else {
      await PlatformSecurity.clearBiometricDek();
      _biometricUnlockEnabled = false;
    }

    await _loadAndDecryptVaultItems(keys.dekBytes);
    _updateScreenSecurityFlag();
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<bool> unlockWithMasterSecret(String masterSecret) async {
    final salt = _db.getMeta('vault_salt');
    final wrappedDek = _db.getMeta('vault_wrapped_dek');
    final verifier = _db.getMeta('vault_verifier');
    if (salt == null || wrappedDek == null || verifier == null) return false;

    final dekBytes = await CryptoService.unlockVaultWithSecret(
      masterSecret: masterSecret,
      saltBase64: salt,
      wrappedDek: wrappedDek,
      verifier: verifier,
    );
    if (dekBytes == null) return false;

    _activeDekBytes = dekBytes;
    _isVaultUnlocked = true;
    await _loadAndDecryptVaultItems(dekBytes);
    await _decryptAllLockedNotesInMemory(dekBytes);
    _updateScreenSecurityFlag();
    notifyListeners();
    return true;
  }

  Future<bool> unlockWithBiometric() async {
    if (!_biometricUnlockEnabled || !_canUseBiometrics) return false;
    final bioDekStr = await PlatformSecurity.readBiometricDek();
    final verifier = _db.getMeta('vault_verifier');
    if (bioDekStr == null || verifier == null) return false;

    final ok = await PlatformSecurity.authenticateBiometric();
    if (!ok) return false;

    try {
      final dekBytes = Uint8List.fromList(base64Decode(bioDekStr));
      final check = await CryptoService.decryptString(
        packedCiphertext: verifier,
        key: SecretKey(dekBytes),
      );
      if (check != 'chenjian-vault-ok-v1') return false;

      _activeDekBytes = dekBytes;
      _isVaultUnlocked = true;
      await _loadAndDecryptVaultItems(dekBytes);
      await _decryptAllLockedNotesInMemory(dekBytes);
      _updateScreenSecurityFlag();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && _activeDekBytes != null && _canUseBiometrics) {
      final ok = await PlatformSecurity.authenticateBiometric(
        reason: 'Aktifkan buka kunci cepat biometrik untuk ChenJian',
      );
      if (!ok) return;
      await PlatformSecurity.saveBiometricDek(base64Encode(_activeDekBytes!));
      _biometricUnlockEnabled = true;
    } else {
      await PlatformSecurity.clearBiometricDek();
      _biometricUnlockEnabled = false;
    }
    notifyListeners();
  }

  Future<bool> changeMasterSecret({
    required String currentSecret,
    required String newSecret,
  }) async {
    final salt = _db.getMeta('vault_salt');
    final wrappedDek = _db.getMeta('vault_wrapped_dek');
    final verifier = _db.getMeta('vault_verifier');
    if (salt == null || wrappedDek == null || verifier == null) return false;

    final verifiedDek = await CryptoService.unlockVaultWithSecret(
      masterSecret: currentSecret,
      saltBase64: salt,
      wrappedDek: wrappedDek,
      verifier: verifier,
    );
    if (verifiedDek == null) return false;

    final rewrapped = await CryptoService.rewrapDek(
      dekBytes: verifiedDek,
      newMasterSecret: newSecret,
    );
    _db.setMeta('vault_salt', rewrapped.saltBase64);
    _db.setMeta('vault_wrapped_dek', rewrapped.wrappedDek);
    _db.setMeta('vault_verifier', rewrapped.verifier);
    _db.setMeta('vault_header_hlc', _nextHlc());
    notifyListeners();
    _scheduleAutoSync();
    return true;
  }

  void lockVault() {
    if (_activeDekBytes != null) {
      _activeDekBytes!.fillRange(0, _activeDekBytes!.length, 0);
      _activeDekBytes = null;
    }
    _isVaultUnlocked = false;
    _unlockedAccounts = <AccountItem>[];
    _selectedAccountId = null;
    _sessionUnlockedNoteIds.clear();
    // Reload disk notes so locked notes revert to masked state in RAM
    _allNotes = _db.loadAllNotes();
    _lockedVaultCount = _db.countActiveVaultRecords();
    _updateScreenSecurityFlag();
    notifyListeners();
  }

  Future<void> _loadAndDecryptVaultItems(Uint8List dekBytes) async {
    final key = SecretKey(dekBytes);
    final records = _db.loadEncryptedVaultRecords(includeDeleted: false);
    final decrypted = <AccountItem>[];
    for (final rec in records) {
      try {
        final clear = await CryptoService.decryptString(
          packedCiphertext: rec.ciphertext,
          key: key,
        );
        final item =
            AccountItem.fromJson(jsonDecode(clear) as Map<String, dynamic>);
        if (!item.isDeleted) {
          decrypted.add(item);
        }
      } catch (_) {}
    }
    _unlockedAccounts = decrypted;
    _lockedVaultCount = decrypted.length;
  }

  Future<void> _decryptAllLockedNotesInMemory(Uint8List dekBytes) async {
    final updatedList = <NoteItem>[];
    for (final n in _allNotes) {
      if (n.isLocked && n.encryptedPayload != null) {
        final clearNote = await _decryptLockedNote(n, dekBytes);
        updatedList.add(clearNote);
      } else {
        updatedList.add(n);
      }
    }
    _allNotes = updatedList;
  }

  // --- Accounts Filtering, Relations & Mutations ---

  List<AccountItem> get allUnlockedAccounts =>
      List<AccountItem>.unmodifiable(_unlockedAccounts);

  List<AccountItem> get filteredAccounts {
    final q = _accountSearchQuery.trim().toLowerCase();
    final list = _unlockedAccounts.where((AccountItem a) {
      if (_onlyFavoriteAccounts && !a.isFavorite) return false;
      if (_selectedAccountCategory != null &&
          a.category != _selectedAccountCategory) {
        return false;
      }
      if (_selectedAccountKind != null && a.kind != _selectedAccountKind) {
        return false;
      }
      if (q.isNotEmpty) {
        return a.serviceName.toLowerCase().contains(q) ||
            a.accountLabel.toLowerCase().contains(q) ||
            a.username.toLowerCase().contains(q) ||
            a.email.toLowerCase().contains(q) ||
            a.phone.toLowerCase().contains(q) ||
            a.projectName.toLowerCase().contains(q) ||
            a.accountNumber.toLowerCase().contains(q) ||
            a.url.toLowerCase().contains(q) ||
            a.notes.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
      final byService =
          a.serviceName.toLowerCase().compareTo(b.serviceName.toLowerCase());
      if (byService != 0) return byService;
      return b.updatedAtMs.compareTo(a.updatedAtMs);
    });
    return list;
  }

  /// Groups filtered accounts by normalized brand/service for clean scanning.
  Map<String, List<AccountItem>> get groupedAccountsByService {
    final groups = <String, List<AccountItem>>{};
    for (final acct in filteredAccounts) {
      final groupKey = acct.brandKey != 'custom' && acct.brandKey.isNotEmpty
          ? acct.serviceName.trim()
          : acct.serviceName.trim();
      groups.putIfAbsent(groupKey, () => <AccountItem>[]).add(acct);
    }
    return groups;
  }

  AccountItem? getAccountById(String? id) {
    if (id == null) return null;
    for (final a in _unlockedAccounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Reverse relation lookup: returns all accounts that log in via [parentAccountId].
  List<AccountItem> getLinkedChildAccounts(String parentAccountId) {
    return _unlockedAccounts
        .where((a) => a.linkedAccountId == parentAccountId && a.id != parentAccountId)
        .toList();
  }

  void selectAccount(String? id) {
    _selectedAccountId = id;
    notifyListeners();
  }

  void setGroupAccountsByBrand(bool value) {
    _groupAccountsByBrand = value;
    _db.setMeta('group_by_brand', value.toString());
    notifyListeners();
  }

  void setAccountFilters({
    AccountCategory? category,
    bool clearCategory = false,
    AccountKind? kind,
    bool clearKind = false,
    bool? onlyFavorites,
  }) {
    if (clearCategory) {
      _selectedAccountCategory = null;
    } else if (category != null) {
      _selectedAccountCategory = category;
    }
    if (clearKind) {
      _selectedAccountKind = null;
    } else if (kind != null) {
      _selectedAccountKind = kind;
    }
    if (onlyFavorites != null) _onlyFavoriteAccounts = onlyFavorites;
    notifyListeners();
  }

  void setAccountSearchQuery(String query) {
    _accountSearchQuery = query;
    notifyListeners();
  }

  Future<AccountItem> saveAccount(AccountItem item) async {
    if (_activeDekBytes == null) {
      throw StateError('Ruang Akun masih terkunci.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = _nextHlc();
    final updated = item.copyWith(updatedAtMs: now, hlc: hlc, isDeleted: false);

    final cipher = await CryptoService.encryptString(
      plaintext: updated.toJsonString(),
      key: SecretKey(_activeDekBytes!),
    );
    _db.upsertEncryptedVaultRecord(
      EncryptedVaultRecord(
        id: updated.id,
        ciphertext: cipher,
        updatedAtMs: now,
        hlc: hlc,
        isDeleted: false,
      ),
    );

    final idx = _unlockedAccounts.indexWhere((a) => a.id == updated.id);
    if (idx >= 0) {
      _unlockedAccounts[idx] = updated;
    } else {
      _unlockedAccounts.insert(0, updated);
    }
    _lockedVaultCount = _unlockedAccounts.length;
    _selectedAccountId = updated.id;
    notifyListeners();
    _scheduleAutoSync();
    return updated;
  }

  Future<void> deleteAccount(String accountId) async {
    if (_activeDekBytes == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final hlc = _nextHlc();
    final tombstoneCipher = await CryptoService.encryptString(
      plaintext: jsonEncode(<String, dynamic>{'id': accountId, 'isDeleted': true}),
      key: SecretKey(_activeDekBytes!),
    );
    _db.upsertEncryptedVaultRecord(
      EncryptedVaultRecord(
        id: accountId,
        ciphertext: tombstoneCipher,
        updatedAtMs: now,
        hlc: hlc,
        isDeleted: true,
      ),
    );
    _unlockedAccounts.removeWhere((a) => a.id == accountId);
    _lockedVaultCount = _unlockedAccounts.length;
    if (_selectedAccountId == accountId) _selectedAccountId = null;
    notifyListeners();
    _scheduleAutoSync();
  }

  // --- Google Drive E2EE Auto-Sync & Portable .cjvault Backup ---

  void setAutoSyncEnabled(bool enabled) {
    _autoSyncEnabled = enabled;
    _db.setMeta('auto_sync_enabled', enabled.toString());
    notifyListeners();
    if (enabled && isGoogleConnected) {
      unawaited(syncNow(silent: true));
    }
  }

  void _scheduleAutoSync() {
    if (!_autoSyncEnabled || !isGoogleConnected) return;
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = Timer(const Duration(seconds: 4), () {
      unawaited(syncNow(silent: true));
    });
  }

  Future<String> connectGoogleDrive() async {
    final email = await _syncService.signInInteractive();
    notifyListeners();
    await syncNow(silent: false);
    return email;
  }

  Future<void> disconnectGoogleDrive() async {
    _syncDebounceTimer?.cancel();
    await _syncService.signOut();
    notifyListeners();
  }

  Future<void> syncNow({bool silent = false}) async {
    if (_isSyncing || !isGoogleConnected) return;
    _isSyncing = true;
    if (!silent) _lastSyncError = null;
    notifyListeners();

    try {
      // 1. Pull remote envelope if present
      final remote = await _syncService.pullRemoteEnvelope();
      if (remote != null) {
        await applySyncEnvelope(remote);
      }

      // 2. Build merged envelope and push back to Google Drive appDataFolder
      final merged = buildCurrentEnvelope();
      await _syncService.pushEnvelope(merged);

      final now = DateTime.now().millisecondsSinceEpoch;
      _lastSyncedAtMs = now;
      _lastSyncError = null;
      _db.setMeta('last_synced_ms', now.toString());
    } catch (e) {
      _lastSyncError = e.toString();
      if (!silent) rethrow;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  SyncEnvelope buildCurrentEnvelope() {
    return SyncEnvelope(
      schemaVersion: 1,
      exportedAtMs: DateTime.now().millisecondsSinceEpoch,
      vaultSaltBase64: _db.getMeta('vault_salt'),
      vaultWrappedDek: _db.getMeta('vault_wrapped_dek'),
      vaultVerifier: _db.getMeta('vault_verifier'),
      vaultHeaderHlc: _db.getMeta('vault_header_hlc'),
      folders: _folders,
      notes: _db.loadAllNotes(includeDeleted: true),
      vaultRecords: _db.loadEncryptedVaultRecords(includeDeleted: true),
    );
  }

  Future<int> applySyncEnvelope(SyncEnvelope incoming) async {
    int appliedCount = 0;

    // Merge Vault Key Header (if local has none or remote header HLC is newer)
    if (incoming.vaultSaltBase64 != null &&
        incoming.vaultWrappedDek != null &&
        incoming.vaultVerifier != null) {
      final localHeaderHlc = _db.getMeta('vault_header_hlc') ?? '';
      final remoteHeaderHlc = incoming.vaultHeaderHlc ?? '';
      if (!_isVaultInitialized ||
          (remoteHeaderHlc.isNotEmpty &&
              remoteHeaderHlc.compareTo(localHeaderHlc) > 0)) {
        _db.setMeta('vault_salt', incoming.vaultSaltBase64!);
        _db.setMeta('vault_wrapped_dek', incoming.vaultWrappedDek!);
        _db.setMeta('vault_verifier', incoming.vaultVerifier!);
        if (remoteHeaderHlc.isNotEmpty) {
          _db.setMeta('vault_header_hlc', remoteHeaderHlc);
          _hlc.receive(remoteHeaderHlc);
        }
        _isVaultInitialized = true;
      }
    }

    // Merge folders union
    for (final folder in incoming.folders) {
      if (folder.trim().isNotEmpty && !_folders.contains(folder.trim())) {
        _folders = <String>[..._folders, folder.trim()];
      }
    }
    _db.setMeta('custom_folders', jsonEncode(_folders));

    // Merge Notes item-by-item via HLC
    for (final remoteNote in incoming.notes) {
      _hlc.receive(remoteNote.hlc);
      if (_db.mergeRemoteNote(remoteNote)) {
        appliedCount++;
      }
    }

    // Merge Encrypted Vault Records item-by-item via HLC
    for (final remoteVault in incoming.vaultRecords) {
      _hlc.receive(remoteVault.hlc);
      if (_db.mergeRemoteVaultRecord(remoteVault)) {
        appliedCount++;
      }
    }
    _db.setMeta('last_hlc', _hlc.currentPacked);

    _allNotes = _db.loadAllNotes();
    _lockedVaultCount = _db.countActiveVaultRecords();
    if (_isVaultUnlocked && _activeDekBytes != null) {
      await _loadAndDecryptVaultItems(_activeDekBytes!);
      await _decryptAllLockedNotesInMemory(_activeDekBytes!);
    }
    notifyListeners();
    return appliedCount;
  }

  Uint8List exportPortableBackupBytes() {
    final envelope = buildCurrentEnvelope();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(envelope.toJson());
    return Uint8List.fromList(utf8.encode(jsonStr));
  }

  Future<int> importPortableBackupBytes(Uint8List bytes) async {
    final raw = utf8.decode(bytes);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final envelope = SyncEnvelope.fromJson(map);
    final merged = await applySyncEnvelope(envelope);
    _scheduleAutoSync();
    return merged;
  }

  /// Password & Vault security audit helper for Settings / Vault header.
  ({int weakCount, int reusedCount, int expiringCount}) computeSecuritySummary() {
    if (!_isVaultUnlocked) {
      return (weakCount: 0, reusedCount: 0, expiringCount: 0);
    }
    int weak = 0;
    int expiring = 0;
    final seenPasswords = <String, int>{};

    for (final a in _unlockedAccounts) {
      if (a.password.isNotEmpty) {
        if (CryptoService.scorePassword(a.password) <= 1) weak++;
        seenPasswords[a.password] = (seenPasswords[a.password] ?? 0) + 1;
      }
      if (a.isExpired || a.isExpiringSoon) expiring++;
    }
    final reused = seenPasswords.values.where((c) => c > 1).fold<int>(0, (s, c) => s + c);
    return (weakCount: weak, reusedCount: reused, expiringCount: expiring);
  }
}
