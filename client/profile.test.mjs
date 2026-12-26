// SPDX-License-Identifier: AGPL-3.0-only
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { isServerIp, parseProfile, prepareWindowsCopy, windowsClient } from './profile.js'

const ip = '203.0.113.10'
// Deterministic 32-byte fixture, not a deployment credential.
const key = Buffer.from(Array.from({ length: 32 }, (_, i) => i)).toString('base64')
const line = 'CHROWEN2|' + ip + '|' + key

test('accepts ordinary IPv4 addresses, including a LAN address', () => {
  for (const value of [ip, '10.0.0.1', '192.168.0.1', '172.16.0.1', '223.255.255.254']) {
    assert.equal(isServerIp(value), true)
  }
  for (const value of [null, 123, '', '01.2.3.4', 'ip', '1.2.3', '127.1.2.3',
    '0.1.1.1', '192.168.0.256', '169.254.1.1', '224.9.9.9', '255.255.255.255',
    '192.168.0.1:21116', '10.0.0.1\n', '10.0.0.1 ', '10.0.0.1.x', ' 1.2.3.4', '1.2.3.4;']) {
    assert.equal(isServerIp(value), false)
  }
})

test('matches the RustDesk 1.5.3 Dart ServerConfig.encode fixture', () => {
  const parsed = parseProfile(' \n' + line + '\r\n', ip)
  assert.equal(parsed.config, '9JSP4gGSkdHeHF2aCdEWZJlRV1EaFJVQ4R0TwEERM9WUDl0YnJkRRdXQDVUQBJiOikXZrJCLiIiOikGchJCLicTMxEjM6ATMuMTMx4CMuMDMyIiOikXYsVmciwiI2ETMxIjOwEjLzETMuAjLzAjMiojI0N3boJye')
  assert.equal(parsed.ip, ip)
  assert.equal(parsed.key, key)
  assert.equal(parsed.host, ip + ':21116')
  assert.equal(parsed.relay, ip + ':21117')
  assert.equal(parsed.qrText, 'config=' + parsed.config)
  assert.equal(parsed.windowsFilename, 'rustdesk--' + parsed.config + '.exe')
  assert.ok(Object.isFrozen(parsed))
})

test('clipboard, mobile QR and Windows filename decode with all three padding lengths', () => {
  const padding = new Set()
  const nonAlphanumericKey = Buffer.from([251, ...Array(31).fill(255)]).toString('base64')
  for (const address of [ip, '1.1.1.1', '10.1.1.1', '223.255.255.254']) {
    const parsed = parseProfile(['CHROWEN2', address, nonAlphanumericKey].join('|'))
    assert.match(parsed.windowsFilename, /^rustdesk--={0,2}[A-Za-z0-9_-]+\.exe$/)
    assert.ok(parsed.windowsFilename.length < 255)
    padding.add(parsed.config.match(/^=*/)[0].length)
    for (const source of [parsed.config, parsed.qrText.slice(7), parsed.windowsFilename.slice(0, -4).split('--')[1]]) {
      const decoded = JSON.parse(Buffer.from([...source].reverse().join(''), 'base64url').toString())
      assert.deepEqual(decoded, {
        host: address + ':21116', relay: address + ':21117', api: '', key: nonAlphanumericKey,
      })
    }
  }
  assert.equal(padding.size, 3)
})

test('rejects server mixups, extra fields, noncanonical Base64 and pasted private keys', () => {
  assert.throws(() => parseProfile(line, '203.0.113.11'), /不一致/)
  const privateSize = Buffer.alloc(64).toString('base64')
  for (const bad of [null, '', line + '\n' + line, line + '|', line.toLowerCase(),
    'CHROWEN2|127.0.0.1|' + key, 'CHROWEN2|' + ip + '|' + privateSize, line.slice(0, -1),
    line.slice(0, -2) + '9=', line.slice(0, -2) + '_=', line + ' '.repeat(256)]) {
    assert.throws(() => parseProfile(bad), error => !error.message.includes(key) && !error.message.includes(privateSize))
  }
})

test('rejects unsupported executables and altered files of the expected size', async () => {
  const profile = parseProfile(line)
  await assert.rejects(prepareWindowsCopy(new File(['x'], 'test.exe'), profile), /原版/)
  const invalid = new File([new Uint8Array(windowsClient.size)], 'rustdesk.exe')
  await assert.rejects(prepareWindowsCopy(invalid, profile), /不一致/)
})
