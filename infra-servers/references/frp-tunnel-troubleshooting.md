# frp Tunnel Troubleshooting

## Symptom

`couchdb.example.com` (or other frp-proxied service) is unreachable from public internet, but the backend service (CouchDB on NAS `192.168.1.9:5984`) works fine on the internal network.

## Diagnostic Flow (in order)

### 1. Internal backend health (isolate the tunnel)

```bash
curl -s -m 5 -u "admin:<redacted>" "http://192.168.1.9:5984/"  # NAS CouchDB direct
```

If this works but `https://couchdb.example.com` fails → tunnel is the problem.

### 2. Check frps (external-server)

```bash
ssh external-server "systemctl status frps --no-pager | head -4 && ss -tlnp | grep -E '7000|15984'"
```

- `7000` = control port (frps binds it, always listens)
- `15984` = the couchdb proxy port — **only appears when a tunnel is actually established**

If frps listens on 7000 but NOT 15984 → no active tunnel session.

### 3. Check frpc (internal-server) — the usual culprit

```bash
ssh internal-server "systemctl status frpc --no-pager | head -4 && journalctl -u frpc --no-pager -n 20 | tail -15"
```

**Root cause seen in production**: frpc running for days/weeks degrades — logs show a connect/login → replaced loop every ~30s:

```
frps: client login info: ... [ff43cec8...] replaced by client [ff43cec8...]
frpc: connect to server error: i/o deadline reached
```

The frpc process is alive (`active (running)`), single instance, but its control connection is unstable. **Restart fixes it immediately:**

```bash
ssh internal-server "sudo systemctl restart frpc && sleep 10"
```

Then verify:

```bash
# frps should now show the proxy port bound
ssh external-server "ss -tlnp | grep 15984"
# And the public endpoint works
curl -sk -m 10 -u "sync-user:<redacted>" "https://couchdb.example.com/"
```

## Pitfalls

- `systemctl status frpc` showing `active (running)` does NOT mean the tunnel is healthy — the process can be alive while its control connection is broken.
- The `replaced by client` pattern in frps logs means repeated reconnects, not two instances. Check with `ps aux | grep frpc` to confirm single instance before assuming duplication.
- frpc service was `disabled` on boot at one point — if the server reboots, frpc won't auto-start. Fix: `sudo systemctl enable frpc`.

## Prevention

If frpc instability recurs, schedule a weekly restart:

```bash
sudo systemctl edit frpc  # add Restart=always if not present
# or cron: 0 3 * * 0 systemctl restart frpc
```
