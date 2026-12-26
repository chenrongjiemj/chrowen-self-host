#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# Chrowen Remote 2.0 — independent RustDesk OSS rendezvous + relay.
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
umask 077

root=/opt/chrowen-self-host
data=/var/lib/chrowen-self-host
account=chrowen-oss
units=/etc/systemd/system
version=1.1.16
ip=''
mode=install
stage=''
archive=''
allow_ufw=0

die() { printf '错误：%s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
辰远 2.0 自托管 · Ubuntu 22.04 / 24.04 或 Debian 12 · x64 / arm64
  bash install.sh --ip 203.0.113.10 --dry-run  查看计划，不联网或修改系统
  sudo bash install.sh --ip 203.0.113.10       首次安装，同地址重复运行只检查
  --allow-ufw    仅首次安装成功后，给正在运行且默认拒绝入站的 UFW 添加两条入站规则
  sudo bash install.sh --ip 203.0.113.10 --archive /path/server.zip
      GitHub 无法访问时，使用 --dry-run 所列的官方原始 ZIP，仍验证 SHA-256
  sudo /opt/chrowen-self-host/install.sh --check   检查本机、重新显示导入码
请把示例地址换成所有客户端都能访问的服务器 IPv4。
USAGE
}

valid_ip() {
  local a b c d
  [[ $1 =~ ^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$ ]] || return 1
  IFS=. read -r a b c d <<< "$1"
  (( a > 0 && a < 224 && a != 127 && !(a == 169 && b == 254) &&
     b < 256 && c < 256 && d < 256 ))
}

select_archive() {
  case "$1" in
    amd64|x86_64)
      arch=amd64
      sha=0565c41affe6c3f409b0bddfaf5a24ccbf3f64f5f8e3fec250b69a0d5f6bdbcf ;;
    arm64|aarch64)
      arch=arm64v8
      sha=6a4ae3c5ca257a4278ded72fd17eb2ca4eeb0356a5425e63a3e7fcb0ec6c155c ;;
    *) die '仅支持 x64、arm64 的 64 位 Linux' ;;
  esac
  url="https://github.com/rustdesk/rustdesk-server/releases/download/$version/rustdesk-server-linux-$arch.zip"
}

ports() {
  cat <<'PORTS'
客户端需要的入站规则（云安全组和主机防火墙同时检查，尽量限制来源）：
  TCP 21115–21117    NAT 测试、设备注册、流量中继
  UDP 21116          设备注册与直连协商
上游还会在所有网卡监听 TCP 21118/21119（WebSocket）。请在启动前确认
IPv4 和 IPv6 入站均已阻止这两个端口，不能使用全部放通的安全组。
脚本不更改 SSH、云安全组或防火墙默认策略。已启用且默认拒绝入站的 UFW 可参考：
  sudo ufw status verbose
  sudo ufw allow 21115:21117/tcp
  sudo ufw allow 21116/udp
PORTS
}

diagnose() {
  printf '%s\n' '检查服务和日志：' \
    '  sudo systemctl status chrowen-hbbs chrowen-hbbr --no-pager' \
    '  sudo journalctl -u chrowen-hbbs -u chrowen-hbbr -n 50 --no-pager' >&2
}

listens() {
  local pid=$1 proto=$2 port=$3 sockets
  sockets=$(ss -H -lnp"$proto" "sport = :$port") || return 1
  [[ $sockets == *"pid=$pid,"* ]]
}

healthy() {
  local name=$1 pid
  systemctl is-active --quiet "chrowen-$name.service" || return 1
  pid=$(systemctl show "chrowen-$name.service" --property=MainPID --value) || return 1
  [[ $pid =~ ^[1-9][0-9]*$ && /proc/$pid/exe -ef $root/$name ]] || return 1
  case "$name" in
    hbbs) listens "$pid" t 21115 && listens "$pid" t 21116 && listens "$pid" u 21116 ;;
    hbbr) listens "$pid" t 21117 ;;
    *) return 1 ;;
  esac
}

