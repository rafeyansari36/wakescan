import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Lightweight obfuscation for stored scan codes.
/// NOT cryptographically strong — pairs with secure storage to deter trivial
/// inspection of the local Hive box.
class CodeObfuscator {
  CodeObfuscator._();

  static const String _salt = 'wakescan-pro-v1';

  static String obfuscate(String raw) {
    final List<int> bytes = utf8.encode(raw);
    final List<int> xored = <int>[
      for (int i = 0; i < bytes.length; i++) bytes[i] ^ _salt.codeUnitAt(i % _salt.length),
    ];
    return base64Url.encode(xored);
  }

  static String deobfuscate(String value) {
    final List<int> bytes = base64Url.decode(value);
    final List<int> xored = <int>[
      for (int i = 0; i < bytes.length; i++) bytes[i] ^ _salt.codeUnitAt(i % _salt.length),
    ];
    return utf8.decode(xored);
  }

  /// Used for constant-time comparison and for logs (never logs the raw code).
  static String fingerprint(String raw) {
    final Digest d = sha256.convert(utf8.encode('$_salt:$raw'));
    return d.toString().substring(0, 12);
  }

  static bool matches(String stored, String scanned) {
    if (stored.length != scanned.length) return false;
    int diff = 0;
    for (int i = 0; i < stored.length; i++) {
      diff |= stored.codeUnitAt(i) ^ scanned.codeUnitAt(i);
    }
    return diff == 0;
  }
}
