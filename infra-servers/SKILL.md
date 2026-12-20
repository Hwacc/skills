---
name: infra-servers
description: Inventory and ops for the home servers (VPS, NAS, ESXi).
version: 1.1.0
author: Hwacc
license: MIT
created_by: agent
metadata:
  hermes:
    tags: [servers, ssh, vps, inventory, migration]
    related_skills: [frp-intranet-penetration, nas-container-services]
triggers:
  - external-server
  - internal-server
  - la-public
  - "ssh external"
  - "ssh internal"
  - 服务器迁移
  - 换机
  - VPS 到期
  - OpenWrt
  - OpenClash
  - sing-box
  - subconverter
  - sub-store
---

# Infrastructure — Servers

> **Sanitized**: IPs/domains below are placeholders (`198.51.100.x` / `203.0.113.x` / `192.168.1.x` / `example.com`). Real inventory, credentials and SSH details live in the private Obsidian vault (`基础设施/服务器清单.md`).

## 服务器命名约定（口语名 ↔ SSH 别名）

用户口语指代服务器时，用这些名字对号入座，**别猜**。说"远程服务器"这类模糊词时主动确认是「旧VPS」还是「主VPS」。

| 口语名 | SSH 别名 | IP | 角色 |
|--------|---------|-----|------|
| 旧VPS（旧） | `external-server` | 198.51.100.10 | **已下线（2026-12）**，ssh 已不可用；仅存历史记录 |
| 主VPS（**现主力**） | `la-public` | 203.0.113.10 | **对外服务主机**：nginx + frps + anytls + fail2ban + certbot |
| 内网服务器 | `internal-server` | 192.168.1.6 | ESXi VM `server`（Docker + sub-store + 1Panel + vaultwarden, 10G/256G） |
| ESXi 宿主 | govc（凭据: Vaultwarden `<esxi-credential>`） | 192.168.1.250 | 4c/16G; VM: ikuai(.1) server(.6) openwrt(.252) |
| 极空间 | (SSH 端口 10000，无别名) | 192.168.1.9 | NAS（CouchDB + SMB + 内置极音乐） |
| 路由器 | （密码登录） | 192.168.1.252 | OpenWrt + OpenClash（= ESXi VM `openwrt`） |
| 外包测试机 | `waibao-staging` | 203.0.113.20 | 阿里云 CentOS 7 |

## 换机 / 迁移（host migration）

Any "这台到期了，搬到那台" request: full runbook in `references/vps-migration.md`
(inventory → backup → transport → certificate → firewall → cutover → verify → rollback).
Four rules that are not negotiable, because each one silently costs the service:

- **Inventory before proposing anything, and decide what is *dropped* as well as what moves.**
  A port open in `ufw` is not a running service; check `pgrep` before migrating it.
- **Never extract a macOS-built tar over `/` as root without `--no-same-owner`.** Archive ownership
  is applied on extract, so `/`, `/etc`, `/usr`, `/var`, `/root` end up owned by the packing uid —
  and a non-root-owned `/root` makes **sshd refuse root key auth**, i.e. you lose the host you
  are configuring. Confirm a password or console fallback exists first.
- **After dropping in vhosts, `systemctl restart`, never `start`.** A package install leaves the
  daemon already running, so `start` is a no-op and `:443` never binds while `nginx -T` looks
  perfect.
- **Cut the tunnel first, DNS second, and keep the old path alive with a transient frpc unit**
  until the grey-cloud TTL has passed. Full ordering and the duplicate-proxy-name trap:
  `references/vps-migration.md`.

## external-server (VPS) — 口语名「旧VPS」❌ 已下线（2026-12）

> **已到期下线，不可连接**。nginx / frps / 证书 / fail2ban 已于 2026-11-10 全部迁到 `la-public`。任何配置/脚本/文档仍引用 198.51.100.10 都属待清理项。

| Item | Detail |
|------|--------|
| OS | Debian 12 |
| IP | 198.51.100.10 |
| 位置/线路 | 美国<region> / <ISP>（⚠️ 出站劣化，到 AWS 美东/Google/Cloudflare 间歇超时） |
| Connect | `ssh external-server` |
| Services | nginx, sing-box, frps, fail2ban |
| Proxy slow diagnosis | `references/proxy-slow-diagnosis.md` — dial tcp i/o timeout = egress line, not config |
| Port protection | `references/fail2ban-port-protection.md` — fail2ban + python3-systemd for anytls scanner blocking |

## la-public (VPS) — 口语名「主VPS」

| Item | Detail |
|------|--------|
| OS | Debian 13 |
| IP | 203.0.113.10 |
| 位置/线路 | 美国<region> / <ISP> — 到 AWS 美东 ~0.35s，线路好于 旧VPS |
| Connect | `ssh la-public`（root，key `<ssh-key-file>`） |
| Services | **nginx (80/443)**, **frps (7000, dashboard 绑 127.0.0.1:7500)**, sing-box 1.13.7 (anytls 10000，单入站 `anytls-in` + `outbounds=[direct]`、无 `route` 段 = **纯直出**，勿再采信「出口走新加坡住宅落地」的旧结论), fail2ban (sshd + singbox-anytls), certbot |
| 验证坑 | 判断端口是否真开放 / 出口是否真被绕：必须在**服务器侧** `ss -tlnp` + 服务器自连自己公网 IP 验证。Clash/Verge 的 TUN 会在客户端本地接管 TCP，使**任何目标端口都「连接成功」**（假阳性）——据此去停服务或删 ufw 规则是空操作 |
| ufw | 22 / 80 / 443 / 7000 / 10000（隧道端口 4398/5244/8000/15984/19640/18801 **不对外**，仅 nginx 经 localhost） |
| 站点 | example.com 静态 / 1panel / openlist / vault / mcp / ocr / couchdb（灰云+LE） |
| 证书 | CF Origin `/etc/nginx/ssl/cf-cert.pem`（2041 到期）；LE `couchdb`(standalone, 续期带 stop/start nginx) + `example.com`(dns-cloudflare) |
| 用途 | 2026-11-10 起承接原 旧VPS 的全部对外服务 |

