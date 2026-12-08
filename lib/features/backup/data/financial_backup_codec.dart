import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupFormatException implements Exception {
  final String message;

  const BackupFormatException(this.message);

  @override
  String toString() => message;
}

class BackupPasswordException implements Exception {
  const BackupPasswordException();

  @override
  String toString() => 'Password backup salah atau file telah berubah.';
}

class FinancialBackupCodec {
  static const String formatName = 'temansly-financial-backup';
  static const int formatVersion = 1;
  static const int pbkdf2Iterations = 310000;
  static const int maxArchiveBytes = 20 * 1024 * 1024;
  static const int _minPbkdf2Iterations = 100000;
  static const int _maxPbkdf2Iterations = 1000000;

  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: pbkdf2Iterations,
    bits: 256,
  );
  static final _cipher = AesGcm.with256bits();
  static final _secureRandom = SecureRandom.fast;

  const FinancialBackupCodec();

  Future<Uint8List> encrypt(
    Map<String, dynamic> payload, {
    required String password,
  }) async {
    _validatePassword(password);
    final clearBytes = utf8.encode(jsonEncode(payload));
    if (clearBytes.length > maxArchiveBytes) {
      throw const BackupFormatException('Ukuran backup melebihi batas.');
    }

    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _deriveKey(password, salt, pbkdf2Iterations);
    final secretBox = await _cipher.encrypt(
      clearBytes,
      secretKey: key,
      nonce: nonce,
    );

    final envelope = <String, dynamic>{
      'format': formatName,
      'version': formatVersion,
      'kdf': {
        'name': 'pbkdf2-hmac-sha256',
        'iterations': pbkdf2Iterations,
        'salt': base64Encode(salt),
      },
      'cipher': {
        'name': 'aes-256-gcm',
        'nonce': base64Encode(nonce),
        'mac': base64Encode(secretBox.mac.bytes),
      },
      'ciphertext': base64Encode(secretBox.cipherText),
    };
    final archive = Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
    if (archive.length > maxArchiveBytes) {
      throw const BackupFormatException('Ukuran backup melebihi batas.');
    }
    return archive;
  }

  Future<Map<String, dynamic>> decrypt(
    List<int> archive, {
    required String password,
  }) async {
    _validatePassword(password);
    if (archive.isEmpty || archive.length > maxArchiveBytes) {
      throw const BackupFormatException(
        'Ukuran atau isi file backup tidak valid.',
      );
    }

    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(utf8.decode(archive));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Archive root must be an object.');
      }
      envelope = decoded;
    } catch (_) {
      throw const BackupFormatException('Format file backup tidak valid.');
    }

    if (envelope['format'] != formatName ||
        envelope['version'] != formatVersion) {
      throw const BackupFormatException(
        'Format atau versi backup tidak didukung.',
      );
    }

    try {
      final kdfData = envelope['kdf'] as Map<String, dynamic>;
      final cipherData = envelope['cipher'] as Map<String, dynamic>;
      if (kdfData['name'] != 'pbkdf2-hmac-sha256' ||
          cipherData['name'] != 'aes-256-gcm') {
        throw const BackupFormatException('Algoritma backup tidak didukung.');
      }

      final iterations = kdfData['iterations'] as int;
      if (iterations < _minPbkdf2Iterations ||
          iterations > _maxPbkdf2Iterations) {
        throw const BackupFormatException(
          'Parameter enkripsi backup tidak valid.',
        );
      }

      final salt = base64Decode(kdfData['salt'] as String);
      final nonce = base64Decode(cipherData['nonce'] as String);
      final mac = Mac(base64Decode(cipherData['mac'] as String));
      final ciphertext = base64Decode(envelope['ciphertext'] as String);
      if (salt.length < 16 || nonce.length != 12 || mac.bytes.length != 16) {
        throw const BackupFormatException(
          'Parameter enkripsi backup tidak valid.',
        );
      }

      final key = await _deriveKey(password, salt, iterations);
      final clearBytes = await _cipher.decrypt(
        SecretBox(ciphertext, nonce: nonce, mac: mac),
        secretKey: key,
      );
      final payload = jsonDecode(utf8.decode(clearBytes));
      if (payload is! Map<String, dynamic>) {
        throw const BackupFormatException('Data backup tidak valid.');
      }
      return payload;
    } on BackupFormatException {
      rethrow;
    } catch (_) {
      throw const BackupPasswordException();
    }
  }

  Future<SecretKey> _deriveKey(
    String password,
    List<int> salt,
    int iterations,
  ) {
    if (iterations == pbkdf2Iterations) {
      return _kdf.deriveKey(
        secretKey: SecretKey(utf8.encode(password)),
        nonce: salt,
      );
    }
    return Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  }

  List<int> _randomBytes(int length) => List<int>.generate(
    length,
    (_) => _secureRandom.nextInt(256),
    growable: false,
  );

  void _validatePassword(String password) {
    if (password.length < 8) {
      throw const BackupFormatException(
        'Password backup minimal harus 8 karakter.',
      );
    }
  }
}
