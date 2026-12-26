# 辰远自托管 2.0.1 · Windows x64

支持 Windows 10 / 11 x64。便携版与安装版使用同一个 ChrowenSelfHost.exe 和同一份 Flutter、Rust 原生库。EXE 采用 NSIS 当前用户安装，包含开始菜单、桌面快捷方式和卸载入口。无需创建 Windows 服务。卸载仅移除本版本安装清单中的文件，保留用户配置。

## 连接

在两端分别导入部署程序输出的完整 CHROWEN2 配置行，核对 IP 和公钥。保存后使用被控端设备 ID 发起远程桌面或文件传输，按对方设置输入访问密码或等待对方确认。未导入时不会注册到 RustDesk 公共 ID 服务器。更换服务器前请先结束会话，清理旧的记住密码和历史记录，避免不同服务器上的同号设备混淆。详见 [使用说明](使用说明.txt)。

- 采用独立应用标识 ChrowenSelfHost，不安装账号版服务，不读取账号版登录凭据。保留上游设备认证与授权，未内置密码、服务器或私钥。
- 只使用明确导入的 ID 服务器。禁用通过文件名导入和 ID@server 覆盖。保留上游直连和网络探测机制，可能产生 STUN 等连通性探测流量。服务端 IP 和公钥需要来自可信渠道。
- 关闭原版账号、内置安装和上游检查更新。只从本项目发布页手动更新。当前用户环境下，锁屏前登录、系统安全桌面、UAC 和重启后的无人值守不属于本包的支持范围。
- 打包脚本不含签名凭据，输出默认无 Authenticode 签名。发布后应核对独立来源提供的文件 SHA-256。

## 构建输入

在 Windows 10/11 x64 的 Visual Studio 2022 x64 Developer PowerShell 中执行。准备 PowerShell 7、Python 3.10+、Git、CMake、Windows SDK、MSVC C++ 桌面工具、Rust 1.88.0 x86_64-pc-windows-msvc、LLVM 15.0.6、Flutter 3.24.5 / Dart 3.5.4。需要生成安装版时另备 NSIS 3.13。Flutter 插件要求当前用户可在构建目录创建符号链接。为避免嵌套依赖路径过长，请使用较短的工作目录。

以下命令从自托管仓库的 native/windows 目录执行。使用专门的工作目录和一次性 Flutter SDK 副本。请勿对日常安装的 Flutter SDK 打补丁。以下三个源码固定提交也是本包的开源依赖清单。

~~~powershell
$w = 'C:\cr-build'
New-Item -Path $w -ItemType Directory -ErrorAction Stop
$core = Join-Path $w 'core'
git -c core.autocrlf=false clone --no-checkout https://github.com/rustdesk/rustdesk.git $core
git -C $core -c core.autocrlf=false checkout --detach 95cca3f661f635b3cc85c04935fe8d96d8f432ef
git -C $core -c core.autocrlf=false submodule update --init --recursive libs/hbb_common
if ((git -C "$core\libs\hbb_common" rev-parse HEAD) -ne 'fae47e024dd83cef6aaecde0aa7d11731df11649') { throw 'hbb_common mismatch' }

$env:LIBCLANG_PATH = 'C:\Program Files\LLVM\bin'
$env:VCPKG_ROOT = Join-Path $w 'vcpkg'
git clone --no-checkout https://github.com/microsoft/vcpkg.git $env:VCPKG_ROOT
git -C $env:VCPKG_ROOT checkout --detach 9e593bb18ea69cc5095e012465dcd675a822ed0d
& "$env:VCPKG_ROOT\bootstrap-vcpkg.bat" -disableMetrics
& "$env:VCPKG_ROOT\vcpkg.exe" install --classic opus --no-binarycaching --triplet=x64-windows-static "--overlay-ports=$core\res\vcpkg"
& "$env:VCPKG_ROOT\vcpkg.exe" install --classic aom libvpx libyuv libjpeg-turbo --triplet=x64-windows-static "--overlay-ports=$core\res\vcpkg"
~~~

使用固定 Flutter 3.24.5 SDK（dec2ee5c1f98f8e84a7d5380c05eb8a3d0a81668）。先预取标准 Windows 组件，再应用 RustDesk 的 Flutter 补丁和引擎。上游引擎链接使用浮动标签，必须校验 SHA-256。遇到摘要变化时应从可信归档取得匹配的旧版本。