public_key() {
  local key
  [[ -f $data/id_ed25519.pub && ! -L $data/id_ed25519.pub &&
     -s $data/id_ed25519 && ! -L $data/id_ed25519 ]] || return 1
  key=$(runuser -u "$account" -- head -c 45 "$data/id_ed25519.pub") || return 1
  [[ $key =~ ^[A-Za-z0-9+/]{43}=$ ]] || return 1
  [[ $(printf '%s' "$key" | base64 -d | base64 -w0) == "$key" ]] || return 1
  printf '%s' "$key"
}

check() {
  local host key name
  [[ $EUID == 0 ]] || die '请用 sudo 执行 --check'
  [[ -f $root/server-ip ]] || die '未发现本安装器创建的服务'
  host=$(<"$root/server-ip")
  valid_ip "$host" || die '保存的服务器 IP 无效'
  for name in hbbs hbbr; do
    healthy "$name" || { diagnose; die "$name 未运行或未监听所需端口"; }
    printf '✓ chrowen-%s 正在运行，端口已由该进程监听\n' "$name"
  done
  key=$(public_key) || die '未找到有效的公钥，请从备份恢复原始密钥对'
  ports
  printf '本机监听检查通过。公网连通性请用另一网络的客户端验证。\n'
  printf '辰远 2.0 自托管服务已就绪\nCHROWEN2|%s|%s\n' "$host" "$key"
}

# Also works with bash -s <<'EOF': the original stdin need not be a regular file.
write_checker() {
  {
    printf '%s\n' '#!/bin/bash' 'set -euo pipefail' 'export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C'
    printf 'root=%q\ndata=%q\naccount=%q\n' "$root" "$data" "$account"
    declare -f die valid_ip ports diagnose listens healthy public_key check
    printf '%s\n' '[[ $# == 1 && $1 == --check ]] || die "请指定 --check"' 'check'
  } > "$root/install.sh"
  chmod 0755 "$root/install.sh"
}

check_host() {
  [[ $EUID == 0 ]] || die '请使用 sudo bash install.sh --ip 服务器IP'
  [[ -f /etc/os-release && -d /run/systemd/system ]] || die '需要使用 systemd 的 Linux 服务器'
  # shellcheck source=/dev/null
  . /etc/os-release
  case "$ID:$VERSION_ID" in
    ubuntu:22.04|ubuntu:24.04|debian:12) ;;
    *) die '仅支持 Ubuntu 22.04 / 24.04 或 Debian 12' ;;
  esac
  select_archive "$(dpkg --print-architecture)"
  exec 9>/run/chrowen-self-host.lock
  flock -n 9 || die '另一个安装任务正在运行'
}

check_conflicts() {
  local name state
  if [[ -d $root && ! -L $root && -f $root/server-ip && -x $root/install.sh ]]; then
    [[ $(<"$root/server-ip") == "$ip" ]] || die "已有安装，拒绝更换服务器地址。请运行 sudo $root/install.sh --check"
    echo '检测到已有安装，保留原有密钥和服务，仅执行检查。'
    check
    exit 0
  fi
  for name in "$root" "$data"; do
    [[ ! -e $name && ! -L $name ]] || die "路径已存在，不覆盖：$name"
  done
  for name in passwd group; do
    if getent "$name" "$account" >/dev/null; then die "用户或组已存在：$account"; fi
  done
  for name in chrowen-hbbs chrowen-hbbr; do
    state=$(systemctl show "$name.service" --property=LoadState --value) ||
      [[ $? == 4 && $state == not-found ]] || die "无法读取 $name.service 的状态"
    [[ $state == not-found && ! -e $units/$name.service && ! -L $units/$name.service ]] ||
      die "已有 $name.service，不会替换或停止"
  done
}

check_ports_free() {
  local port sockets
  for port in 21115 21116 21117 21118 21119; do
    sockets=$(ss -H -lnt "sport = :$port")
    [[ -z $sockets ]] || die "TCP $port 已占用，不会停止现有服务"
  done
  sockets=$(ss -H -aun "sport = :21116")
  [[ -z $sockets ]] || die 'UDP 21116 已占用，不会停止现有服务'
}

