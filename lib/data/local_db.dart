import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../models/account_model.dart';
import '../models/note_model.dart';

/// Embedded SQLite Local-First Database (WAL mode) shared across Android & Windows.
class LocalDatabase {
  LocalDatabase._(this._db);

  final Database _db;

  static Future<LocalDatabase> open({String? overridePath}) async {
    final String dbPath;
    if (overridePath != null) {
      dbPath = overridePath;
    } else {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      dbPath = p.join(dir.path, 'chenjian_store.sqlite');
    }
    final db = sqlite3.open(dbPath);
    final instance = LocalDatabase._(db);
    instance._migrate();
    return instance;
  }

  static LocalDatabase openInMemory() {
    final db = sqlite3.openInMemory();
    final instance = LocalDatabase._(db);
    instance._migrate();
    return instance;
  }

  void _migrate() {
    _db.execute('PRAGMA journal_mode = WAL;');
    _db.execute('PRAGMA synchronous = NORMAL;');
    _db.execute('PRAGMA foreign_keys = ON;');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS kv_meta (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id TEXT PRIMARY KEY NOT NULL,
        payload_json TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        hlc TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      );
    ''');
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_updated ON notes(updated_at_ms DESC);',
    );
    _db.execute('CREATE INDEX IF NOT EXISTS idx_notes_hlc ON notes(hlc);');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS vault_accounts (
        id TEXT PRIMARY KEY NOT NULL,
        ciphertext TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        hlc TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      );
    ''');
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_vault_updated ON vault_accounts(updated_at_ms DESC);',
    );
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_vault_hlc ON vault_accounts(hlc);',
    );
  }

  String? getMeta(String key) {
    final rs = _db.select('SELECT value FROM kv_meta WHERE key = ?;', <Object?>[key]);
    if (rs.isEmpty) return null;
    return rs.first['value'] as String?;
  }

  void setMeta(String key, String value) {
    _db.execute(
      '''
      INSERT INTO kv_meta(key, value) VALUES(?, ?)
      ON CONFLICT(key) DO UPDATE SET value = excluded.value;
      ''',
      <Object?>[key, value],
    );
  }

  void deleteMeta(String key) {
    _db.execute('DELETE FROM kv_meta WHERE key = ?;', <Object?>[key]);
  }

  List<NoteItem> loadAllNotes({bool includeDeleted = false}) {
    final sql = includeDeleted
        ? 'SELECT payload_json FROM notes ORDER BY updated_at_ms DESC;'
        : 'SELECT payload_json FROM notes WHERE is_deleted = 0 ORDER BY updated_at_ms DESC;';
    final rs = _db.select(sql);
    return rs.map((row) {
      final map = jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
      return NoteItem.fromJson(map);
    }).toList();
  }

  NoteItem? getNoteById(String id) {
    final rs = _db.select(
      'SELECT payload_json FROM notes WHERE id = ?;',
      <Object?>[id],
    );
    if (rs.isEmpty) return null;
    final map =
        jsonDecode(rs.first['payload_json'] as String) as Map<String, dynamic>;
    return NoteItem.fromJson(map);
  }

  void upsertNote(NoteItem note) {
    _db.execute(
      '''
      INSERT INTO notes(id, payload_json, updated_at_ms, hlc, is_deleted)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        payload_json = excluded.payload_json,
        updated_at_ms = excluded.updated_at_ms,
        hlc = excluded.hlc,
        is_deleted = excluded.is_deleted;
      ''',
      <Object?>[
        note.id,
        note.toJsonString(),
        note.updatedAtMs,
        note.hlc,
        note.isDeleted ? 1 : 0,
      ],
    );
  }

  /// Merges an incoming note using HLC Last-Write-Wins per item.
  /// Returns true if the remote version was newer and applied.
  bool mergeRemoteNote(NoteItem remote) {
    final existing = getNoteById(remote.id);
    if (existing != null && existing.hlc.compareTo(remote.hlc) >= 0) {
      return false;
    }
    upsertNote(remote);
    return true;
  }

  List<EncryptedVaultRecord> loadEncryptedVaultRecords({
    bool includeDeleted = false,
  }) {
    final sql = includeDeleted
        ? 'SELECT id, ciphertext, updated_at_ms, hlc, is_deleted FROM vault_accounts ORDER BY updated_at_ms DESC;'
        : 'SELECT id, ciphertext, updated_at_ms, hlc, is_deleted FROM vault_accounts WHERE is_deleted = 0 ORDER BY updated_at_ms DESC;';
    final rs = _db.select(sql);
    return rs.map((row) {
      return EncryptedVaultRecord(
        id: row['id'] as String,
        ciphertext: row['ciphertext'] as String,
        updatedAtMs: row['updated_at_ms'] as int,
        hlc: row['hlc'] as String,
        isDeleted: (row['is_deleted'] as int) != 0,
      );
    }).toList();
  }

  EncryptedVaultRecord? getEncryptedVaultRecordById(String id) {
    final rs = _db.select(
      'SELECT id, ciphertext, updated_at_ms, hlc, is_deleted FROM vault_accounts WHERE id = ?;',
      <Object?>[id],
    );
    if (rs.isEmpty) return null;
    final row = rs.first;
    return EncryptedVaultRecord(
      id: row['id'] as String,
      ciphertext: row['ciphertext'] as String,
      updatedAtMs: row['updated_at_ms'] as int,
      hlc: row['hlc'] as String,
      isDeleted: (row['is_deleted'] as int) != 0,
    );
  }

  void upsertEncryptedVaultRecord(EncryptedVaultRecord record) {
    _db.execute(
      '''
      INSERT INTO vault_accounts(id, ciphertext, updated_at_ms, hlc, is_deleted)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        ciphertext = excluded.ciphertext,
        updated_at_ms = excluded.updated_at_ms,
        hlc = excluded.hlc,
        is_deleted = excluded.is_deleted;
      ''',
      <Object?>[
        record.id,
        record.ciphertext,
        record.updatedAtMs,
        record.hlc,
        record.isDeleted ? 1 : 0,
      ],
    );
  }

  bool mergeRemoteVaultRecord(EncryptedVaultRecord remote) {
    final existing = getEncryptedVaultRecordById(remote.id);
    if (existing != null && existing.hlc.compareTo(remote.hlc) >= 0) {
      return false;
    }
    upsertEncryptedVaultRecord(remote);
    return true;
  }

  int countActiveVaultRecords() {
    final rs = _db.select(
      'SELECT COUNT(*) AS cnt FROM vault_accounts WHERE is_deleted = 0;',
    );
    return (rs.first['cnt'] as int?) ?? 0;
  }

  void close() {
    _db.close();
  }
}
