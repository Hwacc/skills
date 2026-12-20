---
name: infra-couchdb
description: CouchDB and LiveSync infrastructure — setup, connection info, pitfalls, and sync scripts.
platforms: [linux, macos, windows]
---

# Infrastructure — CouchDB & LiveSync

> **Sanitized**: hosts/IPs/domains are placeholders (`example.com`, `192.168.1.x`, `203.0.113.x`). Real values live in the private Obsidian vault (`基础设施/服务器清单.md`).

## Architecture

```
Mac Obsidian LiveSync ──push──▶ NAS:5984 (CouchDB)
                                    │ frp tunnel
Remote client ──HTTPS──▶ couchdb.example.com ──▶ 127.0.0.1:15984

Full public chain (every hop matters when a client reports "can't connect"):

```
client ──▶ Cloudflare ──▶ external-server nginx :443 (auth_basic .htpasswd_couchdb)
        ──▶ 127.0.0.1:15984   (frps, external-server)
        ──▶ frpc (internal-server 192.168.1.6)
        ──▶ 192.168.1.9:5984  (CouchDB, on 极空间 NAS — not on internal-server)
```

CouchDB lives on the NAS; `internal-server` only runs the frp client. Look for the
container/port on the wrong host and you will "prove" CouchDB is down when it is fine.
```

## Connections

| Location | URI |
|----------|-----|
| Home (Mac/Hermes) | `http://192.168.1.9:5984` |
| Remote | `https://couchdb.example.com` |

## Authentication

Two layers on public endpoint:
1. nginx Basic Auth (`hermes` / `***`)
2. CouchDB admin (`admin` / `***`)

nginx auto-injects CouchDB auth, so clients only need the nginx layer.

## CORS Configuration

Set via API after container starts — see `references/cors-commands.md` for exact curl commands.

## Docker Template

```yaml
version: '3'
services:
  couchdb:
    image: couchdb:3.5
    container_name: obsidian-couchdb
    restart: always
    ports: ["5984:5984"]
    environment:
      COUCHDB_USER: admin
      COUCHDB_PASSWORD: ***
      COUCHDB_SINGLE_NODE: "true"
    volumes:
      - /NAS路径/couchdb/data:/opt/couchdb/data
    deploy:
      resources:
        limits: {cpus: '1', memory: 512M}
```

## Key Pitfalls

- **@ in password**: breaks URL parsing in curl. Use `-u` flag instead of inline credentials.
- **@ in -u flag too**: curl `-u "user:pass"` handles `@` correctly; inline URLs do not.
- **CORS**: must be set via API each time container is rebuilt. See references.
- **Do NOT mount** `/opt/couchdb/etc` — only `data` directory.
- **ERL_FLAGS** not needed and breaks startup if misconfigured.
- **Account lock**: 3+ failed auth → `docker restart` to clear.
- **Nginx double auth**: embed CouchDB creds in nginx via `proxy_set_header Authorization "Basic <base64>";` to keep a single client auth layer.
- **Shell quoting**: avoid nested quote hell in ssh/cURL chains. Write Python scripts locally, scp to server, execute there.

## Sync Scripts

See `references/sync-scripts.md` for full details.

- `obsidian-sync.py` — Pull from CouchDB (daemon / `--once` / `--full`)
- `vault-push.py` — Push vault to CouchDB (manual trigger)

## Verification

```bash
# CouchDB alive
curl http://192.168.1.9:5984/

# Obsidian database
curl -u "admin:***" http://192.168.1.9:5984/obsidian/_all_docs

# Public endpoint
curl -sk --resolve couchdb.example.com:443:198.51.100.10 \
  -u "hermes:***" https://couchdb.example.com/_all_dbs
```

## Troubleshooting: LiveSync says "not valid JSON"

`SyntaxError: Failed to execute 'json' on 'Response': Unexpected token '<'` means the
client got **HTML**, not CouchDB JSON. HTML only ever comes from a hop in front of
CouchDB, so the status code — not the message — tells you which hop:

| Response | Meaning |
|---|---|
| **401** + `nginx` in the body | nginx auth rejected the *client*; credentials missing/wrong (`.htpasswd_couchdb`). Tunnel and CouchDB are irrelevant here. |
| **502/504** + HTML | nginx reached the tunnel and the tunnel/backend failed — go to the tunnel checks below. |
| **200** + CouchDB JSON | chain is healthy; the client's own config is the problem. |

Never conclude "CouchDB is down" from the client error. Walk the chain bottom-up; each
probe is cheap and each one excludes a different hop:

1. **CouchDB itself** — `curl -sS http://192.168.1.9:5984/` → `200 {"couchdb":"Welcome"…}`.
   A `401` with `{"error":"unauthorized"}` also proves it is alive (that is CouchDB's own auth).
2. **The tunnel port** — on the external host `ss -tlnp | grep :15984`; no listener means
   frps never registered the proxy.
3. **frpc process** — `systemctl is-active frpc` on the internal host. **`active` proves
   nothing** (see below).
4. **The decisive probe — frps dashboard, not the process list**:
   `curl -sS -u admin:*** http://127.0.0.1:7500/api/serverinfo` and read
   `clientCounts` / `proxyTypeCount.tcp`. Both must be ≥1 (one per configured proxy).
   `clientCounts: 0` with `proxyTypeCount.tcp: 0` = **no frpc is registered**: everything
   behind frp is down, regardless of what any individual service reports.
5. **frps journal** — `journalctl -u frps` (needs root/`systemd-journal` group). A login
   line followed *immediately* by `replaced by client [<same run id>]` and **never**
   `start proxy success` means the control channel never came up.

### The failure mode: frpc alive but tunnel dead

`Restart=always` cannot see this — the process is running, systemd reports active, and the
service simply never establishes its control connection. Signature in `journalctl -u frpc`:

- `connect to server error: i/o deadline reached` repeating every ~20–30 s
- `StartWorkConn contains error: work connection pool is full, discarding`
- no `login to server success` / `start proxy success` for days, while `journalctl` still
  holds the last good login from an earlier date — diff those two timestamps to date the
  outage instead of guessing from the user's report.

TCP reachability does **not** rule this out: `nc -zv <frps>:7000` succeeding (and even a
`curl` that returns `Empty reply from server`) is consistent with a dead control channel.

**Fix:** `systemctl restart frpc`, then require all three, in this order:

```bash
journalctl -u frpc -n 20 --no-pager | grep -E "login to server success|start proxy success"
curl -sS -u admin:*** http://127.0.0.1:7500/api/serverinfo   # clientCounts:1, tcp:N
curl -sS -o /dev/null -w '%{http_code}' -u "<user:pass>" https://couchdb.example.com/obsidian  # 200
```

One `start proxy success` per proxy must appear (count them against the `[[proxies]]`
blocks in `frpc.toml`) — a partial set means the tunnel is only half back.

Finish with a real query, not the root document: `/obsidian/_all_docs?limit=1` returning
`total_rows` plus `_design/livesync` proves the LiveSync database is reachable through the
*whole* chain. A bare `200` on `/` only proves the first hop.

### Two traps while probing

- **Credentials**: `vault-get.py <entry> --both` yields `user:password`; the bare form yields
  only the password, which `curl -u` treats as a username and then prompts on stdin — the
  command looks hung, not wrong. Use `--both`, prefix with `export HISTFILE=/dev/null`.
- **Blast radius is the whole tunnel**: CouchDB, Vaultwarden, OpenList, 1Panel and the MCP
  API all ride this one frpc. When the user reports one service, probe a second one
  (`curl -o /dev/null -w '%{http_code}' http://<frps>:5244/` → `200` = up): a single stuck
  frpc explains "everything broke at once" and rules out per-service causes.
