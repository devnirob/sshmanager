import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'data.dart';

typedef LoginResult = ({String secret, String? pem, bool remember});

class Passwords {
  const Passwords(this.library);
  final Library library;
  static const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  static String id(Server server) {
    final account = jsonEncode([
      server.user,
      server.host.toLowerCase(),
      server.port,
    ]);
    return 'ssh_${sha256.convert(utf8.encode(account))}';
  }

  Future<String?> read(Server server) async {
    final pin = library.prefs.getString(server.pinKey);
    if (pin == null) return null;
    final value = await storage.read(key: id(server));
    if (value == null) return null;
    final entry = jsonDecode(value) as Map<String, dynamic>;
    return entry['fingerprint'] == pin ? entry['password'] as String : null;
  }

  Future<void> forget(Server server) => storage.delete(key: id(server));

  Future<void> afterLogin(
    Server server,
    LoginResult login,
    String? previous,
  ) async {
    if (login.pem != null) return;
    if (!login.remember || login.secret.isEmpty) {
      if (previous != null) await forget(server);
      return;
    }
    final pin = library.prefs.getString(server.pinKey);
    if (pin == null) throw StateError('Missing trusted host key');
    if (previous != login.secret) {
      await storage.write(
        key: id(server),
        value: jsonEncode({'fingerprint': pin, 'password': login.secret}),
      );
    }
  }
}
