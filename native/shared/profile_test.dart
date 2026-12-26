// SPDX-License-Identifier: AGPL-3.0-only
// dart profile_test.dart
import 'dart:convert';
import 'profile.dart';

void main() {
  for (final peer in [
    '123 456 789',
    '123456/r',
    '192.168.1.19',
    'home-pc',
    '[fd00::1]:21118'
  ]) {
    if (!isSelfHostedPeer(peer)) throw StateError('Local ID refused');
  }
  for (final peer in [
    '',
    '  ',
    '123@public',
    '123/r@public',
    '123 @ public',
    '123@host?key=example',
    '123%40public',
    '123＠public'
  ]) {
    if (isSelfHostedPeer(peer))
      throw StateError('Invalid or cross-server ID allowed');
  }
  const ip = '203.0.113.10';
  final key = base64.encode(List.generate(32, (i) => i));
  final data = {
    'host': '$ip:21116',
    'relay': '$ip:21117',
    'api': '',
    'key': key
  };
  final line = 'CHROWEN2|$ip|$key';
  String encode(Map<String, String> map) =>
      base64Url.encode(utf8.encode(jsonEncode(map))).split('').reversed.join();
  for (final text in [
    line,
    '  $line\r\n',
    encode(data),
    'config=${encode(data)}'
  ]) {
    final result = SelfHostProfile.parse(text);
    if (result == null ||
        result.ip != ip ||
        result.key != key ||
        result.host != data['host'] ||
        result.relay != data['relay'] ||
        SelfHostProfile.fromOptions(result.options)?.ip != ip) {
      throw StateError('Valid profile refused');
    }
  }
  for (final text in [
    '',
    'CHROWEN2',
    '$line|extra',
    '$line\n$line',
    '$line!',
    'config=!',
    'config=Q',
    'CHROWEN2|$ip|${base64.encode(List.filled(64, 0))}',
    for (final bad in [
      '127.0.0.1',
      '224.1.0.1',
      '169.254.0.1',
      '00.2.3.4',
      '01.2.3.4',
      '::1',
      'a.b.c.d',
      '0.1.2.3',
      '255.255.255.255',
      '256.0.0.1',
      '11.2.3.4:21116'
    ])
      'CHROWEN2|$bad|$key',
    encode({...data, 'relay': '203.0.113.11:21117'}),
    encode({...data, 'host': '$ip:21117'}),
    encode({...data, 'api': 'https://example.org'}),
    encode({...data, 'extra': 'yes'}),
  ]) {
    if (SelfHostProfile.parse(text) != null)
      throw StateError('Invalid profile accepted');
  }
  print('Server profile tests passed');
}
