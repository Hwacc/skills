# fail2ban protection for exposed proxy ports (anytls / sing-box)

When an anytls/sing-box port is open to the public (must be, for dynamic-IP
clients), scanners will probe it and log `TLS handshake: EOF`. fail2ban can
auto-ban scanners by their failed-handshake signature WITHOUT touching normal
users (who know the password and complete the handshake).

## Install

```bash
sudo apt-get install -y fail2ban python3-systemd
```

> **Pitfall**: `backend = systemd` requires the Python `systemd` module. On
> Debian the package is `python3-systemd`; without it fail2ban crashes at jail
> init with `Backend 'systemd' failed to initialize due to No module named 'systemd'`.
> Install it alongside fail2ban, not separately.

## filter — `/etc/fail2ban/filter.d/singbox-anytls.conf`

```ini
[Definition]
failregex = process connection from <HOST>:\d+: TLS handshake: EOF
ignoreregex =
```

## jail — `/etc/fail2ban/jail.d/singbox.conf`

```ini
[singbox-anytls]
enabled = true
backend = systemd
journalmatch = _SYSTEMD_UNIT=sing-box.service
filter = singbox-anytls
maxretry = 10
findtime = 600
bantime = 1800
action = ufw
```

`maxretry=10` within `findtime=600` seconds → ufw REJECT for `bantime=1800` s.
Tune looser if normal users get false-positived (network jitter → a few failed
handshakes). Start with 10/600/1800, not 5.

## Verify

```bash
# test the filter against a real log line first
sudo fail2ban-regex 'ERROR ... inbound/anytls[anytls-in]: process connection from 1.2.3.4:9534: TLS handshake: EOF' /etc/fail2ban/filter.d/singbox-anytls.conf
# expect: 1 matched, 0 missed

sudo systemctl restart fail2ban
sudo fail2ban-client status singbox-anytls   # shows Currently banned / Banned IP list
sudo ufw status | grep REJECT                # confirm ufw rule was inserted
```

## Ops

- Unban an IP: `sudo fail2ban-client set singbox-anytls unbanip <IP>`
- Note: bans are cleared on fail2ban restart; a persistent scanner gets re-banned
  automatically once it hits maxretry again.
