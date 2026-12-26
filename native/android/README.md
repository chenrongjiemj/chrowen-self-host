# 辰远自托管 2.0.1 · Android ARM64

独立 Android 主控端，应用 ID 为 `cn.chenr.chrowen.selfhost`，Android 6.0 及以上，ARM64。账号版与自托管版可以共存，设置、密钥和更新通道互不共享。安装后先导入自建服务器的连接配置，核对 IP 和服务器公钥后保存。相机仅用于扫码，可以改用粘贴。连接时仍需要被控电脑授权。手机不提供被控、开机自启、录屏服务或无障碍服务。

首次配置可扫描官网向导生成的配置二维码，或粘贴安装脚本输出的 `CHROWEN2|服务器IPv4|服务器公钥`。信令与中继端口为 21116 和 21117。切换服务器前请检查并清除无需保留的连接记录和已记住的密码。不同服务器可能分配相同设备 ID，上游在同一应用内按设备 ID 保存记录。

服务器选择仅作用于远程桌面的信令、中继与授权流程。客户端会拒绝带 `@public` 等跨服后缀的设备 ID。上游库在探测 IPv6 网络时可能访问公共 STUN 服务。需在完全封闭网络中运行时，请在部署前验证出站策略和实际网络行为。

## 源码和构建输入