install_dependencies() {
  local pkg
  local -a packages=(unzip iproute2 util-linux passwd) missing=()
  if [[ -z $archive ]]; then packages+=(ca-certificates curl); fi
  for pkg in "${packages[@]}"; do
    if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null) != 'install ok installed' ]]; then
      missing+=("$pkg")
    fi
  done
  if ((${#missing[@]})); then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update </dev/null
    apt-get install -y --no-install-recommends --no-remove --no-upgrade "${missing[@]}" </dev/null
  fi
}

download() {
  local name
  stage=$(mktemp -d /var/tmp/chrowen-install.XXXXXXXX)
  trap 'rm -f -- "$stage"/{archive.zip,hbbs,hbbr,rustdesk-utils}; rmdir -- "$stage"' EXIT
  if [[ -n $archive ]]; then
    cp -- "$archive" "$stage/archive.zip"
  else
    curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 \
      --max-time 180 --retry 2 -o "$stage/archive.zip" "$url" ||
      die '下载失败。可手动下载上方原始 ZIP 并上传到服务器，追加 --archive /path/server.zip 重试'
  fi
  printf '%s  %s\n' "$sha" "$stage/archive.zip" | sha256sum -c - ||
    die '安装包 SHA-256 不匹配，已终止'
  for name in hbbs hbbr rustdesk-utils; do
    unzip -p "$stage/archive.zip" "$arch/$name" > "$stage/$name"
    [[ -s $stage/$name ]] || die "安装包缺少 $name"
  done
}

# Generate keys once. Neither key is passed to argv or written to the journal.
create_keys() {
  (
    cd "$data"
    runuser -u "$account" -- "$root/rustdesk-utils" genkeypair |
      runuser -u "$account" -- awk '
        $1 == "Public" && $2 == "Key:" {printf "%s", $3 > "id_ed25519.pub"}
        $1 == "Secret" && $2 == "Key:" {printf "%s", $3 > "id_ed25519"}
      '
  )
  public_key >/dev/null || die '无法生成服务器密钥'
  runuser -u "$account" -- chmod 0600 "$data"/id_ed25519{,.pub}
}

write_unit() {
  local name=$1 exec_cmd extra=''
  case "$name" in
    hbbs)
      exec_cmd="$root/hbbs -p 21116 -r $ip:21117 -k _"
      extra="ReadWritePaths=$data" ;;
    hbbr) exec_cmd="$root/hbbr -p 21117 -k _" ;;
    *) die '服务名无效' ;;
  esac
  cat <<UNIT
[Unit]
Description=Chrowen Remote 2.0 / RustDesk OSS $name
After=network-online.target
Wants=network-online.target

[Service]
User=$account
Group=$account
WorkingDirectory=$data
ExecStartPre=/usr/bin/test -r $data/id_ed25519
ExecStartPre=/usr/bin/test -s $data/id_ed25519
ExecStartPre=/usr/bin/test -r $data/id_ed25519.pub
ExecStartPre=/usr/bin/test -s $data/id_ed25519.pub
ExecStart=$exec_cmd
Restart=on-failure
RestartSec=5s
UMask=0077
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
CapabilityBoundingSet=
$extra
ReadOnlyPaths=$data/id_ed25519 $data/id_ed25519.pub

[Install]
WantedBy=multi-user.target
UNIT
}

# Only after the owner confirms the plan and both new services pass their checks.
configure_ufw() {
  [[ $allow_ufw == 1 ]] || return 0
  local status
  if ! command -v ufw >/dev/null || ! status=$(LC_ALL=C ufw status verbose) ||
     ! grep -q '^Status: active$' <<<"$status" ||
     ! grep -Eq '^Default: (deny|reject) \(incoming\)' <<<"$status"; then
    echo '未检测到已启用且默认拒绝入站的 UFW，未更改规则。请按指南手动检查。' >&2
    return 0
  fi
  if ufw allow 21115:21117/tcp && ufw allow 21116/udp; then
    echo '已提交 UFW 规则。请核对规则顺序及云安全组。'
  else
    echo 'UFW 添加未全部成功，部分规则可能已生效。请运行 sudo ufw status numbered 核对。' >&2
  fi
}

