# 辰远自托管 2.0

一台 Linux 服务器，两台装有辰远自托管的设备。用浏览器生成安装命令，再将同一份服务器配置导入电脑和手机。无需辰远账号、域名、Docker 或独立管理后台。

[在线部署](https://gptyc.chenr.cn/self-host) · [自托管客户端下载](https://github.com/chenrongjiemj/chrowen-self-host/releases/tag/clients-2.0.0) · [查看 79 秒视频](media/setup.mp4) · [配置客户端](client/README.md) · [安全与维护](SECURITY.md) · [开源许可](LICENSE)

![辰远自托管安装教程封面](media/poster.webp)

## 开始使用

已下载 **chrowen-self-host-2.0.0.zip** 的用户，请完整解压，双击根目录的 **index.html**。IP、配置行和二维码均在浏览器本地处理。向导不需要联网，服务器安装依赖和下载上游程序通常需要联网。直接从 Git 克隆的用户可按下文从源码构建，也可以用命令行安装。

1. 准备全新、使用 systemd 的 Ubuntu 22.04 / 24.04 或 Debian 12（x64、ARM64），使用 root 或有 sudo 权限的用户。准备 SSH 交互终端。
2. 按下表检查云安全组和主机防火墙。填写两端都能访问的服务器 IPv4，复制整段命令，在服务器终端粘贴并回车。确认提示中的端口和路径正确，输入大写 YES。
3. 复制输出末尾以 CHROWEN2| 开头的整行。不要粘贴服务器私钥。
4. 在两端打开辰远自托管，粘贴整行配置，核对地址和公钥，点「保存并继续」。Android 也可扫描向导「配置客户端」生成的二维码。其他平台请参阅[兼容客户端](client/README.md)。
5. 两端就绪后输入对方的设备 ID。由对方确认，或输入设备访问密码。测试完毕后断开连接。建议再从另一个网络连接一次，检查公网规则。

部署套件包含安装器、配置工具和教程。Windows x64 便携版和 Android ARM64 控制端使用独立的安装包，构建步骤见[客户端源码](https://github.com/chenrongjiemj/chrowen-self-host/tree/clients-2.0.0/native)。RustDesk Server OSS 1.1.16 负责注册、直连协商与中继，独立于辰远账号版。不会同步账号设备列表、历史记录或管理后台。账号版安装包不会因填入服务器 IP 自动变更连接地址。

## 入站规则

在云控制台中打开实例对应的「安全组」或「防火墙」，将下面两条规则添加到入站方向。尽量限定为已知客户端网段。保留 SSH 管理规则。若有 NAT，公网需要映射同一组端口到主机。

| 协议 | 端口 | 作用 |
| --- | --- | --- |
| TCP | 21115–21117 | NAT 检测、信令、数据中继 |
| UDP | 21116 | 设备注册与直连协商 |

原生上游程序还会监听 TCP 21118、21119，**安装前确认 IPv4 和 IPv6 都不允许公网访问这两个 WebSocket 端口**。本套件不使用浏览器远控，不开放管理面板。没有可靠入站策略时请先设置防火墙。

查看 UFW 状态。仅当已启用、默认拒绝入站，且确实需要允许所有来源访问这四项时使用后两行。可按 [Ubuntu 指南](https://documentation.ubuntu.com/server/how-to/security/firewalls/) 限定来源。向导可勾选「同时添加 UFW 入站规则」，或给首次安装命令追加 --allow-ufw。在确认安装且新服务检查通过后，仅为已启用且默认拒绝入站的 UFW 添加下面两条所有来源规则（包括 UFW 管理的 IPv6）。已经安装时重跑不会修改规则。脚本不会启动防火墙、更改 SSH、云安全组或全局防火墙策略。

```bash
sudo ufw status verbose
sudo ufw allow 21115:21117/tcp
sudo ufw allow 21116/udp
```

## 命令行安装

将 install.sh 复制到服务器，用自己的地址替换文档示例 203.0.113.10。第一行仅展示计划。

```bash
bash install.sh --ip 203.0.113.10 --dry-run
sudo bash install.sh --ip 203.0.113.10
```

按需安装 unzip、iproute2、util-linux、passwd 及在线下载需要的 curl、ca-certificates。锁定官方发布文件的 SHA-256，以非登录系统用户运行两个服务。已存在的端口、用户、数据目录或不同 IP 的安装不会被覆盖。同 IP 重跑只检查已有服务。

**服务器访问 GitHub 困难时**，先在能下载的电脑上获取原始 ZIP，上传到服务器，无需解压或改名。选择 [amd64](https://github.com/rustdesk/rustdesk-server/releases/download/1.1.16/rustdesk-server-linux-amd64.zip) 或 [arm64v8](https://github.com/rustdesk/rustdesk-server/releases/download/1.1.16/rustdesk-server-linux-arm64v8.zip) 对应文件。安装器仍会比对固定校验值。缺失的系统包仍需要可用的 apt 源。

```bash
sudo bash install.sh --ip 203.0.113.10 --archive /path/server.zip
```

## 检查与排错

```bash
sudo /opt/chrowen-self-host/install.sh --check
sudo systemctl status chrowen-hbbs chrowen-hbbr --no-pager
sudo journalctl -u chrowen-hbbs -u chrowen-hbbr -n 50 --no-pager
```

- 本机检查通过意味着两个进程持有所需监听端口。若设备未就绪，依次确认安全组、主机防火墙、端口转发、两端地址及公钥。用手机移动网络复测。内网访问自己的公网 IP 还取决于路由器是否支持 NAT 回环。
- 「密钥不匹配」时，重新运行检查，核对公钥并让双方重新导入自己的配置。不要关闭密钥校验。
- 端口占用时请使用空闲主机，切勿直接结束其他应用。上游必需的 TCP 21118/21119 也不能被其他进程占用。
- 停用、保留密钥、移除入站规则和故障恢复见 [安全与维护](SECURITY.md)。

## 从源码构建

Node.js 24，npm，Bash。Windows 安装 Git for Windows 并确保 git 可在 PATH 中找到。在项目根目录执行以下命令。

```bash
npm ci --ignore-scripts
npm run check
npm test
npm run build
```

用浏览器打开 dist/index.html。dist 中的 ZIP 同时包含离线向导、完整向导源码、安装器、测试与教程，附 SHA-256 清单。向导通过相对路径加载资源，可作为独立静态目录发布。视频重制工具在 video/，正常构建直接使用已提供的成片。

## 项目范围与致谢

借鉴 [OpenRemote](https://github.com/pepedd864/open-remote) 区分自托管与托管服务、按使用流程组织说明的做法。本项目没有引入 OpenRemote 的代码或协议。远程通信使用 [RustDesk OSS](https://github.com/rustdesk/rustdesk) 和 [RustDesk Server OSS](https://github.com/rustdesk/rustdesk-server)。本项目与两个上游独立维护。项目采用 AGPL-3.0-only，依赖与上游许可见 [第三方声明](THIRD_PARTY.md)。
