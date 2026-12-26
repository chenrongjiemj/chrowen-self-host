# SPDX-License-Identifier: AGPL-3.0-only
"""Prepare only the Android controller from pinned upstream sources.
No files from the account client or a local signing configuration are used.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import xml.etree.ElementTree as ET
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
UPSTREAM = "95cca3f661f635b3cc85c04935fe8d96d8f432ef"
APK = "rustdesk-1.5.3-aarch64-signed.apk"
APK_HASH = "6b3aca1a7e68c3f80e5abe7ec3bea3e5ff445a03cf77131ff79a1ee4270288ff"
CRATE = "rustls-platform-verifier-android-0.1.1"
BRIDGE = {
    "generated_bridge.dart": "ca946acb4d43242a982a0d6f87d77ee3c18699389b1e96efa97f956433bc716a",
    "generated_bridge.freezed.dart": "5c41889f95d46ef4b57eba34fc4c29b51e76efaada2abf51e6c0cbbc112ae3d4",
}
LABEL = "辰远自托管"
PACKAGE = "cn.chenr.chrowen.selfhost"


def verified(file, digest):
    data = file.read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Unexpected SHA-256: {file}")
    return data


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data.encode("utf-8") if isinstance(data, str) else data)


def edit(path, *replacements):
    data = path.read_text(encoding="utf-8")
    for pattern, replacement in replacements:
        data, count = re.subn(pattern, replacement, data, flags=re.S)
        if count != 1:
            raise ValueError(f"Expected one match in {path.name} for {pattern}, got {count}")
    write(path, data)


def extract(tar, destination, prefix="", exclude=()):
    for item in tar:
        if not item.isfile() or not item.name.startswith(prefix):
            continue
        part = item.name.removeprefix(prefix)
        if part.startswith(exclude):
            continue
        out = (destination / part).resolve()
        if not out.is_relative_to(destination):
            raise ValueError(item.name)
        write(out, tar.extractfile(item).read())


def prepare_source(upstream, cache, out):
    source = subprocess.check_output([
        "git", "-C", str(upstream), "archive", "--format=tar", UPSTREAM,
        "flutter", "libs/base/protos", "LICENCE",
    ])
    apk = verified(cache / APK, APK_HASH)
    crate = verified(cache / f"{CRATE}.crate", "f87165f0995f63a9fbeea62b64d10b4d9d8e78ec6d7d51fb2125fda7bb36788f")
    out.mkdir(parents=True, exist_ok=False)
    with tarfile.open(fileobj=io.BytesIO(source)) as tar:
        extract(tar, out, exclude=(
            "flutter/windows/", "flutter/linux/", "flutter/android/app/src/main/res/mipmap-",
        ))
    with tarfile.open(fileobj=io.BytesIO(crate)) as tar:
        extract(tar, out / ".chrowen-rustls" / "maven", prefix=f"{CRATE}/maven/")
    with ZipFile(io.BytesIO(apk)) as upstream_apk:
        for library in ("librustdesk.so", "libc++_shared.so"):
            target = out / "flutter/android/app/src/main/jniLibs/arm64-v8a" / library
            write(target, upstream_apk.read(f"lib/arm64-v8a/{library}"))
    for name, digest in BRIDGE.items():
        write(out / "flutter/lib" / name, verified(HERE / "bridge" / name, digest))


def controller_manifest(main):
    android = "http://schemas.android.com/apk/res/android"
    tools = "http://schemas.android.com/tools"
    ET.register_namespace("android", android)
    ET.register_namespace("tools", tools)
    a = "{" + android + "}"
    manifest = main / "AndroidManifest.xml"
    root = ET.parse(manifest).getroot()
    app = root.find("application")
    app.set(a + "label", "@string/app_name")
    app.set(a + "allowBackup", "false")
    app.set(a + "fullBackupContent", "@xml/chrowen_backup_rules")
    app.set(a + "dataExtractionRules", "@xml/chrowen_data_extraction_rules")
    for node in root.findall("uses-permission"):
        if node.get(a + "name").split(".")[-1] not in ("INTERNET", "ACCESS_NETWORK_STATE", "WAKE_LOCK"):
            node.set("{" + tools + "}node", "remove")
    root.insert(0, ET.Element("uses-permission", {a+"name": "android.permission.CAMERA"}))
    for feature in ("camera", "camera.any", "camera.autofocus"):
        root.insert(0, ET.Element("uses-feature", {
            a+"name": "android.hardware." + feature, a+"required": "false",
        }))
    for node in list(app):
        if node.tag in ("service", "receiver"):
            app.remove(node)
        elif node.tag == "activity":
            if node.get(a + "name") != ".MainActivity":
                app.remove(node)
                continue
            for intent in node.findall("intent-filter"):
                if intent.find("data") is not None:
                    node.remove(intent)
    ET.indent(root, space="    ")
    write(manifest, ET.tostring(root, encoding="utf-8", xml_declaration=True))
    edit(main / "kotlin/com/carriez/flutter_hbb/MainActivity.kt",
         (r'"init_service" -> \{.*?(?=\n +"start_capture")', '"init_service" -> result.success(false)'))
    for resource in (HERE / "xml").glob("*.xml"):
        write(main / "res/xml" / resource.name, resource.read_bytes())


def brand_resources(res):
    edit(res / "values/strings.xml", (">RustDesk<", f">{LABEL}<"))
    edit(res / "values/colors.xml", ("#FF0071FF", "#FF4361EE"))
    vector = (HERE / "mark.xml").read_text(encoding="utf-8")
    write(res / "drawable/chrowen_mark.xml", vector)
    write(res / "mipmap/ic_stat_logo.xml", vector)
    write(res / "mipmap/ic_launcher.xml", vector.replace("<group",
          '<path android:fillColor="#FFFFFF" android:pathData="M0,0h64v64h-64z"/>\n    <group'))
    write(res / "mipmap-anydpi-v26/ic_launcher.xml", """
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@android:color/white"/>
    <foreground>
        <inset android:drawable="@drawable/chrowen_mark" android:inset="14%"/>
    </foreground>
