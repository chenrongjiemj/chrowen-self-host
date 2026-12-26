// SPDX-License-Identifier: AGPL-3.0-only
import {isServerIp} from '../client/profile.js'

export function createCommand(ip, {script, sha, media, allowUfw = false}, origin) {
  if (!isServerIp(ip) || !script || !/^[0-9a-f]{64}$/.test(sha)) return ''
  const args = ip + (allowUfw === true ? ' --allow-ufw' : '')
  const url = origin + media + 'install.sh'
  // Never execute a partially downloaded file. The hosted wizard uses a fixed same-origin asset.
  const hosted = /^https:\/\/[a-z0-9.-]+(:[0-9]+)?\/media\/self-host\/install\.sh$/.test(url)
  const body = hosted
    ? "if command -v curl >/dev/null; then curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 --max-time 90 '" + url + "' -o \"$t\"; elif command -v wget >/dev/null; then wget --https-only -qO \"$t\" '" + url + "'; else echo '请改用内嵌命令'; exit 1; fi"
    : "cat >\"$t\" <<'CHROWEN_SCRIPT_END'\n" + script.trimEnd() + "\nCHROWEN_SCRIPT_END"
  if (!hosted && (script.includes('CHROWEN_SCRIPT_END') || script.trimEnd() + '\n' !== script)) return ''
  return [
    '(set -eu',
    't=$(mktemp)',
    "trap 'rm -f -- \"$t\"' EXIT",
    body,
    'printf "%s  %s\\n" ' + sha + ' "$t" | sha256sum -c -',
    'if [ "$(id -u)" = 0 ]; then bash "$t" --ip ' + args + '; else sudo bash "$t" --ip ' + args + '; fi',
    ')'
  ].join('\n')
}