~~~powershell
$flutter = Join-Path $w 'flutter'
git clone --branch 3.24.5 --depth 1 https://github.com/flutter/flutter.git $flutter
$env:Path = "$flutter\bin;$env:Path"
flutter --no-version-check precache --windows
git -C $flutter apply "$core\.github\patches\flutter_3.24.4_dropdown_menu_enableFilter.diff"
$engine = Join-Path $w 'windows-x64-release.zip'
Invoke-WebRequest 'https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip' -OutFile $engine
if ((Get-FileHash $engine).Hash -ne 'ec8cabf36ee4ff24c8d98de25b00e70781eb03876265aee84d0fe554a110036e') { throw 'Engine digest mismatch' }
Expand-Archive -LiteralPath $engine -DestinationPath "$flutter\bin\cache\artifacts\engine\windows-x64-release" -Force
.\build.ps1 -Source $core -Output "$w\packages" -MakeNsis 'C:\Program Files (x86)\NSIS\makensis.exe'
~~~

只需要 ZIP 时省略 -MakeNsis。本机已经缓存完整 Cargo、Flutter 和 Pub 依赖时可加 -Offline。build.ps1 会修改传入的源码副本，第二次完整重建应传入新的干净副本。该脚本检查上游 Cargo.lock、flutter/pubspec.lock 和桥接输入，应用 Windows 和共享 Flutter 两层补丁，构建 software codec 的 flutter 特性及虚拟显示辅助库，再调用 package.py 校验并封装。实际输出受工具链、路径、编译时间戳等影响，SHA-256 用于核对一次发布的文件。

### 构建路径

Rust 构建使用相对的诊断路径和 PDB 文件名，采用 ThinLTO 和 8 个代码生成单元。portable_paths.py 在构建副本中处理 KCP 和 GPU 插件的源码标识，为 Flutter 自动生成的插件注册文件分配 package URI，并把光标插件中指向上游开发者桌面图片的示例调用改为使用系统箭头。构建保留断言和插件注册逻辑，不修改共享依赖缓存或编译好的可执行文件。打包时扫描构建目录和用户目录，发现匹配的本机路径即停止。

Opus 硬化检查也会记录源码文件名。请保留 vcpkg 的 buildtrees/opus 目录。脚本使用固定版本 Opus 1.5.2 的构建清单和 config.h，在副本中为诊断消息指定相对文件名，使用 MSVC 重新编译 149 个 C 文件。若只还原了二进制缓存，请在新的 vcpkg 工作目录中按上述命令从源码安装 Opus。

## 桥接生成与许可

bridge 目录包含上游 Linux 流程生成的四个 Windows 构建输入。使用 flutter_rust_bridge_codegen 1.80.1、LLVM 16 和独立 Dart 生成器项目，输入为未经修改的 src/flutter_ffi.rs。build.ps1 中记录每个文件的 SHA-256。项目按 LF 签出。若重生成，先在 Linux 工作副本执行如下命令，输出同名文件替换 bridge 中对应的源码并核对摘要与 API。

~~~bash
mkdir -p /tmp/cr-frb/lib
cat >/tmp/cr-frb/pubspec.yaml <<'YAML'
name: chrowen_bridge_generator
publish_to: none
environment:
  sdk: ">=3.3.0 <4.0.0"
dependencies:
  ffi: 2.1.3
  flutter_rust_bridge: 1.80.1
  freezed_annotation: 2.4.4
dev_dependencies:
  ffigen: 8.0.2
  build_runner: 2.4.13
  freezed: 2.5.7
YAML
(cd /tmp/cr-frb && dart pub get)
flutter_rust_bridge_codegen --rust-input "$PWD/src/flutter_ffi.rs" \
  --dart-output /tmp/cr-frb/lib/generated_bridge.dart --dart-root /tmp/cr-frb \
  --c-output "$PWD/flutter/macos/Runner/bridge_generated.h" --llvm-path /usr/lib/llvm-16
~~~

生成结果位于 src/bridge_generated*.rs 和 /tmp/cr-frb/lib/generated_bridge*.dart。更改 FFI 后需要同步更新四个文件并复核 ABI。未改 FFI 时优先使用已校验的随附源码。

RustDesk OSS、hbb_common、相应桥接与本目录的辰远修改按 AGPL-3.0 分发。包内 LICENSE.txt 来自固定上游的 LICENCE，Flutter 依赖声明位于 data/flutter_assets/NOTICES.Z，Rust 和原生依赖版本及其许可可由固定 Cargo.lock 与 vcpkg 提交追溯。保留上游贡献者署名。辰远的 mark.svg 与应用图标由本项目提供。
