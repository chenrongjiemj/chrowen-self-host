# 辰远自托管 2.0.1 客户端

[安装包与对应源码](https://github.com/chenrongjiemj/chrowen-self-host/releases/tag/clients-2.0.1) · [部署向导](https://gptyc.chenr.cn/self-host) · [兼容其他客户端](../client/README.md)

| 设备 | 作用 | 源码与构建 |
| --- | --- | --- |
| Windows 10/11 x64 | 控制电脑或在登录的桌面上接受远程协助 | [Windows](windows/README.md) |
| Android ARM64 | 从手机发起远控 | [Android](android/README.md) |

1. 先在 Linux 服务器完成部署。Windows 安装 EXE 或完整解压 ZIP 并运行 ChrowenSelfHost.exe。Android 使用 ARM64 APK。两个平台均为独立测试包，Windows 未签名，Android 使用测试签名。
2. 在双方粘贴安装器给出的 CHROWEN2 配置行。也可在向导生成二维码，用 Android 的「扫码导入」读取。对照终端核对 IP 和公钥，点「保存并继续」。看到配置保存成功后仍需等待设备就绪。
3. 保持目标电脑上的辰远自托管运行。控制端输入对方的设备 ID，通过对方确认或其提供的设备访问密码连接。分享服务器配置只设置了会合服务，不能代替设备授权。
4. 首次部署建议重启应用复查配置，再通过不同网络验证桌面、文件传输及断开。更换 IP 或公钥前先结束会话、移除记住的访问密码。上游本地设备记录使用设备 ID，两个服务器的 ID 有可能相同。

服务器配置与辰远账号版分开。自建服务器负责信令和中继。上游网络探测可能使用外部 STUN 服务。项目没有账号版云设备同步，也不使用其自动升级源。请从本项目获取匹配自托管版的更新。

## 构建与验证

对应源码包括 [RustDesk 1.5.3](https://github.com/rustdesk/rustdesk/tree/95cca3f661f635b3cc85c04935fe8d96d8f432ef)、[hbb_common](https://github.com/rustdesk/hbb_common/tree/fae47e024dd83cef6aaecde0aa7d11731df11649) 和本目录下的修改、图标、桥接源文件及构建脚本。发布页提供相同版本的源码压缩包。平台说明列出了外部依赖和重建方式。请使用干净的上游副本，勿对工作中的源码树应用脚本。

两个平台通过 shared/apply.py 接入统一的 Flutter 首次启动页和服务器设置。与网页互通的配置解析测试可以直接使用 Dart 运行。

```sh
dart native/shared/profile_test.dart
```

打包脚本不包含私钥。发布者需要自行签名。保留上游版权声明和本项目 [AGPL-3.0 许可证](../LICENSE)，分发修改后的程序时同时提供匹配版本的源码。

![电脑端导入配置](../video/desktop-ready.png)
![手机端导入配置](../video/mobile-ready.png)

## 发布前的路径检查

先在 `native` 目录执行 `python3 test_distribution.py`。用 `python3 verify_distribution.py --forbid /path/to/workspace client.zip phone.apk extracted-installer/` 检查三个交付物，可重复传入 `--forbid` 添加构建根目录和用户主目录。工具逐个读取文件并检查常见的绝对路径、Dart 插件注册器与构建目录，不输出命中的原始二进制内容。安装程序须先解包，另需比对安装载荷与便携版的文件哈希。路径检查不代替签名和完整性校验。