## internal-server (Home Server)

| Item | Detail |
|------|--------|
| OS | AlmaLinux 9.4 |
| IP | 192.168.1.6 |
| Connect | `ssh internal-server` |
| Services | OpenList (5244), frpc, Docker, mcp-apis (4398), vaultwarden (8000) |
| OpenList shared dir | `/hermes/shared/` — use this for cross-machine file sharing, NOT `/opt/openlist/data/` |
| Docker | Check `systemctl is-enabled docker` — if disabled, containers won't survive reboot. Fix: `sudo systemctl enable docker` |
| Docker pitfalls | `references/docker-service-pitfalls.md` — systemctl PID check, config caching, port binding |
| OpenClash DNS | `references/openclash-dns-deadlock.md` — DNS deadlock fix, subconverter filtering |
| frp tunnel | `references/frp-tunnel-troubleshooting.md` — frpc long-uptime instability, restart fix |

## NAS (极空间 ZOS)

| Item | Detail |
|------|--------|
| Type | 极空间 ZOS (ZOS-NAS) |
| IP | 192.168.1.9 |
| SSH | `ssh -p 10000 <phone-account>@192.168.1.9` — 端口 **10000**（22 关闭），密码登录，无密钥/别名。账号 = ZOS 手机号用户名（无 /home，chdir 警告无害）。端口 10000 是唯一外部入口；主 sshd_config 只写了 ListenAddress 127.0.0.1 |
| SMB 服务账号 | `hermes` → share `sata14-<service-account>`（OpenList 在用；只看到自己空间 obsidian/+shared/） |
| ⚠️ 写权限 | 用户空间目录宿主机视图全 root 属主（755），SSH shell 里 mkdir 直接 Permission denied。**自动化写必须走 SMB（ZOS 设置给目标账号启用 SMB）或 App**，SSH-host 写入不可行 |
| ⚠️ SMB share 名带打码 | 主手机号账号 share = **`sata14-<MASKED_PHONE>`**（中段 XXXX，用全号 BAD_NETWORK_NAME）；**登录密码即 SMB 密码**；真实名单读 `/zspace/applications/services/samba/smb.conf.d/smb.conf.<user>*` |
| 内置音乐 | 极音乐 `zmusic` — 完整目录图/权限模型/写入通道见 `references/zspace-zos-access.md` |
| 吞吐/瓶颈 | `references/throughput-diagnosis.md` — iperf3 测法（含被防火墙挡时的 SSH 端口转发绕法）、`/proc/net/dev` 实时流量、已证结论（SMB 服务端 ~0.5 Gbps 上限） |

## ESXi host (192.168.1.250)

| Item | Detail |
|------|--------|
| 硬件 | 小主机, 4-core **4 核物理**, 16GB RAM, datastore1 ~445G (VMFS) |
| 访问 | govc (`/opt/homebrew/bin/govc`, brew 慢时从 GitHub releases 下 darwin arm64 tar)；凭据在 Vaultwarden `<esxi-credential>`，用 `vault-get.py <esxi-credential> --both` 取（user/pass 进 env 不回显） |
| VM | `ikuai`(爱快 .1 网关, 1G) / `server`(=internal-server .6, 10G/256G) / `openwrt`(.252, 1G) — 三台均 4 vCPU（已 3x 超售物理核，勿再加 vCPU） |
| 热插拔 | server VM 已开 Memory/CPU hot plug（2026-09-07）；以后加内存/CPU 免重启 |
| 扩容/运维 | 完整命令链（只读盘点、改内存/磁盘、guest LVM 扩容、开机验证）见 `references/esxi-vm-resize.md` |

## References

| File | Topic |
|------|-------|
| `references/vps-migration.md` | 迁移/换机 runbook：盘点、备份、证书、防火墙、切换顺序、回滚 |
| `references/docker-service-pitfalls.md` | Docker 服务启停、config 缓存、端口绑定 |
| `references/frp-tunnel-troubleshooting.md` | frpc 长时间运行失联与重启 |
| `references/openclash-dns-deadlock.md` | OpenClash DNS 死锁、subconverter 过滤 |
| `references/proxy-slow-diagnosis.md` | 出站线路劣化与 `dial tcp i/o timeout` 判定 |
| `references/fail2ban-port-protection.md` | anytls 扫描防护 |
| `references/esxi-vm-resize.md` | ESXi VM 热扩内存/磁盘 + guest LVM |
| `references/zspace-zos-access.md` | 极空间目录/权限模型 |
| `references/throughput-diagnosis.md` | iperf3 测速与瓶颈定位 |
| `references/anytls-bare-ip.md` | anytls 裸 IP 部署 |

## Domains

- `example.com` → Cloudflare → 203.0.113.10（la-public）
- `openlist.example.com` → File manager
- `couchdb.example.com` → Obsidian sync backend
- `mcp.example.com` → MCP 组件文档 API（frp 4398，Docker `mcp-apis`）
- `vault.example.com` → Vaultwarden 密码服务（frp 8000，Docker `vaultwarden`；详见 **vaultwarden** skill）
