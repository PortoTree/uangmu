import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/backup/data/financial_backup_codec.dart';

void main() {
  const codec = FinancialBackupCodec();

  group('FinancialBackupCodec', () {
    test(
      'round trips a financial payload without exposing plaintext',
      () async {
        final payload = <String, dynamic>{
          'wallets': [
            {'id': 'wallet-1', 'name': 'Dompet Rahasia', 'balance': 825000},
          ],
          'transactions': [
            {'id': 'tx-1', 'notes': 'belanja privat', 'amount': 25000},
          ],
        };

        final archive = await codec.encrypt(
          payload,
          password: 'backup-pass-2026',
        );
        final archiveText = utf8.decode(archive);

        expect(archiveText, contains('temansly-financial-backup'));
        expect(archiveText, isNot(contains('Dompet Rahasia')));
        expect(archiveText, isNot(contains('belanja privat')));
        expect(
          await codec.decrypt(archive, password: 'backup-pass-2026'),
          payload,
        );
      },
    );

    test('rejects a wrong password and modified ciphertext', () async {
      final archive = await codec.encrypt({
        'wallets': <Object>[],
      }, password: 'backup-pass-2026');

      await expectLater(
        codec.decrypt(archive, password: 'another-password'),
        throwsA(isA<BackupPasswordException>()),
      );

      final envelope = jsonDecode(utf8.decode(archive)) as Map<String, dynamic>;
      final encodedCiphertext = envelope['ciphertext'] as String;
      final ciphertext = base64Decode(encodedCiphertext);
      ciphertext[0] ^= 0x01;
      envelope['ciphertext'] = base64Encode(ciphertext);
      await expectLater(
        codec.decrypt(
          utf8.encode(jsonEncode(envelope)),
          password: 'backup-pass-2026',
        ),
        throwsA(isA<BackupPasswordException>()),
      );
    });

    test('rejects malformed or unsupported archive versions', () async {
      await expectLater(
        codec.decrypt(
          utf8.encode('{"format":"unknown"}'),
          password: 'backup-pass-2026',
        ),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });
}
