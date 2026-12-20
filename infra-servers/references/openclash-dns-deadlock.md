# OpenClash Subconverter DNS Troubleshooting

## Symptom

OpenClash uses subconverter output (my-sub.yaml). Only anytls nodes work. All other nodes timeout with `dns resolve failed: context deadline exceeded`.

## First Step: Compare Working vs Broken Config (MANDATORY)

**Before touching anything**, compare the working config (cola.yaml / official subscription) with the broken config (my-sub.yaml / subconverter output):

```bash
diff <(grep -A15 '^dns:' /etc/openclash/config/cola.yaml) \
     <(grep -A15 '^dns:' /etc/openclash/config/my-sub.yaml)
```

Usually the broken config is missing the DNS section entirely or has it corrupted. **The fix is copying the working DNS section** — not debugging DNS servers.

## Root Cause (This Session)

My repeated `sed -i` edits to `/etc/openclash/config/my-sub.yaml` corrupted the DNS section. After multiple rounds of changing nameservers, fallback servers, and UCI settings, the config was broken beyond simple repair.

## Actual Fix

```bash
# Copy DNS from known-working config
grep -A15 '^dns:' /etc/openclash/config/cola.yaml > /tmp/dns_good.txt
sed -i '/^dns:/,/^[a-z]/d' /etc/openclash/config/my-sub.yaml
cat /tmp/dns_good.txt >> /etc/openclash/config/my-sub.yaml

# Reset enable flag (may have been disabled by repeated restarts)
uci set openclash.config.enable='1'
uci set openclash.config.config_path='/etc/openclash/config/my-sub.yaml'
uci commit openclash
```

## DURABLE FIX (What Finally Worked — Use This First)

Copying the DNS section into the config file is a **stopgap** — it gets wiped on every subscription update. The durable fix is to let OpenClash generate DNS from UCI settings on every start/update:

```bash
# 1. Enable custom DNS so OpenClash generates the DNS section from UCI
uci set openclash.config.enable_custom_dns='1'
uci commit openclash

# 2. CRITICAL: fallback DoH must be DOMESTIC (reachable from the router).
#    Foreign DoH (dns.google/dns-query, dns.cloudflare.com/dns-query) gets
#    `connection reset by peer` from the router — the router connects to them
#    directly, NOT through the proxy, so they're blocked.
#    Change UCI fallback entries [24] and [25] to domestic DoH:
uci set openclash.@dns_servers[24].ip='doh.pub/dns-query'
uci set openclash.@dns_servers[25].ip='dns.alidns.com/dns-query'
uci commit openclash
```

Working DNS section (OpenClash generates this automatically from UCI — survives subscription updates):

```yaml
dns:
  nameserver:
    - 114.114.114.114
    - 119.29.29.29
    - https://doh.pub/dns-query
    - https://dns.alidns.com/dns-query
  fallback:
    - https://doh.pub/dns-query
    - https://dns.alidns.com/dns-query
  default-nameserver:
    - 114.114.114.114
    - 119.29.29.29
    - 223.5.5.5
```

**Key insight about anytls always working**: the anytls node is a bare IP (`198.51.100.10`), so it never needs DNS resolution. Every domain-based node (SS/HY2/VLESS) fails when DNS is broken. This asymmetry is the signature of a DNS problem, not a node problem.

## What We Learned Was WRONG

- ❌ "114.114.114.114 can't resolve some-domain.example" → It CAN. The domain is NOT DNS-blocked by GFW.
- ❌ "The IPs behind these domains are blocked by GFW" → They're not. TCP connects fine from the router.
- ⚠️ "Need DoH fallback to foreign DNS" → PARTIALLY WRONG. Foreign DoH (dns.google, dns.cloudflare.com) gets `connection reset by peer` from the router because the router connects to them directly (not through the proxy). Domestic DoH (doh.pub, dns.alidns.com) is the correct fallback.
- ⚠️ "Chicken-and-egg DNS deadlock with fallback hostnames" → NOT the real issue. The real issue was missing/corrupted DNS section + foreign DoH being RST'd.

## Subconverter Filtering Pitfall

`exclude_remarks` in `pref.ini` or `[common]` section of external config files is NOT honored when the subscription URL uses an external config (`&config=` parameter). The external config overrides the main config, and subconverter ignores exclude rules within it.

Workaround: use the `exclude` URL parameter, or filter at the source (sub-store level).

### Info Nodes from Upstream Providers

Upstream providers inject metadata as proxy nodes using the same server/port as real nodes:
```
{name: "距离下次重置剩余：11 天", server: c.normal.main..., port: 21552, ...}
{name: "剩余流量：175.9 GB", server: c.normal.main..., port: 21552, ...}
```

These can't be filtered by subconverter because:
1. `exclude_remarks` in external configs is ignored
2. URL `exclude` parameter uses exact name matching, not regex
3. Names change dynamically (date/traffic counters)
4. The nodes share real server IP/port — subconverter treats them as valid proxies

**Clash Meta handles these gracefully** — a node with an invalid name but valid server/port still works. The only downside is cluttered proxy lists.

## Config Regeneration Pitfall

After UCI changes + `openclash restart`, the **generated config file** (e.g., `my-sub.yaml`) may NOT reflect the changes. OpenClash only regenerates the config from UCI on subscription update, not on service restart.

To verify config took effect: `grep <setting> /etc/openclash/config/my-sub.yaml`

To force regeneration:

```bash
# Manually edit the generated config (fastest):
vim /etc/openclash/config/my-sub.yaml

# Or trigger a subscription update from UI
```

When debugging persistent DNS/resolution issues despite correct UCI settings, always check the actual Clash config file — the UCI settings and the running config can diverge silently.
