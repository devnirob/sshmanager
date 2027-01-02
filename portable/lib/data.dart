import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:dartssh2/dartssh2.dart';
import 'package:ffi/ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _native =
    DynamicLibrary.open(
      Platform.isWindows
          ? '${File(Platform.resolvedExecutable).parent.path}\\sshcore.dll'
          : 'libsshcore.so',
    ).lookupFunction<
      Int32 Function(Pointer<Utf8>, UintPtr, Int32),
      int Function(Pointer<Utf8>, int, int)
    >('ssh_allowed');

bool allowed(String value, int kind) {
  final bytes = value.toNativeUtf8();
  try {
    return _native(bytes, utf8.encode(value).length, kind) == 1;
  } finally {
    malloc.free(bytes);
  }
}

class Server {
  final String name, host, user, tags, notes, path;
  final int port;
  final bool star;
  const Server(
    this.name,
    this.host,
    this.user,
    this.port,
    this.tags,
    this.notes,
    this.star,
    this.path,
  );
  bool get production => tags
      .toLowerCase()
      .split(RegExp(r'[,;\s]+'))
      .any((t) => t == 'production' || t == 'prod');
  String get address => '$user@${host.contains(':') ? '[$host]' : host}:$port';
  String get pinKey => 'host:${host.toLowerCase()}:$port';
  bool matches(String query) {
    final haystack = '$name $address $tags $notes'.toLowerCase();
    return query.toLowerCase().split(RegExp(r'\s+')).every(haystack.contains);
  }

  String encode() =>
      jsonEncode([name, host, user, port, tags, notes, star, path]);
  factory Server.decode(String raw) {
    final a = jsonDecode(raw) as List;
    return Server(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7]);
  }
}

class Library {
  final SharedPreferences prefs;
  Library(this.prefs);
  List<Server> load() =>
      (prefs.getStringList('servers') ?? []).map(Server.decode).toList();
  Future<void> save(List<Server> profiles) async {
    if (!await prefs.setStringList(
      'servers',
      profiles.map((s) => s.encode()).toList(),
    )) {
      throw Exception('Could not save servers');
    }
  }

  Future<bool> verify(
    Server server,
    String fingerprint,
    Future<bool> Function() ask,
  ) async {
    final previous = prefs.getString(server.pinKey);
    if (previous != null) {
      if (previous != fingerprint) {
        throw Exception('Server key changed. Connection blocked.');
      }
      return true;
    }
    if (!await ask()) return false;
    final now = prefs.getString(server.pinKey);
    if (now != null) return now == fingerprint;
    return prefs.setString(server.pinKey, fingerprint);
  }

  Future<SSHClient> connect(
    Server server,
    String secret,
    String? pem,
    Future<bool> Function(String) trust, {
    void Function()? passwordSent,
  }) async {
    final keys = pem == null
        ? null
        : SSHKeyPair.fromPem(pem, secret.isEmpty ? null : secret);
    final socket = await SSHSocket.connect(
      server.host,
      server.port,
      timeout: const Duration(seconds: 15),
    );
    SSHClient? client;
    try {
      var provided = false;
      client = SSHClient(
        socket,
        username: server.user,
        identities: keys,
        onPasswordRequest: keys != null
            ? null
            : () {
                if (provided) return null;
                provided = true;
                passwordSent?.call();
                return secret;
              },
        onVerifyHostKey: (type, bytes) {
          final fingerprint = utf8.decode(bytes);
          return verify(
            server,
            fingerprint,
            () => trust('$type\n$fingerprint'),
          );
        },
      );
      await client.authenticated.timeout(const Duration(minutes: 2));
      return client;
    } catch (_) {
      client?.close();
      socket.destroy();
      rethrow;
    }
  }
}

/// Accept a single endpoint only. Never treat a password as a username.
({String host, String user, int port})? parseAddress(String value) {
  final match = RegExp(
    r'^(?:ssh://)?([^@/:\s?#]+)@(?:\[([0-9a-fA-F:]+)\]|([\w.-]+))(?::([0-9]{1,5}))?$',
  ).firstMatch(value.trim());
  if (match == null) return null;
  final port = int.parse(match[4] ?? '22');
  if (port < 1 || port > 65535) return null;
  if (match[2] != null &&
      InternetAddress.tryParse(match[2]!)?.type != InternetAddressType.IPv6) {
    return null;
  }
  return (host: match[2] ?? match[3]!, user: match[1]!, port: port);
}
