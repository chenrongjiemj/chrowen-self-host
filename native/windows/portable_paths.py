# SPDX-License-Identifier: AGPL-3.0-only
"""Use portable source names during compilation. Never edit binaries or shared caches."""
import argparse
import json
import os
import re
from pathlib import Path
import shutil
import subprocess

KCP_REV = "git+https://github.com/rustdesk-org/kcp-sys?branch=rustdesk-patches#938eda3e5e9757a612385503af7a6cb1189b2cdd"
OPUS_REV = "git+https://github.com/rustdesk-org/magnum-opus#588c6e1f9ed50c3a01fa64f3bd3e7cdb0378a114"


def prepare_opus(root, manifest):
    # The hardened codec keeps __FILE__ strings in release builds. Recompile
    # vcpkg's patched source with portable diagnostics, leaving hardening enabled.
    trees = Path(os.environ["VCPKG_ROOT"]) / "buildtrees/opus"
    sources = list((trees / "src").glob("v1.5.2-*.clean"))
    if len(sources) != 1:
        raise RuntimeError("Build the pinned opus port from source with vcpkg first")
    dest = root / ".chrowen-opus"
    shutil.copytree(Path(manifest).parent, dest, ignore=shutil.ignore_patterns(".git"))
    source = dest / "codec"
    shutil.copytree(sources[0], source)
    for p in source.rglob("*"):
        if p.suffix in (".c", ".h") and p.is_file():
            label = f'#line 1 "opus/{p.relative_to(source).as_posix()}"\n'
            p.write_bytes(label.encode("ascii") + p.read_bytes().removeprefix(b"\xef\xbb\xbf"))
    script = dest / "build.rs"
    text = script.read_text(encoding="utf-8")
    line = 'path.join("lib").to_str().unwrap()'
    if text.count(line) != 2:
        raise RuntimeError("Unexpected magnum-opus build input")
    script.write_text(text.replace(line, 'concat!(env!("CARGO_MANIFEST_DIR"), "/compiled")', 1),
                      encoding="utf-8", newline="\n")
    # Reuse the pinned release build plan and generated config.h. Calling MSVC
    # directly avoids re-running configuration probes for a different target.
    plan = trees / "x64-windows-static-rel"
    ninja = (plan / "build.ninja").read_text(encoding="utf-8").replace("\\", "/")
    files = re.findall(r"^build CMakeFiles/opus\.dir/([a-zA-Z0-9_./-]+\.c)\.obj:", ninja, re.M)
    defines = set(re.findall(r"^  DEFINES = (.*)$", ninja, re.M))
    if (len(files) != 149 or len({Path(f).stem.lower() for f in files}) != len(files)
            or any(".." in Path(f).parts or Path(f).is_absolute() for f in files)
            or len(defines) != 1 or "-DENABLE_HARDENING" not in next(iter(defines)).split()):
        raise RuntimeError("Expected pinned Opus 1.5.2 x64 release build plan")
    macros = next(iter(defines)).split()
    if not all(re.fullmatch(r"-D[A-Za-z0-9_]+", m) for m in macros):
        raise RuntimeError("Unexpected compiler definitions in Opus build plan")
    build = dest / "compiled"
    build.mkdir()
    shutil.copyfile(plan / "config.h", build / "config.h")
    includes = ["/I" + d for d in ("include", "../compiled", ".", "dnn", "celt", "silk", "silk/float")]
    subprocess.run(["cl.exe", "/nologo", "/c", "/MP8", "/utf-8", "/DWIN32", "/D_WINDOWS",
                    "/MT", "/O2", "/Oi", "/Gy", "/DNDEBUG", "/std:c11", "/GS",
                    "/Fo..\\compiled\\", *macros, *includes, *files], cwd=source, check=True)
    subprocess.run(["lib.exe", "/nologo", "/OUT:opus.lib", *(Path(f).stem + ".obj" for f in files)],
                   cwd=build, check=True)
    if not (build / "opus.lib").is_file():
        raise RuntimeError("Missing rebuilt Opus archive")


