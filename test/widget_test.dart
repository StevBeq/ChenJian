import 'package:chenjian/core/app_strings.dart';
import 'package:chenjian/core/brand_catalog.dart';
import 'package:chenjian/core/crypto_service.dart';
import 'package:chenjian/core/hlc.dart';
import 'package:chenjian/data/local_db.dart';
import 'package:chenjian/models/account_model.dart';
import 'package:chenjian/models/note_model.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Vault AES-256-GCM encryption, unlock, wrong PIN rejection & re-wrap', () async {
    final keys = await CryptoService.createNewVaultKeys('pin-rahasia-1234');

    final wrongUnlock = await CryptoService.unlockVaultWithSecret(
      masterSecret: 'salah-pin',
      saltBase64: keys.saltBase64,
      wrappedDek: keys.wrappedDek,
      verifier: keys.verifier,
    );
    expect(wrongUnlock, isNull);

    final validDek = await CryptoService.unlockVaultWithSecret(
      masterSecret: 'pin-rahasia-1234',
      saltBase64: keys.saltBase64,
      wrappedDek: keys.wrappedDek,
      verifier: keys.verifier,
    );
    expect(validDek, isNotNull);
    expect(validDek, equals(keys.dekBytes));

    const secretPayload = '{"service":"OpenAI","secretKey":"sk-live-xyz"}';
    final cipher = await CryptoService.encryptString(
      plaintext: secretPayload,
      key: SecretKey(validDek!),
    );
    expect(cipher.contains('sk-live-xyz'), isFalse);

    // Re-wrap DEK under new PIN and verify existing ciphertext still decrypts
    final rotated = await CryptoService.rewrapDek(
      dekBytes: validDek,
      newMasterSecret: 'pin-baru-9999',
    );
    final unlockedAfterRotate = await CryptoService.unlockVaultWithSecret(
      masterSecret: 'pin-baru-9999',
      saltBase64: rotated.saltBase64,
      wrappedDek: rotated.wrappedDek,
      verifier: rotated.verifier,
    );
    expect(unlockedAfterRotate, isNotNull);

    final clear = await CryptoService.decryptString(
      packedCiphertext: cipher,
      key: SecretKey(unlockedAfterRotate!),
    );
    expect(clear, equals(secretPayload));
  });

  test('RFC 6238 TOTP 2FA generator & BrandCatalog offline detection', () {
    final totp = TotpService.generate(
      'otpauth://totp/ChenJian:user@gmail.com?secret=JBSWY3DPEHPK3PXP&digits=6&period=30',
      at: DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true),
    );
    expect(totp, isNotNull);
    expect(totp!.rawCode.length, 6);
    expect(totp.remainingSeconds, inInclusiveRange(1, 30));

    expect(BrandCatalog.detect('Google')?.key, 'google');
    expect(BrandCatalog.detect('OpenAI API')?.defaultKind, AccountKind.apiKey);
    expect(BrandCatalog.detect('myBCA')?.defaultKind, AccountKind.finance);
    expect(BrandCatalog.detect('Facebook')?.key, 'facebook');
  });

  test('HLC ordering and SQLite Last-Write-Wins sync merge', () {
    final clockDesktop = HlcClock(nodeId: 'win01');
    final clockMobile = HlcClock(nodeId: 'and01');

    final t1 = clockDesktop.now(physicalNowMs: 1000);
    clockMobile.receive(t1, physicalNowMs: 950);
    final t2 = clockMobile.now(physicalNowMs: 950);
    expect(t2.compareTo(t1) > 0, isTrue);

    final db = LocalDatabase.openInMemory();
    try {
      final n1 = NoteItem(
        id: 'note-1',
        title: 'Versi Awal',
        body: 'Isi lama',
        createdAtMs: 1000,
        updatedAtMs: 1000,
        hlc: t1,
      );
      db.upsertNote(n1);

      final n2Newer = n1.copyWith(title: 'Versi Baru dari HP', hlc: t2);
      expect(db.mergeRemoteNote(n2Newer), isTrue);
      expect(db.getNoteById('note-1')?.title, 'Versi Baru dari HP');

      // Stale packet must be ignored
      expect(db.mergeRemoteNote(n1), isFalse);
      expect(db.getNoteById('note-1')?.title, 'Versi Baru dari HP');
    } finally {
      db.close();
    }
  });

  test('Bilingual AppStrings switches cleanly between Indonesian and English', () {
    const id = AppStrings(isEn: false);
    const en = AppStrings(isEn: true);
    expect(id.navNotes, 'Catatan');
    expect(en.navNotes, 'Notes');
    expect(id.selectedCount(3), '3 dipilih');
    expect(en.selectedCount(3), '3 selected');
  });
}
