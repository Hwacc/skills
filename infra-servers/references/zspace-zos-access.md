# 极空间 ZOS — 访问与结构地图（实测 2026-09）

主机 ZOS-NAS，Linux 6.8.1-q4-generic x86_64。用于"写文件进 NAS 让自带 App 播放"这类任务前先读本文。

## SSH

- 唯一外部入口：`ssh -p 10000 <phone-account>@192.168.1.9`（22 关闭）。端口 10000 是转发到本机 sshd。
- 账号 = ZOS 手机号用户名（例 <PHONE_NUMBER>），**密码登录**，无密钥、无 ~/.ssh。
- 无 /home 目录（`Could not chdir to home directory` 警告无害）。默认 AuthorizedKeysFile（%h/.ssh）落不了地——免密要么在 ZOS 界面管理，要么放弃 SSH 写。
- 账号在 sudo 组但 sudo 要密码；服务账号的 sudo -S 管道会被安全策略硬拦，**别依赖 root**。

## ⚠️ 权限虚拟化（最关键）

宿主机视图下所有用户空间目录都是 root 属主 755。即使用户自己的账号 SSH 进去，`mkdir <自己空间>/音乐` 也是 **Permission denied**。极空间的写操作由它自己的服务层授权，宿主 shell 不认 uid。

→ **自动化写文件的唯一通道 = SMB（给目标账号在 ZOS 设置里启用）或 App 上传**。SSH-host 直写不可行。

## 目录结构

```
/var/appstore/pkg/<app>/          # 内置 App 程序（例 music/zmusicv2 + conf/app.ini）
/zspace/                          # 系统盘 (12G eMMC)
/zspace/zsrp/sqlite/              # 各 App + 各用户的 sqlite（按 App 名/用户名分子目录）
  <app>/*.sqlite3                 #   例 zmusicv2/zmusic.sqlite3
  <username>/                     #   用户级 db（latest.db, file_labels.db…）
/data_s00X/data/udata/real/<username>/   # 用户空间（旧式路径，pool 视 id 分布）
/tmp/zfsv3/sataXX/<username>/data/       # 同一用户空间的 zfs 视图，XX 为 pool 号
```

- **Pool 会迁移/改名**：实测 sata13 整个消失，剩 sata12/sata14。App DB 里存的绝对路径会因此**陈旧失效**（极音乐库就指到已消失的 sata13，歌全放不出来）。
- SMB share 名模式：`<pool>-<username>`（例 `sata14-<service-account>` → 根 = `/tmp/zfsv3/sata14/<user>/data`，内含 obsidian/+shared/）。
- 用户真实内容通常同时出现在 data_s004 udata/real 与 zfsv3/sata14 两个视图（同一份数据）。

## 内置音乐播放器 极音乐 (zmusic)

- 进程：`/var/appstore/pkg/music/zmusicv2`（root，systemd `App-music.service`），HTTP 127.0.0.1:8025。
- DB：`/zspace/zsrp/sqlite/zmusicv2/zmusic.sqlite3`（WAL 模式，只读查询用 `sqlite3 -readonly`）。
  - `song_file`：file_path + is_dir（1=库根目录，0=文件）；`song`：元数据含 file_path/目录。
  - `setting`：per-user 开关（如 scrape_lyric）。
- 扫描根 = 用户空间下默认 `<home>/音乐` 文件夹，自动索引。**往用户空间写进新文件后 App 应能自动扫到**（待实测确认刷新时机）。

## SMB 现实（实测）

| 身份 | 能看到 | 能写 |
|---|---|---|
| guest (`smbclient -N`) | 仅公共共享 `共享文件`（空） | ❌ mkdir ACCESS_DENIED |
| 服务账号 | 自己空间（sata14-<service-account>: obsidian/+shared/） | 仅自己空间 |
| 主账号（手机号） | share 名**带打码**：`sata14-<MASKED_PHONE>`（中段 XXXX；用全号 `sata14-<PHONE_NUMBER>` → BAD_NETWORK_NAME） | ✅ 自己空间可写（实测 mkdir/put 成功） |

- **登录密码即 SMB 密码**（用错 share 名才是 LOGON_FAILURE 的真相，不是账号没启用）。
- `smbclient -L` 列共享有时 LOGON_FAILURE，但同一凭据直连 share 却成功 → 用 `-L` 失败时**直接 probe share 名**。
- **拿真实 share 名**：SSH 读 `/zspace/applications/services/samba/smb.conf` → include `share.conf` → per-user include `smb.conf.d/smb.conf.<user>` → per-pool 文件 `smb.conf.d/smb.conf.<user>.sataXX-<masked>` 内含 `[share]` `path=` / `valid users=` / `writable=`。手机号用户 share 名 = `sataXX-` + 打码号。**别急着让用户"去开 SMB"——先读这些配置确认是否已启用。**
- 账号间文件夹共享是 ZOS 文件管理 App/守护进程的动作，**无法从 SMB 侧发起**；服务账号也写不进公共区。

## 验证过的写入方案（B站音乐流水线等 NAS 落盘任务）

1. 先 SSH 读 `/zspace/applications/services/samba/smb.conf.d/` 确认账号**是否已启用 SMB** + 拿真实（打码）share 名——多数时候已启用，别让用户白开。
2. 凭据：ZOS 登录账号 + 登录密码（== SMB 密码），share 名带 XXXX（例 `sata14-<MASKED_PHONE>`）。
3. 目标目录：share 根 = 用户空间，内置 App 扫描目录如 `<根>/音乐` 直接在根下建/写。
4. 仅当配置确认账号未启用时，才让用户在 ZOS 设置启用 SMB。
5. 自动化经 OpenList 加 SMB 存储或脚本直推；极音乐扫描播放。
