// SPDX-License-Identifier: AGPL-3.0-only
// Pure browser/Node client. No requests, storage, clipboard writes or launch.
export const windowsClient = Object.freeze({
  version: '1.5.3',
  url: 'https://github.com/rustdesk/rustdesk/releases/download/1.5.3/rustdesk-1.5.3-x86_64.exe',
  size: 26233712,
  sha256: '523ba0efbf62a21739961b62c7daaffb44d3da86139c546b364fd4e1333ed249',
})

export function isServerIp(input) {
  if (typeof input !== 'string' || input.length < 7 || input.length > 15) return false
  const parts = input.split('.')
  if (parts.length !== 4 || !parts.every(s => /^(0|[1-9][0-9]{0,2})$/.test(s) && Number(s) <= 255)) return false
  const [a, b] = parts.map(Number)
  return a > 0 && a < 224 && a !== 127 && !(a === 169 && b === 254)
}

export function parseProfile(line, expectedIp) {
  if (typeof line !== 'string' || line.length > 256) throw new Error('请只粘贴以 CHROWEN2| 开头的配置行。')
  const fields = line.trim().split('|')
  if (fields.length !== 3 || fields[0] !== 'CHROWEN2') throw new Error('请复制服务器输出的整行配置，包含 CHROWEN2| 前缀。')
  const [, ip, key] = fields
  if (!isServerIp(ip)) throw new Error('配置中的服务器 IPv4 地址无效。')
  if (expectedIp !== undefined && ip !== expectedIp) throw new Error('配置里的服务器地址与上方 IP 不一致，请核对后重试。')
  // RustDesk id_ed25519.pub is a canonical, standard Base64-encoded 32-byte public key.
  if (!/^[A-Za-z0-9+/]{43}=$/.test(key) || btoa(atob(key)) !== key) {
    throw new Error('服务器公钥格式不对，请重新复制配置行，保留末尾的等号。')
  }
  const host = ip + ':21116'
  const relay = ip + ':21117'
  // Mirrors RustDesk 1.5.3 ServerConfig.encode. All permitted fields are ASCII.
  const data = JSON.stringify({ host, relay, api: '', key })
  const config = btoa(data).replaceAll('+', '-').replaceAll('/', '_').split('').reverse().join('')
  return Object.freeze({
    ip, key, host, relay, config, qrText: 'config=' + config,
    windowsFilename: 'rustdesk--' + config + '.exe',
  })
}

// Copy only the reviewed official Windows executable, without modifying a byte.
// Recompute the filename from the validated fields rather than accepting a file path.
export async function prepareWindowsCopy(file, profile) {
  const { windowsFilename } = parseProfile(['CHROWEN2', profile.ip, profile.key].join('|'))
  if (!(file instanceof File) || file.size !== windowsClient.size) {
    throw new Error('请选择官方 RustDesk 1.5.3 Windows x64 原版 EXE。其他版本请用复制配置导入。')
  }
  if (!globalThis.crypto?.subtle) throw new Error('当前页面不能校验文件，请使用 HTTPS 或复制配置导入。')
  const bytes = await file.arrayBuffer()
  const hash = await globalThis.crypto.subtle.digest('SHA-256', bytes)
  const digest = Array.from(new Uint8Array(hash), b => b.toString(16).padStart(2, '0')).join('')
  if (digest !== windowsClient.sha256) throw new Error('文件与官方版本不一致。请重新下载原版，或使用复制配置导入。')
  return new File([bytes], windowsFilename, { type: 'application/octet-stream' })
}
