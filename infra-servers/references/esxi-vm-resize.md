# ESXi VM 运维（192.168.1.250）— 只读盘点 / 扩容 / 开机验证

2026-09-07 实测：server VM (AlmaLinux 9.4 = internal-server) RAM 4→10G、vmdk 128→256G、开 hot plug。以下全流程已验证可用。

## 访问模式（关键：凭据不回显）

govc 已装 `/opt/homebrew/bin/govc`。凭据在 Vaultwarden `<esxi-credential>`（vault 凭据条目）。**不要**把密码打出来或放命令行——用 Python 包装，secret 只进子进程 env：

```python
import subprocess, os
p = subprocess.run(["python3", "~/tools/vaultwarden-get/vault-get.py", "<esxi-credential>", "--both"],
                   capture_output=True, text=True, timeout=60)
u, pw = p.stdout.strip().split(":", 1)
env = dict(os.environ)
env.update({"GOVC_URL": "https://192.168.1.250/sdk", "GOVC_USERNAME": u,
            "GOVC_PASSWORD": pw, "GOVC_INSECURE": "1"})
def govc(args):
    r = subprocess.run(["govc"] + args, capture_output=True, text=True, env=env, timeout=120)
    return (r.stdout or "") + (r.stderr or "")
```

> govc vm.info -json 的顶层 key 是 **`virtualMachines`**（不是 VirtualMachines）。VM config 字段：`config.hardware.memoryMB` / `config.hardware.numCPU` / `config.memoryHotAddEnabled` / `runtime.powerState`；磁盘在 `config.hardware.device[]` 里 label 以 "Hard disk" 开头取 `capacityInKB`。

## 只读盘点

```bash
govc ls /                          # 对象树 → /ha-datacenter/{vm,host,datastore}
govc host.info                     # 物理机 CPU/内存/使用率
govc ls /ha-datacenter/vm          # VM 名列表
govc vm.info -json server          # 单台详情（见上）
govc datastore.info                # 容量/空闲
```

## 扩容（改内存/CPU/磁盘需停机一次，除非 hot plug 已开）

前置：**先 guest 优雅关机**（服务正常下线）再在 ESXi 层操作：

```bash
ssh internal-server 'sudo shutdown -h now'          # guest 内关机
# 等 powerState=poweredOff (轮询 govc vm.info -json ... | grep powerState)
govc vm.change -vm server -m 10240 -memory-hot-add-enabled -cpu-hot-add-enabled
govc vm.disk.change -vm server -disk.label "Hard disk 1" -size 256GB
govc vm.power -on server
```

- 开启 hot plug 后，以后再改内存/CPU **免重启**。
- 磁盘 vmdk 其实可热扩（无需停机）；guest 里在线扩容文件系统见下。

## Guest 在线扩容文件系统（LVM + XFS，已实测）

```bash
# ESXi 扩完 vmdk 后，guest 内（root fs=/dev/mapper/almalinux-root 是 xfs）
sudo parted --script /dev/sda resizepart 3 100%   # sda3 分区占满新空间 (GPT)
sudo partprobe /dev/sda
sudo pvresize /dev/sda3
sudo lvextend -r -L +120G /dev/mapper/almalinux-root   # -r 自动 xfs_growfs
df -h /    # 验证
```

注意：加内存前先在 guest 放好 udev 规则（热插拔自动上线），否则热加的内存取不到：

```
/etc/udev/rules.d/99-memory-hotplug.rules:
SUBSYSTEM=="memory", ACTION=="add", ATTR{state}=="offline", ATTR{state}="online"
```

## 开机后验证清单

- `free -h` 内存达到目标（ESXi 会扣 overhead，10G 配置 guest 见 ~9.4GiB）
- `lsblk`/`df -h` root 扩容生效
- systemd: frpc / openlist / 1panel / docker / containerd active
- `docker ps` 容器全 Up；`nc -z 127.0.0.1 <port>` 探活（5244 openlist / 3001 substore / 8000 vaultwarden / 4398 mcp / 19640 1panel）
- 外部链路: vault.example.com（vault-get --list）、openlist.example.com HTTP 200

## 经验/坑

- **别把宿主全部内存给一台 VM**：ESXi 自身 + 其他 VM 要留余量（16G 宿主给 server 10G = 上限，留 ~2G）。
- 物理 4 核，各 VM 已 4 vCPU（3x 超售）——**不要再加 vCPU**，无收益。
- 磁盘规划预留 VG 余量（root LV 扩到 190G，留 8G），后续随时可加。
- datastore 空闲要预扣 vmdk 增量（128→256G 用掉 128G）。
- brew 装 govc 超时/慢时：GitHub releases 下载 `govc_Darwin_arm64.tar.gz`（v0.56.0 实测）。
- ESXi 凭据见 Vaultwarden `<esxi-credential>` 条目（2026-09-07 添加）。
