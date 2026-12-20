# Proxy slow / "连接超时" diagnosis (anytls / sing-box)

When the user reports "代理格外慢" or a client error like
`Client network socket disconnected before secure TLS connection was established`,
do NOT jump to config edits. Walk this diagnostic ladder first — the answer is
almost always ONE of: server resource exhaustion, scanner interference, or
(most common) **egress line degradation**.

## Ladder

### 1. Rule out server resource exhaustion

```bash
uptime                       # load average — if high, CPU-bound
free -h                      # memory
ss -s                        # connection count (estab / timewait)
```

If load is ~0 and connections are normal, it is NOT a resource problem. A
sing-box process that has run for weeks with single-digit cumulative CPU minutes
is healthy — stop looking at the server itself.

### 2. Read the sing-box log — the decisive step

```bash
journalctl -u sing-box -n 50 --no-pager
```

Two key signals, very different meanings:

| Log line | Meaning |
|----------|---------|
| `dial tcp <ip>:443: i/o timeout` (outbound/direct) | **Egress line problem** — server CAN'T reach the destination. This is the "slow" root cause. |
| `TLS handshake: EOF` (inbound/anytls, from an IP) | **Scanner**, not a real user. Unknown protocol/password → handshake aborts instantly. |

`dial tcp ... i/o timeout` with healthy resources = **机房出口线路质量下降**.
This is NOT fixable from config — wait for the carrier line to recover, or migrate.

### 3. Localize the segment (client→server vs server→target)

```bash
# client → server: should be single-digit ms
curl -sk -o /dev/null -w '%{time_connect}s' https://<server-ip>:<anytls-port>/

# server → target: run FROM the server
ssh external-server "curl -sk -o /dev/null -w '%{time_connect}s %{time_total}s' https://<target>/"
```

- client→server fast + server→target timeout = egress line (segment confirmed).
- Both fast but user still slow = something else (client config, GFW, etc).

### 4. Selective vs total degradation

```bash
# FROM the server, hit several targets
for s in www.google.com www.cloudflare.com; do
  curl -sk -o /dev/null -w "$s: %{time_total}s\n" -m 12 "https://$s"
done
```

- Some targets fast, others timeout (e.g. google 0.2s but cloudflare 12s timeout) =
  **selective line degradation** — the carrier's route to specific network
  segments (AWS us-east-1, Cloudflare, etc.) is bad, not a total outage.
- This explains why "some sites are slow, some fine".

## Real-world examples (2026-09)

- `api2.cursor.sh` / `metrics.cursor.sh` (AWS us-east-1) → all IPs `dial tcp i/o timeout`,
  Cursor commits failed with `Client network socket disconnected before secure TLS connection was established`.
  Root cause: **<region> <ISP> 线路出站劣化** to AWS us-east-1, NOT anytls/Cursor config.
- `tracking.example.net` etc. (ad/tracking domains) timeout — these drag page loads
  but aren't the user's actual target.

## Pitfall: confirm geographic location + ISP BEFORE diagnosing

主机名里的云厂商名不代表地理位置。例：`<provider-hostname>` 实际在**<region>**（<ISP> 线路），
不是香港。误判成"香港国际出口"会导致结论完全相反——<region>服务器到 AWS 美东是美国**国内**线路
问题（<ISP> 廉价骨干 peering 劣化），不是跨太平洋国际出口拥堵。先查位置再下结论：
`curl http://ip-api.com/json/<ip>`（看 country / city / isp）。

## Key takeaway

`dial tcp ... i/o timeout` in the sing-box outbound log + healthy server resources
= **egress line problem**. Say so directly; do NOT churn config. The only real
remedies are "wait" or "migrate to a better line/datacenter".