</adaptive-icon>""")
    for folder in ("drawable", "drawable-v21"):
        write(res / folder / "launch_background.xml", """
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@android:color/white"/>
    <item android:drawable="@drawable/chrowen_mark" android:width="76dp"
          android:height="76dp" android:gravity="center"/>
</layer-list>""")


def configure_build(flutter):
    edit(flutter / "pubspec.yaml", (r"version: 1\.5\.3\+71", "version: 2.0.1+200001"))
    lock = HERE / "flutter.pubspec.lock"
    if lock.exists():
        write(flutter / "pubspec.lock", lock.read_bytes())
    edit(flutter / "android/app/build.gradle",
         (r"String findRustlsPlatformVerifierMavenDir\(\) \{.*?\n\}", """String findRustlsPlatformVerifierMavenDir() {
    return new File(rootProject.projectDir, '../../.chrowen-rustls/maven').canonicalPath
}"""),
         (r'applicationId "com\.carriez\.flutter_hbb"', f'applicationId "{PACKAGE}"'),
         ("minSdkVersion 22", "minSdkVersion 23"),
         (r"def keystoreProperties = .*?\n\}", ""),
         (r"keyAlias keystoreProperties.*?storePassword keystoreProperties\['storePassword'\]", """keyAlias 'chrowen-oss'
        keyPassword System.getenv('CHROWEN_OSS_PASSWORD')
        storeFile file(System.getenv('CHROWEN_OSS_KEYSTORE'))
        storePassword System.getenv('CHROWEN_OSS_PASSWORD')"""))
    write(flutter / "android/gradle.properties", """org.gradle.jvmargs=-Xmx4096M -Dfile.encoding=UTF-8
org.gradle.workers.max=4
android.useAndroidX=true
android.enableJetifier=true
org.gradle.daemon=false
""")


def map_registrant(flutter):
    """Run after pub get, before flutter build --no-pub.

    Flutter 3.24 embeds the Dart plugin registrant URI in the AOT snapshot.
    A package alias lets Flutter generate a portable package: URI while the
    Dart compiler still reads the same generated registration code.
    """
    package_file = flutter.resolve() / ".dart_tool" / "package_config.json"
    config = json.loads(package_file.read_text(encoding="utf-8"))
    if config["configVersion"] != 2 or not any(
        p["name"] == "flutter_hbb" and p["rootUri"] == "../" for p in config["packages"]
    ):
        raise ValueError("Expected the Flutter client's own pub package_config.json")
    alias = {"name": "chrowen_generated", "rootUri": "flutter_build/",
             "packageUri": "./", "languageVersion": "3.5"}
    existing = [p for p in config["packages"] if p["name"] == alias["name"]]
    if existing == [alias]:
        return
    if existing:
        raise ValueError("The plugin registrant package alias is already taken")
    config["packages"].append(alias)
    write(package_file, json.dumps(config, ensure_ascii=False, indent=2) + "\n")


def main():
    if sys.argv[1:2] == ["--map-registrant"]:
        parser = argparse.ArgumentParser(description=map_registrant.__doc__)
        parser.add_argument("flutter", type=Path)
        map_registrant(parser.parse_args(sys.argv[2:]).flutter)
        return
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("upstream", type=Path)
    parser.add_argument("cache", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    out = args.destination.resolve()
    prepare_source(args.upstream, args.cache, out)
    android_main = out / "flutter/android/app/src/main"
    controller_manifest(android_main)
    brand_resources(android_main / "res")
    configure_build(out / "flutter")
    subprocess.run([sys.executable, str(HERE.parent / "shared/apply.py"), str(out)], check=True)


if __name__ == "__main__":
    main()
