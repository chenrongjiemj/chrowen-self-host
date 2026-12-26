// SPDX-License-Identifier: AGPL-3.0-only
// Offline only. Never starts a listener, package manager, or systemd service.
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {copyFileSync, existsSync, mkdtempSync, readFileSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {dirname, join} from 'node:path';

const src=readFileSync(new URL('../install.sh',import.meta.url),'utf8');
const archive=new URL('../../vendor/rustdesk-server-linux-amd64.zip',import.meta.url);
const functions=src.slice(0,src.lastIndexOf('\nmain "$@"'));
const git=process.platform==='win32' && spawnSync('where.exe',['git.exe'],{encoding:'utf8'}).stdout?.split(/\r?\n/)[0];
const bash=git ? join(dirname(git),'..','bin','bash.exe') : 'bash';
const ip='203.0.113.10';
const pub=Buffer.alloc(32,19).toString('base64');
const secret=Buffer.alloc(64,92).toString('base64');

function run(input,args=[],ok=true,withArchive=false){
  const cwd=mkdtempSync(join(tmpdir(),'chrowen-installer-test-'));
  try{
    if(withArchive)copyFileSync(archive,join(cwd,'server.zip'));
    const result=spawnSync(bash,['-s','--',...args],{cwd,input,encoding:'utf8',timeout:15000,windowsHide:true});
    assert.ifError(result.error);
    assert.equal(result.status===0,ok,result.stderr || result.stdout);
    return result.stdout+result.stderr;
  } finally{
    rmSync(cwd,{recursive:true,force:true});
  }
}

test('preview is safe via bash -s, announces extra WebSocket listeners and pinned assets',()=>{
  assert.ok(src.endsWith('\n')&&!src.includes('\r'));
  const plan=run(src,['--ip',ip,'--dry-run']);
  assert.match(plan,/TCP 21115–21117/);
  assert.match(plan,/UDP 21116/);
  assert.match(plan,/21118\/21119/);
  assert.match(plan,/releases\/download\/1\.1\.16\/rustdesk-server-linux-(amd64|arm64v8)\.zip/);
  assert.match(plan,/SHA-256 [0-9a-f]{64}\b/);
  const arm=run(functions+'\nselect_archive arm64; echo "$url $sha"');
  assert.match(arm,/linux-arm64v8\.zip 6a4ae3c5ca257a4278ded72fd17eb2ca4eeb0356a5425e63a3e7fcb0ec6c155c/);
  assert.doesNotMatch(src.replace(/<<'PORTS'[\s\S]*?\nPORTS\n/,''),/^\s*(?:sudo\s+)?(?:iptables|nft|firewall-cmd|ufw\s+(?:enable|disable|default|reset|delete))\s/m);
});

test('the pinned x64 SHA-256 matches the official vendored release, if present',{skip:!existsSync(archive)},()=>{
  const sha=createHash('sha256').update(readFileSync(archive)).digest('hex');
  assert.equal(run(functions+'\nselect_archive amd64; echo "$sha"').trim(),sha);
  const local=functions.replace('/var/tmp/chrowen-install.XXXXXXXX','./chrowen-install.XXXXXXXX')+
    '\narchive=server.zip; select_archive amd64; download; sha256sum "$stage"/{hbbs,hbbr}';
  const output=run(local,[],true,true);
  assert.match(output,/374c821722b04f6d7ef063c78bc5b4db7109b8b9613508822d803e31fdc5b625/);
  assert.match(output,/3ad04953242db5a9a78d45d41d13b9c6ecff651881e3a7f594f8b36a321e2457/);
});

test('mismatched archives fail before extraction, and installed dependencies skip apt',()=>{
  const local=functions.replace('/var/tmp/chrowen-install.XXXXXXXX','./chrowen-install.XXXXXXXX')+
    '\narchive=server.zip; select_archive amd64; echo bad > "$archive"; unzip() { echo EXTRACT; }; download';
  const output=run(local,[],false);
  assert.match(output,/SHA-256 不匹配/);
  assert.doesNotMatch(output,/EXTRACT/);
  run(functions+'\ndpkg-query() { echo "install ok installed"; }; apt-get() { exit 1; }; install_dependencies');
});

test('only plain unicast IPv4 is accepted, including LAN addresses',()=>{
  const valid=['10.0.0.1','172.16.30.1','192.168.1.1','203.0.113.10','223.255.255.254'];
  const invalid=['0.0.0.0','127.0.0.1','169.254.1.2','224.0.0.1','255.255.255.255',
    '10.0.01.1','1.2.3.256','1.2.3.4:21116','::1','1.2.3.4;echo bad'];
  run(functions+'\nfor value; do valid_ip "$value" || exit 1; done', valid);
  run(functions+"\nset -- \"$@\" $'1.2.3.4\\n'\n"+'\nfor value; do if valid_ip "$value"; then echo "accepted: $value"; exit 1; fi; done', invalid);
  for(const args of [['--ip','bad'],['--ip',ip,'--ip',ip],['--check','--dry-run'],['--archive']]){
    assert.match(run(src,args,false),/错误/);
  }
});

test('generated units require the shared server public key and never run as root',()=>{
  const units=run(functions+'\nip=$1; write_unit hbbs; write_unit hbbr',[ip]);
  assert.match(units,/hbbs -p 21116 -r 203\.0\.113\.10:21117 -k _/);
  assert.match(units,/hbbr -p 21117 -k _/);
  for(const directive of ['User=chrowen-oss','NoNewPrivileges=yes','ProtectSystem=strict','ReadOnlyPaths=/var/lib/chrowen-self-host/id_ed25519 ']){
    assert.equal(units.split(directive).length,3);
  }
  assert.equal(units.split('ReadWritePaths=').length,2);
});

test('occupied ports or another process on a required port cannot be reported as healthy',()=>{
  const conflict=functions+'\noccupied=$1; ss() { if [[ $* == *":$occupied" ]]; then echo busy; fi; }\ncheck_ports_free';
  for(const port of [21115,21116,21117,21118,21119]){
    assert.match(run(conflict,[String(port)],false),/已占用/);
  }
  run(functions+'\nss() { echo "users:((hbbs,pid=123,fd=6))"; }; listens 123 t 21115; ! listens 12 t 21115');
});

test('key generation and installed --check return only the public configuration, never the secret',()=>{
  // Exercise generated shell code with a temporary target and deterministic, non-secret fixtures.
  const fixture=functions.replace('[[ $EUID == 0 ]] || die \'请用 sudo 执行 --check\'','true')+
    '\nroot=$PWD; data=$PWD; ip=$1; pub=$2; fake=$3\n'+
    'runuser() { shift 3; if [[ $1 == "$root/rustdesk-utils" ]]; then '+
    'printf "Public Key:  %s\\nSecret Key:  %s\\n" "$pub" "$fake"; else "$@"; fi; }\n'+
    'create_keys; printf "%s\\n" "$ip" > server-ip; healthy() { return 0; }; write_checker\n'+
    'bash -n install.sh; source ./install.sh --check\n';
  const output=run(fixture,[ip,pub,secret]);
  assert.ok(output.endsWith('CHROWEN2|'+ip+'|'+pub+'\n'));
  assert.ok(!output.includes(secret));
  const malformed=run(fixture,[ip,secret,secret],false);
  assert.match(malformed,/无法生成服务器密钥/);
  assert.ok(!malformed.includes(secret));
});

test('repeated installs check only the existing service and refuse a changed address',()=>{
  const fixture=functions+'\nroot=$PWD; ip=$1; echo "203.0.113.10" > server-ip; write_checker\n'+
    'check() { echo EXISTING; }; check_conflicts; echo UNEXPECTED\n';
  assert.match(run(fixture,[ip]),/EXISTING\n$/);
  assert.match(run(fixture,['203.0.113.11'],false),/拒绝更换/);
});

test('first installation in a temporary tree validates units before enabling, then preserves the key',()=>{
  // Replace only process/UID checks. All interactions with systemd, NSS and
  // package tools are shell stubs. No generated executable is ever started.
  const fixture=functions
    .replace('[[ $EUID == 0 ]] || die \'请用 sudo 执行 --check\'','true')
    .replace('for attempt in {1..30}', 'for attempt in {1..2}')
    .replace('/proc/$pid/exe -ef $root/$name','-x $root/$name')+String.raw`
root=$PWD/opt; data=$PWD/data; units=$PWD/units; stage=$PWD/archive
mkdir "$units" "$stage"
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
  # Git Bash cannot assign POSIX directory modes on many NTFS volumes.
  mkdir() { [[ $1 == -m ]] && shift 2; command mkdir "$@"; }
  install() { [[ $1 == -m ]] && shift 2; cp "$@"; }
fi
ip=$1; pub=$2; fake=$3; scenario=$4
for name in hbbs hbbr rustdesk-utils; do
  printf '%s\n' '#!/bin/bash' 'exit 97' > "$stage/$name"
done
getent() { return 2; }
useradd() { echo "useradd $*"; }
chown() { [[ $* == "chrowen-oss:chrowen-oss $data" ]]; }
runuser() {
  [[ $1 == -u && $2 == chrowen-oss && $3 == -- ]] || exit 2
  shift 3
  case "$1" in
    "$root/rustdesk-utils") printf 'Public Key:  %s\nSecret Key:  %s\n' "$pub" "$fake" ;;
    awk|head|chmod) "$@" ;;
    *) exit 3 ;;
  esac
}
systemctl() {
  case "$1" in
    show)
      if [[ $* == *LoadState* ]]; then
        case "$scenario" in
          loaded) echo loaded ;;
          dbus) return 1 ;;
          *) echo not-found; if [[ $2 == chrowen-hbbr.service ]]; then return 4; fi ;;
        esac
      elif [[ $2 == chrowen-hbbs.service ]]; then echo 101; else echo 102; fi ;;
    daemon-reload)
      [[ -s $units/chrowen-hbbs.service && -s $units/chrowen-hbbr.service ]] ;;
    start) echo "start $*"; running=yes ;;
    is-active) [[ $running == yes ]] ;;
    enable) echo "enabled $*" ;;
    stop) echo "stopped $*"; running=no ;;
    *) exit 4 ;;
  esac
}
ss() {
  if [[ $running != yes ]]; then return; fi
  if [[ $* == *:21117 ]]; then
    if [[ $scenario == unhealthy ]]; then echo 'pid=999,'; else echo 'pid=102,'; fi
  else
    echo 'pid=101,'
  fi
}
sleep() { :; }
running=no
check_conflicts
check_ports_free
install_services
[[ $(<"$root/server-ip") == "$ip" ]]
[[ $(<"$data/id_ed25519.pub") == "$pub" ]]
[[ $(<"$data/id_ed25519") == "$fake" ]]
if [[ $OSTYPE == linux* ]]; then
  [[ $(stat -c %a "$root") == 755 && $(stat -c %a "$data") == 700 ]]
  [[ $(stat -c %a "$data/id_ed25519") == 600 && $(stat -c %a "$data/id_ed25519.pub") == 600 ]]
  [[ $(stat -c %a "$root/hbbs") == 755 && $(stat -c %a "$root/hbbr") == 755 ]]
  [[ $(stat -c %a "$units/chrowen-hbbs.service") == 644 && $(stat -c %a "$units/chrowen-hbbr.service") == 644 ]]
fi
source "$root/install.sh" --check
check_conflicts
exit 5
`;
  const success=run(fixture,[ip,pub,secret,'fresh']);
  assert.equal(success.split('useradd ').length,2);
  assert.ok(success.includes('enabled enable chrowen-hbbs.service chrowen-hbbr.service'));
  assert.equal(success.split('CHROWEN2|'+ip+'|'+pub).length,4);
  assert.ok(!success.includes(secret));
  const failed=run(fixture,[ip,pub,secret,'unhealthy'],false);
  assert.match(failed,/stopped stop chrowen-hbbs.service chrowen-hbbr.service/);
  assert.doesNotMatch(failed,/enabled enable|CHROWEN2/);
  for(const scenario of ['loaded','dbus']){
    const conflict=run(fixture,[ip,pub,secret,scenario],false);
    assert.match(conflict,/chrowen-hbbs.service/);
    assert.doesNotMatch(conflict,/useradd /);
  }
});

test('optional UFW only adds the specified ports on an active deny-by-default firewall',()=>{
  const fixture=functions+String.raw`
ufw(){
  if [[ $* == "status verbose" ]]; then
    echo "Status: $state"
    echo "Default: $policy (incoming), allow (outgoing)"
    return
  fi
  echo "operation: $*"
}
allow_ufw=$1
state=$2
policy=$3
configure_ufw
`;
  for(const args of [['0','active','deny'],['1','inactive','deny'],['1','active','allow']]){
    assert.doesNotMatch(run(fixture,args),/operation:/);
  }
  const result=run(fixture,['1','active','deny']);
  assert.deepEqual(result.split('\n').filter(line=>line.startsWith('operation:')),[
    'operation: allow 21115:21117/tcp','operation: allow 21116/udp'
  ]);
  assert.match(run(src,['--dry-run','--ip',ip,'--allow-ufw']),/已选 --allow-ufw/);
  assert.match(run(src,['--check','--allow-ufw'],false),/错误/);
});