def prepare_kcp(root, offline):
    # KCP assertions include the wide-string expansion of __FILE__ on MSVC.
    # Remap that source name without disabling assertions or editing Cargo's checkout.
    metadata = subprocess.check_output([
        "cargo", "metadata", "--format-version", "1", "--frozen" if offline else "--locked",
        "--filter-platform", "x86_64-pc-windows-msvc", "--features", "flutter",
    ], cwd=root)
    packages = [p for p in json.loads(metadata)["packages"]
                if p["name"] == "kcp-sys" and p["source"] == KCP_REV]
    if len(packages) != 1:
        raise RuntimeError("Expected pinned kcp-sys dependency")
    src = Path(packages[0]["manifest_path"]).parent
    dest = root / ".chrowen-kcp"
    dest.mkdir()
    for name in ("src", "Cargo.toml", "build.rs", "LICENSE", "README.md", "wrapper.h", "kcp"):
        path = src / name
        if path.is_dir():
            shutil.copytree(path, dest / name, ignore=shutil.ignore_patterns(".git"))
        else:
            shutil.copyfile(path, dest / name)
    file = dest / "kcp/ikcp.c"
    file.write_bytes(b'#line 1 "kcp/ikcp.c"\n' + file.read_bytes())
    codecs = [p for p in json.loads(metadata)["packages"]
              if p["name"] == "magnum-opus" and p["source"] == OPUS_REV]
    if len(codecs) != 1:
        raise RuntimeError("Expected pinned magnum-opus dependency")
    prepare_opus(root, codecs[0]["manifest_path"])


GPU_SOURCES = r'''
# Build the same plugin with a portable __FILE__ in diagnostic messages.
set(chrowen_gpu flutter_gpu_texture_renderer_plugin)
get_target_property(chrowen_gpu_dir ${chrowen_gpu} SOURCE_DIR)
get_target_property(chrowen_sources ${chrowen_gpu} SOURCES)
list(FILTER chrowen_sources EXCLUDE REGEX "(^|/)d3d11_output[.]cpp$")
file(READ "${chrowen_gpu_dir}/d3d11_output.cpp" chrowen_cpp)
set(chrowen_output "${CMAKE_CURRENT_BINARY_DIR}/chrowen-d3d11.cpp")
file(WRITE "${chrowen_output}" "#line 1 \"d3d11_output.cpp\"\n${chrowen_cpp}")
list(APPEND chrowen_sources "${chrowen_output}")
set_property(TARGET ${chrowen_gpu} PROPERTY SOURCES "${chrowen_sources}")
target_include_directories(${chrowen_gpu} PRIVATE "${chrowen_gpu_dir}")
'''

CURSOR_SOURCES = r'''
# The pinned cursor plugin's placeholder loads a PNG from a developer's desktop.
# Use the same standard cursor as its constructor and resetCursor implementation.
set(chrowen_cursor flutter_custom_cursor_plugin)
get_target_property(chrowen_cursor_dir ${chrowen_cursor} SOURCE_DIR)
file(READ "${chrowen_cursor_dir}/flutter_custom_cursor_plugin.cpp" chrowen_cursor_cpp)
string(REGEX REPLACE "::LoadCursorFromFileA[(]\"[^\"]+mouse[.]png\"[)]"
       "::LoadCursor(NULL, IDC_ARROW)" chrowen_clean_cursor "${chrowen_cursor_cpp}")
if(chrowen_clean_cursor STREQUAL chrowen_cursor_cpp)
  message(FATAL_ERROR "Unexpected cursor plugin source")
endif()
set(chrowen_output "${CMAKE_CURRENT_BINARY_DIR}/chrowen-cursor.cpp")
file(WRITE "${chrowen_output}" "${chrowen_clean_cursor}")
set_property(TARGET ${chrowen_cursor} PROPERTY SOURCES "${chrowen_output}")
target_include_directories(${chrowen_cursor} PRIVATE "${chrowen_cursor_dir}")
'''


def prepare_flutter(root):
    # The Flutter compiler resolves package URIs before falling back to file:///.
    # Keep the generated registrant at its normal location and give it a package name.
    config = root / "flutter/.dart_tool/package_config.json"
    data = json.loads(config.read_text(encoding="utf-8"))
    generated = {"name": "chrowen_generated", "rootUri": "flutter_build/",
                 "packageUri": "./", "languageVersion": "3.5"}
    if generated not in data["packages"]:
        data["packages"].append(generated)
        config.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8", newline="\n")
    cmake = root / "flutter/windows/CMakeLists.txt"
    text = cmake.read_text(encoding="utf-8")
    anchor = "include(flutter/generated_plugins.cmake)\n"
    if text.count(anchor) != 1:
        raise RuntimeError("Unexpected Flutter CMake input")
    for snippet in (GPU_SOURCES, CURSOR_SOURCES):
        if snippet not in text:
            text = text.replace(anchor, anchor + snippet)
    cmake.write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("stage", choices=["cargo", "flutter"])
    cli.add_argument("source", type=Path)
    cli.add_argument("--offline", action="store_true")
    args = cli.parse_args()
    if args.stage == "cargo":
        prepare_kcp(args.source.resolve(), args.offline)
    else:
        prepare_flutter(args.source.resolve())
