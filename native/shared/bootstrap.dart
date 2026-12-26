// SPDX-License-Identifier: AGPL-3.0-only
import 'dart:convert';
import '../generated_bridge.dart' show Rustdesk;
import 'profile.dart';

const _offline = {
  'custom-rendezvous-server': '127.0.0.1:21116',
  'relay-server': '127.0.0.1:21117',
  'api-server': '',
  'key': '',
  'allow-insecure-tls-fallback': 'N',
};

Map<String, String> decodeOptions(String json) =>
    Map<String, String>.from(jsonDecode(json) as Map);

Future<void> _write(Rustdesk native, Map<String, String> existing,
    Map<String, String> desired) async {
  bool matches(Map<String, String> actual) =>
      desired.entries.every((e) => (actual[e.key] ?? '') == e.value);
  if (matches(existing)) return;
  await native.mainSetOptions(json: jsonEncode({...existing, ...desired}));
  if (!matches(decodeOptions(await native.mainGetOptions()))) {
    throw StateError('Could not save the server profile');
  }
}

// 1.5.3 exports this directory setter on both mobile platforms. Set APP_DIR
// before the first Config2 read. Never let an unconfigured phone fall back to
// the upstream public servers when mainInit starts its initial probe.
Future<void> prepareAndroid(Rustdesk native, String appDir) async {
  if (appDir.isEmpty) throw StateError('Missing app directory');
  native.mainGetDataDirIos(appDir: appDir);
  final existing = decodeOptions(await native.mainGetOptions());
  await _write(native, existing,
      SelfHostProfile.fromOptions(existing)?.options ?? _offline);
}

Future<void> applyServer(
    Rustdesk native, SelfHostProfile profile, bool android) async {
  final existing = decodeOptions(await native.mainGetOptions());
  await _write(native, existing, profile.options);
  if (android) {
    // The mobile single-key API triggers the rendezvous and NAT probes.
    await native.mainSetOption(
        key: 'custom-rendezvous-server', value: profile.host);
  }
}
