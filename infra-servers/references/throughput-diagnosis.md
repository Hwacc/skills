# 局域网 / NAS 吞吐测量与瓶颈定位

## 何时用

用户问「WiFi/网口速率多少」「NAS 传多快」「瓶颈在哪」「要不要换 2.5G / 有线」时。
目标不是报一个数，而是**把链路分段量出来，钉死瓶颈在哪一段**（客户端网卡 / 无线 / 服务端网卡 / 服务端软件栈）。

## 步骤

1. **两端装 iperf3**
   - Mac: `brew install iperf3`
   - 内网服务器 (AlmaLinux): `sudo dnf install -y iperf3`
   - 极空间: `sudo -S apt-get install -y iperf3`（密码走 Vaultwarden `<nas-credential>`，见下「传密码」）
2. **服务端起服务** `iperf3 -s`（默认 5201）。**如果服务端防火墙挡入站 5201，不要折腾开端口，改做 SSH 端口转发**：
   - 服务端绑本地：`iperf3 -s -B 127.0.0.1`
   - Mac 建隧道：`ssh -L 5201:127.0.0.1:5201 -p <port> <user>@<host> -N`
   - Mac 打隧道口：`iperf3 -c 127.0.0.1`
   （ZOS 极空间防火墙会挡入站 5201，此法绕过；同理适用于任何不开端口的服务端）
3. **客户端两个数都要**：单线程 `iperf3 -c <host>` + 多线程 `iperf3 -c <host> -P 4`。
   无线链路单线程常显著低于多线程——只跑单线程会把「无线并发差」误判成「带宽不足」。
4. **收尾清理**：临时开的端口规则必须删（`sudo firewall-cmd --remove-port=5201/tcp`；ufw 对应 `sudo ufw delete allow 5201/tcp`）。

## 传密码（sudo 提权 / 装包）

```
PW=$(python3 ~/workspace/vaultwarden-get/vault-get.py <nas-credential>)
echo "$PW" | sshpass -p "$PW" ssh -p 10000 <user>@192.168.1.9 "sudo -S <cmd>"
```

必须写在 terminal 命令里让 shell 本地展开 `$PW`。**不要用 pty submit 传 `$(...)`** —— submit 传静态文本，命令替换不会被求值。

## 看实时上下行速率（不需要 root）

读 `/proc/net/dev` 两次、间隔 N 秒，按接口算 (后-前)/N：

```
T1=$(cat /proc/net/dev | awk '/eth0/{print $2, $10}'); sleep 30; T2=$(cat /proc/net/dev | awk '/eth0/{print $2, $10}')
# 字段: RX bytes, TX bytes（RX=下载, TX=上传）
```

- 与 iperf3 互补：**iperf3 测可达上限**，**`/proc/net/dev` 差分测当前实际流量**（判断某进程是否在偷偷上传时用后者）。
- `/proc/<pid>/io` 在 ZOS 极空间**读不到**（内核未开 io accounting）→ 按进程累计 IO 拿不到，只能退到接口级或按连接看。

## 按连接看谁在传（需要 root）

`sudo ss -tunp | grep -E '<pid>|<port>'`

- `Send-Q` 非零 = 该连接正在发送数据（上传进行中）。
- 「某客户端是否在偷上传（P2P）」判据：对端 IP 分布广 + 非标端口（如 18000）+ Send-Q 非零，**且** `/proc/net/dev` 显示整体上行可观。
  低到几 KB/s（~4 KB/s 量级）属心跳/元数据，**不是**大流量上传——别把常驻 P2P 连接直接定性为「在偷上传」，要用实测流量下结论。

## 已证实的结论（避免重复测）

- Mac WiFi → internal-server：单线程 ~1.07 Gbps，`-P 4` ~1.28–1.36 Gbps → **WiFi 侧不是瓶颈**
- internal-server ↔ 极空间 网卡层：~1.02 Gbps（iperf3 实测）
- SMB → 极空间：~0.5 Gbps → **瓶颈在 ZOS SMB 服务端软件栈**（既非网络也非网卡），换有线/2.5G 无收益
