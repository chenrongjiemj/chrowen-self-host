# SPDX-License-Identifier: AGPL-3.0-only
"""Apply only to a fresh, pinned RustDesk 1.5.3 source export."""
from pathlib import Path
import argparse
import shutil

def replace(source, old, new):
    if source.count(old) != 1:
        raise RuntimeError(f'Unrecognized RustDesk 1.5.3 input near {old[:64]!r}')
    return source.replace(old, new, 1)

def body(source, header, new):
    start = source.index(header) + len(header)
    end = source.index('\n}', start)
    return source[:start] + '\n    ' + new + source[end:]

def patch(root):
    patches = {}
    def load(path):
        return (root / path).read_text(encoding='utf-8')
    path = 'libs/hbb_common/src/config.rs'
    s = replace(load(path), 'RwLock::new("RustDesk".to_owned());', 'RwLock::new("ChrowenSelfHost".to_owned());')
    # No rendezvous registration or default account API before explicit configuration.
    s = replace(s, 'pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];',
                'pub const RENDEZVOUS_SERVERS: &[&str] = &[];')
    start = s.index('        let mut rendezvous_server = EXE_RENDEZVOUS_SERVER')
    end = s.index('\n    }', s.index('return RENDEZVOUS_SERVERS.iter()',start))
    s = s[:start] + '''        let host = Self::get_option("custom-rendezvous-server");
        if host.is_empty() {
            return String::new();
        }
        if host.contains(':') { host } else { format!("{host}:{RENDEZVOUS_PORT}") }
    }

    pub fn get_rendezvous_servers() -> Vec<String> {
        let host = Self::get_rendezvous_server();
        if host.is_empty() { Vec::new() } else { vec![host] }''' + s[end:]
    for k in ('disable-account','disable-installation'):
        s = replace(s, 'is_some_hard_opton("'+k+'")','true')
    patches[path] = s
    path = 'src/client.rs'
    s=load(path)
    i=s.index('        let other_server = interface.get_lch().read().unwrap().other_server.clone();')
    j=s.index('        // Same relay gate as the v6 socket below:',i)
    s=s[:i]+'''        if interface.get_lch().read().unwrap().other_server.is_some() {
            bail!("Enter the device ID without an alternate server");
        }
        let (rendezvous_server, servers, contained) = crate::get_rendezvous_server(1_000).await;
        if rendezvous_server.is_empty() {
            bail!("Select your self-hosted server first");
        }

''' + s[j:]
    s=replace(s, 'RELAY_PORT, RENDEZVOUS_PORT, RENDEZVOUS_SERVERS,','RELAY_PORT, RENDEZVOUS_PORT,')
    patches[path]=s
    # Reconnect after changing the key or relay without changing the ID host.
    path='src/ipc.rs'
    s=replace(load(path),'    rendezvous_servers: Vec<String>,\n    audio_input:',
        '    rendezvous_servers: Vec<String>,\n    relay: String,\n    server_key: String,\n    audio_input:')
    s=replace(s,'            rendezvous_servers: Config::get_rendezvous_servers(),',
        '''            rendezvous_servers: Config::get_rendezvous_servers(),
            relay: Config::get_option("relay-server"),
            server_key: Config::get_option("key"),''')
    s=replace(s,'            || self.rendezvous_servers != Config::get_rendezvous_servers()',
        '''            || self.rendezvous_servers != Config::get_rendezvous_servers()
            || self.relay != Config::get_option("relay-server")
            || self.server_key != Config::get_option("key")''')
    patches[path]=s
    # Surface IPC write errors instead of presenting a successful in-memory import.
    path='src/ui_interface.rs'
    patches[path]=replace(load(path),
        'if !crate::trusted_devices::config::changes_authentication(&m) {',
        'if !m.contains_key("custom-rendezvous-server") && !crate::trusted_devices::config::changes_authentication(&m) {')
    path='src/common.rs'
    s=load(path)
    s=body(s,'pub async fn do_check_software_update() -> hbb_common::ResultType<()> {',
           'Err(anyhow!("Use the Chrowen Self-Host release channel"))')
    s=body(s,'pub fn get_api_server(api: String, custom: String) -> String {',
           'let _ = (api, custom);\n    String::new()')
    s=replace(s, '"https://admin.rustdesk.com".to_owned()', 'String::new()')
    s=replace(s, 'let server1 = Config::get_rendezvous_server();',
               'let server1 = Config::get_rendezvous_server();\n    if server1.is_empty() { return Ok(false); }')
    patches[path]=s
    # Prevent filename-based configuration from overriding the explicit profile.
    path='src/platform/windows.rs'
    s=body(load(path),'pub fn get_license_from_exe_name() -> ResultType<CustomServer> {',
           'Err(hbb_common::anyhow::anyhow!("Configure the server in Chrowen Self-Host"))')
    patches[path]=s
    path='flutter/windows/CMakeLists.txt'
    patches[path]=replace(load(path),'set(BINARY_NAME "rustdesk")','set(BINARY_NAME "ChrowenSelfHost")')
    path='flutter/windows/runner/Runner.rc'
    s=load(path)
    for a,b in [('CompanyName", "Purslane Tech Pte. Ltd.','CompanyName", "Chrowen'),
                ('FileDescription", "RustDesk Remote Desktop','FileDescription", "辰远自托管 · Chrowen Self-Host'),
                ('InternalName", "rustdesk','InternalName", "ChrowenSelfHost'),
                ('OriginalFilename", "rustdesk.exe','OriginalFilename", "ChrowenSelfHost.exe'),
                ('ProductName", "RustDesk','ProductName", "辰远自托管')]:
        s=replace(s,a,b)
    patches[path]=s
    path='flutter/windows/runner/main.cpp'
    patches[path]=replace(load(path),'std::wstring app_name = L"RustDesk";','std::wstring app_name = L"ChrowenSelfHost";')
    for path,s in patches.items():
        (root/path).write_text(s,encoding='utf-8',newline='\n')
    for name in ['flutter/windows/runner/resources/app_icon.ico','res/icon.ico','res/tray-icon.ico']:
        shutil.copyfile(Path(__file__).with_name('chrowen.ico'), root/name)
    shutil.copyfile(Path(__file__).with_name('mark.svg'), root/'flutter/assets/icon.svg')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('source',type=Path)
    args=parser.parse_args()
    patch(args.source.resolve())
