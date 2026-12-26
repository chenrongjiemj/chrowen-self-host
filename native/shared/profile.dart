// SPDX-License-Identifier: AGPL-3.0-only
import 'dart:convert';

// The native client treats @server as a separate rendezvous domain.
// Do not silently remove it, which could target a different device.
bool isSelfHostedPeer(String peer) =>
    peer.trim().isNotEmpty &&
    !peer.contains('@') &&
    !peer.contains('%40') &&
    !peer.contains('＠');

/// The only two inputs are the installer's single line and the setup site's
/// compatible server export. Do not import arbitrary application options.
class SelfHostProfile {
  const SelfHostProfile._(this.ip, this.key);
  final String ip;
  final String key;
  String get host => '$ip:21116';
  String get relay => '$ip:21117';

  Map<String, String> get options => {
        'custom-rendezvous-server': host,
        'relay-server': relay,
        'key': key,
        'api-server': '',
        'allow-insecure-tls-fallback': 'N',
      };

  static bool _ipv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4 ||
        parts.any((p) =>
            !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(p) ||
            int.parse(p) > 255)) {
      return false;
    }
    final first = int.parse(parts.first);
    return first > 0 &&
        first < 224 &&
        first != 127 &&
        !(first == 169 && parts[1] == '254');
  }

  static SelfHostProfile? _validated(String ip, String key) {
    if (!_ipv4(ip) || !RegExp(r'^[A-Za-z0-9+/]{43}=$').hasMatch(key))
      return null;
    final bytes = base64.decode(key);
    if (bytes.length != 32 || base64.encode(bytes) != key) return null;
    return SelfHostProfile._(ip, key);
  }

  static SelfHostProfile? fromOptions(Map<String, dynamic> map) {
    final host = map['custom-rendezvous-server'];
    final key = map['key'];
    if (host is! String || key is! String || (map['api-server'] ?? '') != '')
      return null;
    final result = _validated(host.split(':').first, key);
    if (result == null ||
        result.host != host ||
        result.relay != map['relay-server']) return null;
    return result;
  }

  static SelfHostProfile? parse(String raw) {
    if (raw.isEmpty || raw.length > 512) return null;
    final text = raw.trim();
    try {
      if (text.startsWith('CHROWEN2|')) {
        final fields = text.split('|');
        return fields.length == 3 ? _validated(fields[1], fields[2]) : null;
      }
      final encoded = text.startsWith('config=') ? text.substring(7) : text;
      if (!RegExp(r'^={0,2}[a-zA-Z0-9_-]+$').hasMatch(encoded)) return null;
      final data = base64Url.decode(encoded.split('').reversed.join());
      final decoded = jsonDecode(utf8.decode(data));
      if (decoded is! Map<String, dynamic> ||
          decoded.length != 4 ||
          decoded['api'] != '') return null;
      return fromOptions({
        'custom-rendezvous-server': decoded['host'],
        'relay-server': decoded['relay'],
        'key': decoded['key'],
      });
    } on FormatException {
      return null;
    }
  }
}
