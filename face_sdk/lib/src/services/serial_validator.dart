import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Validasi & penyimpanan serial number Face SDK.
///
/// Serial number tidak disimpan polos di kode: yang disimpan hanya hash SHA-256-nya.
/// Untuk menambah pelanggan/serial baru, tambahkan hash-nya ke [_validHashes]
/// (hash dari serial huruf besar tanpa spasi).
///
/// CATATAN: ini validasi offline sederhana. Untuk keamanan lebih kuat gunakan
/// verifikasi ke server atau tanda tangan digital.
class SerialValidator {
  static const _prefsKey = 'face_sdk_serial_number';

  static const Set<String> _validHashes = {
    'f887bc47af3d1bb98928706cd285ff2b1460a2ef28b495ea20cb732df9d657a6',
  };

  static String normalize(String s) => s.trim().toUpperCase();

  static String _hash(String s) =>
      sha256.convert(utf8.encode(normalize(s))).toString();

  static bool isValid(String serial) =>
      serial.trim().isNotEmpty && _validHashes.contains(_hash(serial));

  /// true bila [a] dan [b] serial yang sama (tanpa memperhatikan huruf besar/kecil & spasi di tepi).
  static bool same(String a, String b) => normalize(a) == normalize(b);

  /// true bila serial yang pernah dimasukkan pengguna di perangkat ini valid
  /// dan sama dengan serial di kode ([configSerial]).
  static Future<bool> isActivatedOnDevice(String configSerial) async {
    final saved = (await SharedPreferences.getInstance()).getString(_prefsKey);
    return saved != null && isValid(saved) && same(saved, configSerial);
  }

  static Future<void> save(String serial) async {
    await (await SharedPreferences.getInstance()).setString(
      _prefsKey,
      normalize(serial),
    );
  }

  static Future<void> clear() async {
    await (await SharedPreferences.getInstance()).remove(_prefsKey);
  }
}
