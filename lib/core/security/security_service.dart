import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../errors/app_failure.dart';
import '../logging/app_logger.dart';

/// Handles platform-secure storage, optional biometric app lock, PIN hashing,
/// and genuine AES-256-GCM + PBKDF2-HMAC-SHA256 encrypted versioned backups.
class SecurityService {
  SecurityService({
    FlutterSecureStorage? secureStorage,
    LocalAuthentication? localAuth,
    required this.logger,
  }) : _storage = secureStorage ?? const FlutterSecureStorage(),
       _localAuth = localAuth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;
  final AppLogger logger;

  static const _pinHashKey = 'sm_app_lock_pin_hash';
  static const _pinSaltKey = 'sm_app_lock_pin_salt';
  static const _lockEnabledKey = 'sm_app_lock_enabled';
  static const _biometricEnabledKey = 'sm_app_lock_bio_enabled';
  static final _aesGcm = AesGcm.with256bits();
  static final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 100000,
    bits: 256,
  );

  Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => rng.nextInt(256)),
    );
  }

  Future<bool> isLockEnabled() async {
    try {
      return (await _storage.read(key: _lockEnabledKey)) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBiometricEnabled() async {
    try {
      return (await _storage.read(key: _biometricEnabledKey)) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasPinSet() async {
    try {
      final hash = await _storage.read(key: _pinHashKey);
      return hash != null && hash.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> canUseBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<Result<void>> setPin(String pin) async {
    if (pin.length < 4 || pin.length > 8 || int.tryParse(pin) == null) {
      return const FailureResult(
        ValidationFailure('PIN must be 4 to 8 digits.'),
      );
    }
    try {
      final salt = _randomBytes(16);
      final derived = await _deriveHash(pin, salt);
      await _storage.write(key: _pinSaltKey, value: base64Encode(salt));
      await _storage.write(key: _pinHashKey, value: base64Encode(derived));
      await _storage.write(key: _lockEnabledKey, value: 'true');
      return const Success(null);
    } catch (e) {
      logger.error(
        'security',
        'Failed to store PIN in secure storage',
        cause: e,
      );
      return FailureResult(
        SecurityFailure('Could not enable PIN lock.', cause: e),
      );
    }
  }

  Future<bool> verifyPin(String pin) async {
    try {
      final saltB64 = await _storage.read(key: _pinSaltKey);
      final expectedB64 = await _storage.read(key: _pinHashKey);
      if (saltB64 == null || expectedB64 == null) return false;
      final derived = await _deriveHash(pin, base64Decode(saltB64));
      final actualB64 = base64Encode(derived);
      return _constantTimeEquals(actualB64, expectedB64);
    } catch (e) {
      logger.error('security', 'PIN verification error', cause: e);
      return false;
    }
  }

  Future<Result<void>> setBiometricEnabled(bool enabled) async {
    try {
      await _storage.write(
        key: _biometricEnabledKey,
        value: enabled ? 'true' : 'false',
      );
      return const Success(null);
    } catch (e) {
      return FailureResult(
        SecurityFailure('Could not update biometric preference.', cause: e),
      );
    }
  }

  Future<Result<void>> disableLock() async {
    try {
      await _storage.delete(key: _pinHashKey);
      await _storage.delete(key: _pinSaltKey);
      await _storage.write(key: _lockEnabledKey, value: 'false');
      await _storage.write(key: _biometricEnabledKey, value: 'false');
      return const Success(null);
    } catch (e) {
      return FailureResult(
        SecurityFailure('Could not disable app lock.', cause: e),
      );
    }
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock Smart Money to view your financial records.',
        biometricOnly: false,
      );
    } catch (e) {
      logger.warning(
        'security',
        'Biometric authentication failed or cancelled.',
      );
      return false;
    }
  }

  Future<List<int>> _deriveHash(String secret, List<int> salt) async {
    final key = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Encrypts a raw JSON database payload with AES-256-GCM + PBKDF2-HMAC-SHA256
  /// and includes a SHA-256 integrity checksum of the plaintext payload.
  Future<Result<(String envelopeJson, String checksumSha256)>> encryptBackup({
    required Map<String, dynamic> payload,
    required String passphrase,
  }) async {
    if (passphrase.trim().length < 6) {
      return const FailureResult(
        ValidationFailure('Backup passphrase must be at least 6 characters.'),
      );
    }
    try {
      final plaintext = utf8.encode(jsonEncode(payload));
      final checksum = sha256.convert(plaintext).toString();
      final salt = _randomBytes(16);
      final nonce = _randomBytes(12);
      final secretKey = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );
      final box = await _aesGcm.encrypt(
        plaintext,
        secretKey: secretKey,
        nonce: nonce,
      );
      final envelope = {
        'format': 'smart_money_encrypted_backup',
        'version': 1,
        'kdf': 'PBKDF2-HMAC-SHA256',
        'iterations': 100000,
        'cipher': 'AES-256-GCM',
        'checksumSha256': checksum,
        'salt': base64Encode(salt),
        'nonce': base64Encode(nonce),
        'mac': base64Encode(box.mac.bytes),
        'ciphertext': base64Encode(box.cipherText),
      };
      return Success((jsonEncode(envelope), checksum));
    } catch (e) {
      logger.error('backup', 'Encryption failed', cause: e);
      return FailureResult(
        SecurityFailure('Could not encrypt backup file.', cause: e),
      );
    }
  }

  /// Decrypts and verifies integrity (GCM MAC + SHA-256 checksum) of an encrypted backup.
  Future<Result<(Map<String, dynamic> payload, String checksumSha256)>>
  decryptBackup({
    required String envelopeJson,
    required String passphrase,
  }) async {
    if (passphrase.isEmpty) {
      return const FailureResult(
        ValidationFailure('Enter the backup passphrase.'),
      );
    }
    try {
      final envelope = jsonDecode(envelopeJson);
      if (envelope is! Map ||
          envelope['format'] != 'smart_money_encrypted_backup') {
        return const FailureResult(
          CorruptionFailure(
            'File is not a valid Smart Money encrypted backup.',
          ),
        );
      }
      final salt = base64Decode(envelope['salt'] as String);
      final nonce = base64Decode(envelope['nonce'] as String);
      final mac = Mac(base64Decode(envelope['mac'] as String));
      final cipherText = base64Decode(envelope['ciphertext'] as String);
      final expectedChecksum = envelope['checksumSha256'] as String;

      final secretKey = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );
      final clearBytes = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: secretKey,
      );
      final actualChecksum = sha256.convert(clearBytes).toString();
      if (!_constantTimeEquals(actualChecksum, expectedChecksum)) {
        return const FailureResult(
          CorruptionFailure(
            'Backup checksum verification failed. File may be corrupted.',
          ),
        );
      }
      final decoded = jsonDecode(utf8.decode(clearBytes));
      if (decoded is! Map<String, dynamic>) {
        return const FailureResult(
          CorruptionFailure('Decrypted backup payload is malformed.'),
        );
      }
      return Success((decoded, actualChecksum));
    } on SecretBoxAuthenticationError {
      return const FailureResult(
        SecurityFailure(
          'Incorrect passphrase or backup file has been tampered with.',
        ),
      );
    } catch (e) {
      return FailureResult(
        CorruptionFailure('Could not read or decrypt backup file.', cause: e),
      );
    }
  }
}