install_services() {
  local name attempt
  mkdir -m 0755 "$root"
  mkdir -m 0700 "$data"
  useradd --system --user-group --no-create-home --home-dir "$data" \
    --shell /usr/sbin/nologin "$account"
  chown "$account:$account" "$data"
  install -m 0755 "$stage"/{hbbs,hbbr,rustdesk-utils} "$root/"
  create_keys
  printf '%s\n' "$ip" > "$root/server-ip"
  write_checker
  for name in hbbs hbbr; do
    (set -C; write_unit "$name" > "$units/chrowen-$name.service")
    chmod 0644 "$units/chrowen-$name.service"
  done
  systemctl daemon-reload
  if systemctl start chrowen-hbbs.service chrowen-hbbr.service; then
    for attempt in {1..30}; do
      if healthy hbbs && healthy hbbr; then
        systemctl enable chrowen-hbbs.service chrowen-hbbr.service
        configure_ufw
        check
        return
      fi
      sleep 0.5
    done
  fi
  systemctl stop chrowen-hbbs.service chrowen-hbbr.service || true
  diagnose
  die '新服务未通过检查，已尝试停止。保留配置和密钥供排查，未设置开机启动。'
}

main() {
  local answer
  while (($#)); do
    case "$1" in
      --help|-h) usage; return ;;
      --ip)
        [[ $# -ge 2 && -z $ip ]] || die '请指定一次 --ip 服务器IP'
        ip=$2
        valid_ip "$ip" || die '请输入有效的服务器 IPv4，不含网址、端口或前导零'
        shift ;;
      --allow-ufw) allow_ufw=1 ;;
      --archive)
        [[ $# -ge 2 && -z $archive && -f $2 && -r $2 ]] || die '请指定一个可读取的官方 ZIP 文件'
        archive=$2
        shift ;;
      --check|--dry-run)
        [[ $mode == install ]] || die '参数冲突'
        mode=$1 ;;
      *) die '未知参数，请运行 bash install.sh --help' ;;
    esac
    shift
  done
  if [[ $mode == --check ]]; then
    [[ -z $ip && -z $archive && $allow_ufw == 0 ]] || die '--check 使用已保存的 IP，无需另行指定'
    check
    return
  fi
  [[ -n $ip ]] || { usage; exit 1; }
  if [[ $mode == --dry-run ]]; then
    select_archive "$(uname -m)"
    echo '仅预览，不访问网络、不修改主机。'
  else
    check_host
    check_conflicts
  fi
  printf '辰远 2.0 · %s · RustDesk Server OSS %s\n%s\nSHA-256 %s\n' "$ip" "$version" "$url" "$sha"
  if [[ -n $archive ]]; then echo '使用本地 ZIP 文件，不从 GitHub 下载。'; fi
  printf '将安装依赖、创建低权限用户 %s 和两个开机启动的 systemd 服务。\n' "$account"
  printf '程序 %s，数据与密钥 %s，请安全备份，勿分享私钥。\n' "$root" "$data"
  ports
  if [[ $allow_ufw == 1 ]]; then
    echo '已选 --allow-ufw。首次安装成功后，将在已启用且默认拒绝入站的 UFW 对所有来源放行 TCP 21115–21117 和 UDP 21116（含 UFW 管理的 IPv6）。仅需指定来源时请取消并改用手动规则。'
  else
    echo '未选择 --allow-ufw，不更改任何防火墙规则。'
  fi
  if [[ $mode == --dry-run ]]; then return; fi
  if command -v ss >/dev/null; then check_ports_free; fi
  printf '确认在本机发布以上 4 个端口并安装？输入 YES 继续：' >/dev/tty || die '请在交互终端运行'
  IFS= read -r answer </dev/tty || die '未收到确认'
  [[ $answer == YES ]] || die '已取消，未安装'
  install_dependencies
  check_ports_free
  download
  check_ports_free
  install_services
}

main "$@"