- [RustDesk 1.5.3 源码](https://github.com/rustdesk/rustdesk/tree/95cca3f661f635b3cc85c04935fe8d96d8f432ef) 提供 Flutter 客户端、Kotlin 文件访问桥和 Protobuf 定义。准备脚本只导出固定提交，在新目录内打补丁，不读上游工作树中的本地设置。
- [官方 ARM64 发布包](https://github.com/rustdesk/rustdesk/releases/download/1.5.3/rustdesk-1.5.3-aarch64-signed.apk) 仅用于提取未修改的 `librustdesk.so` 和 `libc++_shared.so`。可对照[原生构建流程](https://github.com/rustdesk/rustdesk/tree/95cca3f661f635b3cc85c04935fe8d96d8f432ef/.github/workflows)和 [hbb_common](https://github.com/rustdesk/hbb_common/tree/fae47e024dd83cef6aaecde0aa7d11731df11649)。本目录的默认流程不编译 Rust。
- [rustls-platform-verifier-android 0.1.1](https://static.crates.io/crates/rustls-platform-verifier-android/rustls-platform-verifier-android-0.1.1.crate) 提供接入 Android 证书校验的 Maven 依赖。`prepare.py` 校验两个下载文件及桥接文件的 SHA-256，不匹配时停止。
- 原生核心保留上游内置默认值。`../shared/bootstrap.dart` 在 Android `mainInit` 探测前设置私有目录并写入与回读自建配置。没有有效配置时，信令和中继分别指向 `127.0.0.1:21116` 与 `127.0.0.1:21117`，初始化失败时拦截进入会话。原生启动入口 `Java_ffi_FFI_onAppStart` 只初始化 Android 存储和 TLS。上游账号、升级和深链接入口未接入本版本。
- 客户端改动按上游 AGPL-3.0 发布。对应源码见[客户端目录](https://github.com/chenrongjiemj/chrowen-self-host/tree/clients-2.0.1/native)。重新分发时请提供与分发包匹配的完整对应源码、构建脚本和许可。

## 从独立目录构建

需要 Python 3.11+、Git、Flutter 3.24.5（Dart 3.5.4）、JDK 17、Android SDK Platform 36、Build Tools 36.0.0，接受 SDK 条款，配置好 `JAVA_HOME` 和 `ANDROID_HOME`。首次构建需要下载 Flutter、Gradle 8.11.1、AGP 8.10.1 和 Maven 依赖。以下 Bash 命令从项目根目录执行，构建输出和自备签名文件放在仓库外。

```bash
set -eu
work="$(mktemp -d)"
mkdir "$work/cache"
git clone --depth 1 --branch 1.5.3 https://github.com/rustdesk/rustdesk.git "$work/upstream"
curl -fL https://github.com/rustdesk/rustdesk/releases/download/1.5.3/rustdesk-1.5.3-aarch64-signed.apk \
  -o "$work/cache/rustdesk-1.5.3-aarch64-signed.apk"
curl -fL https://static.crates.io/crates/rustls-platform-verifier-android/rustls-platform-verifier-android-0.1.1.crate \
  -o "$work/cache/rustls-platform-verifier-android-0.1.1.crate"
python3 native/android/prepare.py "$work/upstream" "$work/cache" "$work/core"
```

自有签名需使用别名 `chrowen-oss` 且密钥和密钥库使用同一密码。首次本地试用可在私有目录单独生成一份测试密钥。请保管好自己的密钥，后续安装覆盖更新需要原签名。下面的命令只用于创建新的测试密钥。

```bash
export CHROWEN_OSS_KEYSTORE="$work/local-test.p12"
keytool -genkeypair -keystore "$CHROWEN_OSS_KEYSTORE" -storetype PKCS12 \
  -alias chrowen-oss -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=Chrowen Self Host Test"
```

已有密钥时先令 `CHROWEN_OSS_KEYSTORE` 指向其绝对路径，跳过生成步骤。避免将口令写进仓库或命令历史。

```bash
read -rsp '本地签名密码 ' CHROWEN_OSS_PASSWORD
echo
export CHROWEN_OSS_PASSWORD
map_helper="$PWD/native/android/prepare.py"
(
  cd "$work/core/flutter"
  flutter pub get --enforce-lockfile
  python3 "$map_helper" --map-registrant .
  flutter build apk --release --no-pub --target-platform android-arm64 --split-per-abi
)
unset CHROWEN_OSS_PASSWORD
apk="$work/core/flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
python3 native/android/verify.py "$apk" "$work/cache"
echo "$apk"
```

`--map-registrant` 为 Flutter 自动生成的插件注册文件添加 `package:` 地址，避免将本地目录写入 AOT。每次执行 `flutter pub get` 后都要重新映射，随后使用 `--no-pub`。如果切换已有工程，建议在获取依赖前先执行 `flutter clean`，以免复用旧的编译结果。

Android 校验脚本检查包名、版本（ARM64 版本码 202001）、标签、权限、禁用组件、原生库原文、插件注册地址、本地路径、签名和 16 KB ZIP 对齐。不同签名和构建环境下 APK 散列会不同。静态检查不能替代设备验收。真机至少验证首次离线启动、扫码与粘贴、换网重连、横竖屏切换、传输文件、被控端拒绝授权以及重启后配置保留。

## 可选 · 单独重建桥接文件

正常编译直接使用 `bridge/generated_bridge*.dart`。它们由固定的 Rust 源码生成，生成工具依赖单独固定在 `bridge/pubspec.lock`，应用依赖在 `flutter.pubspec.lock`。如需审核，可在 Linux x86_64、Dart 3.5.4、Cargo 和 rustfmt 1.88.0、libclang-16-dev、libc6-dev 下执行以下命令。脚本通过 `cargo metadata --no-deps` 读取实际项目位置并补上旧版生成器要求的根包 ID，无需解析多媒体库依赖。

```bash
git -C "$work/upstream" submodule update --init libs/hbb_common
curl -fL https://github.com/fzyzcjy/flutter_rust_bridge/releases/download/v1.80.1/flutter_rust_bridge_codegen-x86_64-unknown-linux-gnu-v1.80.1.tgz \
  -o "$work/frb.tgz"
echo "20c97979ececa378db89b0bdf641e60702e3c00af3779ffadb5ad21f5782c0db  $work/frb.tgz" | sha256sum -c -
mkdir "$work/frb"
tar -xf "$work/frb.tgz" -C "$work/frb"
export PATH="$(dirname "$(find "$work/frb" -type f -name flutter_rust_bridge_codegen -print -quit)"):$PATH"
bash native/android/bridge/regenerate.sh "$work/upstream" "$work/check-bridge"
```
