# anytls Bare IP Configuration

Sing-box anytls with self-signed certificate for IP-based access.

## sing-box 1.13+ TLS Requirement

Sing-box 1.13 **requires** TLS for anytls outbounds. Bare IP without TLS fails with `FATAL: TLS required`.

## Server Config

```json
{
  "inbounds": [{
    "type": "anytls",
    "tag": "anytls-in",
    "listen": "::",
    "listen_port": 443,
    "users": [{"name": "user1", "password": "<random>"}],
    "tls": {
      "enabled": true,
      "certificate_path": "/etc/sing-box/cert.pem",
      "key_path": "/etc/sing-box/key.pem"
    }
  }],
  "outbounds": [{"type": "direct", "tag": "direct"}]
}
```

## Generate Self-Signed Cert

```bash
openssl req -x509 -newkey rsa:2048 \
  -keyout /etc/sing-box/key.pem \
  -out /etc/sing-box/cert.pem \
  -days 365 -nodes \
  -subj "/CN=<SERVER_IP>"
```

## Client Config (Clash Verge Rev / mihomo)

```yaml
proxies:
  - name: "AnyTLS"
    type: "anytls"
    server: "<SERVER_IP>"
    port: 443
    password: "<password>"
    tls: true
    servername: "<SERVER_IP>"
    skip-cert-verify: true
```

## Verify systemctl Restart Actually Worked

`systemctl restart` can silently fail to load new config. Always verify:

```bash
# Check PID changed
ss -tlnp | grep 443
# If PID is the same, force restart:
pkill -9 sing-box; sleep 1; systemctl start sing-box
```
