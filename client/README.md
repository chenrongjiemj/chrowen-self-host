# 辰远自托管 2.0 客户端

在 [客户端发布页](https://github.com/chenrongjiemj/chrowen-self-host/releases/tag/clients-2.0.1) 下载安装包。Windows x64 解压整个文件夹并打开 ChrowenSelfHost.exe。Android ARM64 安装 APK，仅作为控制端。两端均在首页粘贴服务器输出的配置行，核对服务器 IP、公钥并保存。手机还可以在「扫码导入」里扫描部署向导生成的二维码。切换前结束当前会话，使用服务器按钮导入另一份配置。

设备 ID 用于寻址。请在目标电脑上同意本次连接或输入它的访问密码。

## 其他系统或已有 RustDesk 客户端

在两台设备上使用同一台自托管服务器。也可使用 [RustDesk 官方客户端](https://github.com/rustdesk/rustdesk/releases/tag/1.5.3)。辰远账号版的登录和设备授权保持独立。

1. 复制服务器安装完成时输出的整行 `CHROWEN2|IPv4|公钥`，粘贴到部署向导。只使用自己信任的服务器，核对 IP 与终端输出的公钥。向导用的是 `id_ed25519.pub`，请保管好服务器上的私钥。
2. 如已有 RustDesk 配置，先在「ID/中继服务器」对话框右上角选择「导出服务器配置」并另存。导入会写入网络设置，切换服务器时原账号可能退出。
3. 点击向导的「复制客户端配置」。在两台设备上分别执行下列操作，导入向导转换好的客户端配置，核对字段后确认。

| 设备 | 导入位置 |
| --- | --- |
| Windows / Linux / macOS | 设置 → 网络 → 按需解锁网络设置 → ID/中继服务器 → 右上角剪贴板图标「导入服务器配置」 |
| Android / iOS | 设置 → ID/中继服务器 → 右上角剪贴板图标。也可用 RustDesk「设置」右上角的扫码按钮扫描向导的配置二维码。 |

手动填入时，ID 服务器为 `IPv4:21116`，中继服务器为 `IPv4:21117`（iOS 无此栏），API 服务器留空，Key 填公钥并保留末尾的等号。

两端就绪后，在控制端输入被控端显示的设备 ID 发起连接。由被控方确认会话，或使用对方提供的访问密码。配置码只包含服务器地址和公钥，不授予设备访问权限。

## Windows x64 便携方式

从 [RustDesk 1.5.3 发布页](https://github.com/rustdesk/rustdesk/releases/tag/1.5.3) 下载 `rustdesk-1.5.3-x86_64.exe`。在部署向导里选择这个文件，浏览器在本地比对大小和 SHA-256 后生成一个带配置的新文件名，保留原始 EXE 的全部字节。文件名含可还原的服务器地址和公钥。

保留新文件名，亲自运行副本。若已装有 RustDesk 或正在使用其他服务器，优先按上文导入，并核对网络设置。网页不执行文件，不申请系统提权，也不配置无人值守访问。换用其他版本时可直接复制配置导入。

## 集成与测试

```js
import { parseProfile, prepareWindowsCopy } from './profile.js'

const profile = parseProfile(serverLine, expectedIp)
// profile.config 供剪贴板导入，profile.qrText 供 RustDesk 内置扫码器使用。
const renamedFile = await prepareWindowsCopy(selectedFile, profile)
```

配置转换无需联网。文件校验需要 HTTPS 或 localhost 下的 Web Crypto。使用 Node.js 22.12 及以上版本，在自托管工程根目录运行 `node --test client/profile.test.mjs`。

兼容依据为 RustDesk 1.5.3 的 [ServerConfig](https://github.com/rustdesk/rustdesk/blob/1.5.3/flutter/lib/common.dart#L2961-L3013)、[手机扫码导入](https://github.com/rustdesk/rustdesk/blob/1.5.3/flutter/lib/mobile/pages/scan_page.dart#L149-L166) 和 [Windows 文件名解析](https://github.com/rustdesk/rustdesk/blob/1.5.3/src/custom_server.rs)。升级 Windows 版本时，请同步核对官方发布资产、大小和摘要，复测改名副本。
