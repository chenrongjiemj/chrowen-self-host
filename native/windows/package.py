# SPDX-License-Identifier: AGPL-3.0-only
"""Package the compiled Chrowen Self-Host desktop app. Never package build caches."""
from pathlib import Path
import argparse
import hashlib
import os
import subprocess
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
NAME = "ChrowenSelfHost-Windows-2.0.1-x64"
RUNNER = "ChrowenSelfHost.exe"
DLLS = {
    "librustdesk.dll", "dylib_virtual_display.dll", "flutter_windows.dll",
    "desktop_drop_plugin.dll", "desktop_multi_window_plugin.dll",
    "file_selector_windows_plugin.dll", "flutter_custom_cursor_plugin.dll",
    "flutter_gpu_texture_renderer_plugin.dll", "screen_retriever_plugin.dll",
    "texture_rgba_renderer_plugin.dll", "uni_links_desktop_plugin.dll",
    "url_launcher_windows_plugin.dll", "window_manager_plugin.dll", "window_size_plugin.dll",
}

def verify_portable(path, root):
    data = path.read_bytes().lower().replace(b"\\", b"/")
    folders = [root, HERE, Path.home()]
    for key in ("CARGO_HOME", "PUB_CACHE", "VCPKG_ROOT", "RUSTUP_HOME"):
        if os.environ.get(key):
            folders.append(Path(os.environ[key]).resolve())
    for folder in folders:
        prefix = folder.as_posix().lower() + "/"
        if any(prefix.encode(enc) in data for enc in ("utf-8", "utf-16le")):
            raise ValueError(f"Local build path found in {path.name}")


def verify(binaries, root):
    core = binaries["librustdesk.dll"].read_bytes()
    if b"Use the Chrowen Self-Host release channel" not in core or b"Enter the device ID without an alternate server" not in core:
        raise ValueError("Expected a freshly compiled self-host DLL")
    if any(value in core for value in (b"rs-ny.rustdesk.com", b"gptyc.chenr.cn", b"gptyc.chrowen.cn")):
        raise ValueError("Unexpected public infrastructure in native DLL")
    if "辰远自托管".encode("utf-16le") not in binaries[RUNNER].read_bytes():
        raise ValueError("Missing Chrowen runner metadata")
    app = binaries["data/app.so"].read_bytes()
    if not all(item in app for item in (b"CHROWEN2|", b"chrowen-self-host/tree/clients-2.0.1/native",
            b"Device history is saved by ID.", b"Enter an ID on this server or a local address")):
        raise ValueError("Missing Chrowen profile importer or source link")
    if b"package:chrowen_generated/dart_plugin_registrant.dart" not in app:
        raise ValueError("Missing portable Flutter plugin registration URI")
    if binaries["data/flutter_assets/assets/icon.svg"].read_bytes() != (HERE / "mark.svg").read_bytes():
        raise ValueError("Missing self-host application mark")
    for file in binaries.values():
        if not file.is_file() or file.stat().st_size == 0:
            raise ValueError(f"Missing release input: {file}")
        verify_portable(file, root)

def collect(root):
    out = root / "flutter/build/windows/x64/runner/Release"
    native = root / "target/release"
    entries = {n: out / n for n in DLLS | {RUNNER, "data/icudtl.dat", "data/app.so", "data/flutter_assets/NOTICES.Z"}}
    # A Flutter build can finish before the Rust build. Use Cargo's final outputs.
    entries["librustdesk.dll"] = native / "librustdesk.dll"
    entries["dylib_virtual_display.dll"] = native / "deps/dylib_virtual_display.dll"
    entries["LICENSE.txt"] = root / "LICENCE"
    entries["使用说明.txt"] = HERE / "使用说明.txt"
    for f in (out / "data/flutter_assets").rglob("*"):
        if f.is_file():
            name = f.relative_to(out).as_posix()
            if (not f.resolve().is_relative_to(out) or f.suffix.lower() in
                {".toml", ".log", ".pfx", ".pem", ".key", ".pdb", ".env", ".ini", ".exe", ".dll"}):
                raise ValueError(f"Unexpected Flutter asset: {name}")
            entries[name] = f
    verify(entries, root)
    return dict(sorted(entries.items()))

def setup(entries, output, makensis):
    install = ["!macro InstallChrowen"]
    remove = ["!macro RemoveChrowen"]
    directories = set()
    for name, path in entries.items():
        dest = Path(name)
        if any(c in str(path) for c in ('$', '"', '\n', '\r')):
            raise ValueError("Use simple local build paths for NSIS")
        directory = "$INSTDIR" if dest.parent == Path(".") else f"$INSTDIR\\{dest.parent}"
        install.extend([f'SetOutPath "{directory}"', f'File "/oname={dest.name}" "{path}"'])
        remove.append(f'Delete "$INSTDIR\\{dest}"')
        directories.update(parent for parent in dest.parents if parent != Path("."))
    for directory in sorted(directories, key=lambda d: (-len(d.parts), str(d))):
        remove.append(f'RMDir "$INSTDIR\\{directory}"')
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8-sig", suffix=".nsh",
                                     dir=output, delete=False) as stream:
        manifest = Path(stream.name)
        stream.write("\n".join(install + ["!macroend"] + remove + ["!macroend", ""]))
    exe = output / f"{NAME}-Setup.exe"
    try:
        subprocess.run([str(makensis), "/V2", "/INPUTCHARSET", "UTF8",
                        f"/DOUTPUT={exe}", f"/DFILES={manifest}", str(HERE / "setup.nsi")], check=True)
    finally:
        manifest.unlink(missing_ok=True)
    return exe

def package(root, output, makensis):
    entries = collect(root)
    output.mkdir(parents=True, exist_ok=True)
    archive = output / f"{NAME}.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=7) as z:
        for name, path in entries.items():
            z.write(path, f"{NAME}/{name}")
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None or len(z.namelist()) != len(entries):
            raise ValueError("ZIP integrity check failed")
    files = [archive]
    if makensis:
        files.append(setup(entries, output, makensis))
    for path in files:
        verify_portable(path, root)
    checksums = "".join(f"{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}\n" for f in files)
    (output / "SHA256SUMS").write_text(checksums, encoding="ascii", newline="\n")
    print(checksums)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--makensis", type=Path)
    args = parser.parse_args()
    package(args.source.resolve(), args.output.resolve(), args.makensis)
