# 安全与维护

安装前查看 install.sh。仅在自己管理、或已获得授权的服务器及终端使用。客户端配置包含地址和服务器公钥，不能替代设备端授权。使用设备独立访问密码，确认对方身份后再同意会话。

## 运行范围

- 程序和检查脚本位于 /opt/chrowen-self-host。服务文件为 /etc/systemd/system/chrowen-hbbs.service 和 chrowen-hbbr.service。
- 配置与运行数据在 /var/lib/chrowen-self-host，服务用户为 chrowen-oss。id_ed25519 是私钥，不能复制到网页、截图或支持工单。只将 id_ed25519.pub 中的公钥交给要使用的客户端。
- 默认使用上游原生端口。自托管没有账号白名单或运营控制台。请限制安全组来源、防范中继流量滥用，关注主机出站流量与费用。
- 原版 hbbs 启动时及约每 24 小时会向上游 api.rustdesk.com 检查版本。按 1.1.16 上游源码，检查请求包含主机系统名称、版本、架构、设备指纹及服务类型。检查本身不自动安装更新。
- 服务进程可见连接地址等元数据。不要公开原始日志。报告问题前清除密码、IP、设备 ID 和访问令牌。涉及安全问题优先通过维护者的私密渠道报告。
- 安装器校验上游 ZIP，Windows 便携工具校验官方 EXE，固定校验值与工具一同分发。请从可信来源下载套件。保留上游版本和文件名，不要随意覆盖系统中已有的客户端。

## 停用与恢复

以下操作会中断本实例上的远控服务。先确认有独立的 SSH 登录方式。

```bash
sudo systemctl disable --now chrowen-hbbs.service chrowen-hbbr.service
```

在云安全组和防火墙撤销仅为该实例新增的规则，保留原有 SSH 和其他应用。停用不会删除数据。备份须覆盖整个数据目录和程序目录，保持所有者和权限，将含私钥的备份加密离线保管。恢复时先核对路径、原 IP、文件属主和安装记录，再重新允许所需入站规则并执行以下命令。

```bash
sudo systemctl enable --now chrowen-hbbs.service chrowen-hbbr.service
sudo /opt/chrowen-self-host/install.sh --check
```

安装失败时，先查看 systemd 状态和日志。请勿盲目清空数据目录、删除 SSH 规则或重新生成密钥。迁移到不同 IP 时重新配置两端。本版没有自动迁移或自动升级服务器的功能。
