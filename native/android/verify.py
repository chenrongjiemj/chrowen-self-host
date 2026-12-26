# SPDX-License-Identifier: AGPL-3.0-only
"""Audit a Chrowen Self-Host ARM64 APK with the Android SDK and pinned inputs."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile

from prepare import LABEL, PACKAGE, APK, APK_HASH, verified


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--build-tools", type=Path,
                        default=Path(os.environ.get("ANDROID_HOME", "")) / "build-tools/36.0.0")
    args = parser.parse_args()
    windows = os.name == "nt"
    exe = ".exe" if windows else ""
    tools = args.build_tools

    def run(tool, *arguments):
        command = [str(tools / tool), *arguments, str(args.apk)]
        return subprocess.check_output(command).decode("utf-8", errors="replace")

    signer = run("apksigner.bat" if windows else "apksigner", "verify", "--verbose", "--print-certs")
    require("Verified using v2 scheme (APK Signature Scheme v2): true" in signer, "Missing v2 signature")
    run("zipalign" + exe, "-c", "-P", "16", "4")
    badging = run("aapt2" + exe, "dump", "badging")
    for marker in (f"package: name='{PACKAGE}'", "versionCode='202000'", "versionName='2.0.0'", f"application-label:'{LABEL}'",
                   "targetSdkVersion:'36'", "native-code: 'arm64-v8a'"):
        require(marker in badging, f"Incorrect APK metadata: {marker}")
    require(re.search(r"(?:minSdkVersion|sdkVersion):'23'", badging), "Unexpected minimum SDK")
    permissions = set(re.findall(r"uses-permission[^:]*: name='([^']+)'", badging))
    require({"android.permission.CAMERA", "android.permission.INTERNET"} <= permissions, "Missing permissions")
    for item in permissions:
        require(not item.startswith((
            "android.permission.MANAGE_EXTERNAL_STORAGE", "android.permission.RECORD_AUDIO",
            "android.permission.FOREGROUND_SERVICE", "android.permission.SYSTEM_ALERT_WINDOW",
            "android.permission.RECEIVE_BOOT_COMPLETED", "android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS",
        )), f"Unexpected controller permission: {item}")
    require(not re.search("uses-feature: name='android.hardware.camera", badging), "Camera must be optional")
    manifest = run("aapt2" + exe, "dump", "xmltree", "--file", "AndroidManifest.xml")
    for component in ("MainService", "InputService", "FloatingWindowService", "BootReceiver",
                      "PermissionRequestTransparentActivity", "android.permission.BIND_ACCESSIBILITY_SERVICE"):
        require(component not in manifest, f"Host component in manifest: {component}")
    require("com.carriez.flutter_hbb.MainActivity" in manifest, "JNI activity missing")
    verified(args.cache / APK, APK_HASH)
    with ZipFile(args.apk) as package, ZipFile(args.cache / APK) as official:
        # Smoke check against accidentally packaging a stock or account-based Flutter shell.
        shell = package.read("lib/arm64-v8a/libapp.so")
        for marker in (b"127.0.0.1:21116", b"127.0.0.1:21117", b"CHROWEN2|", b"Chrowen Self-Host",
                       b"Device history is saved by ID.", b"github.com/chenrongjiemj/chrowen-self-host"):
            require(marker in shell, f"Missing self-host UI marker: {marker}")
        for library in ("lib/arm64-v8a/librustdesk.so", "lib/arm64-v8a/libc++_shared.so"):
            require(package.read(library) == official.read(library), f"Native core changed: {library}")
        for member in package.namelist():
            require(not member.endswith((".p12", ".jks", ".keystore", "key.properties")), "Found signing material")
            if member.endswith((".so", ".dex")):
                require(b"gptyc." not in package.read(member), f"Account backend in {member}")
    print(next(line for line in badging.splitlines() if line.startswith("package:")))
    print(next(line for line in signer.splitlines() if "certificate SHA-256 digest:" in line))
    print("Permissions:", ", ".join(sorted(permissions)))
    print("SHA-256:", hashlib.sha256(args.apk.read_bytes()).hexdigest())
    print("APK metadata, native inputs, ZIP alignment and signature verified. Device tests separate.")


if __name__ == "__main__":
    main()
