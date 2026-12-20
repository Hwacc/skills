# Docker Service Verification Pitfalls

## systemctl restart — PID doesn't change

`systemctl restart xxx` can return success while the old process still runs. The PID stays the same and new config never loads. This happened with sing-box on the temp server.

**Fix:** Always verify:
```bash
# Check PID after restart
ss -tlnp | grep <port>   # or: ps aux | grep <service>
# If PID unchanged → force kill
pkill -9 <service>
# Then start fresh
systemctl start <service>
```

## Docker restart — config caching

`docker restart` on sub-store doesn't reload its internal JSON config if the file is mounted as a volume. The container needs to be restarted AND the internal app needs to re-read the file.

**Fix:** After editing volume-mounted configs, verify by querying the API endpoint that serves the config, not just checking `docker ps`.

## UFW — port allowed but service can't bind

UFW `ufw status` might show the port is allowed, but if the service user doesn't have permission to bind to low ports (<1024), it will fail silently.

**Fix:** Check journalctl or run the service in foreground with `2>&1` to see binding errors.

## Docker not starting on boot

`systemctl is-enabled docker` may return `disabled`. After a server reboot, Docker stays down and all containers stop. This was found on internal-server after a power cycle.

**Fix:**
```bash
systemctl is-enabled docker  # check
sudo systemctl enable docker # fix
```

## Non-root container + temp dir under `/` → EACCES

A sync/init script that stages into a sibling dir of the data root (e.g. `${DATA_ROOT}.next`, `${DATA_ROOT}.prev`) breaks when the container runs as a non-root user. If `DATA_ROOT=/data`, the temp dirs become `/data.next` / `/data.prev` — directly under `/`, where the non-root user has no write permission → `EACCES: mkdir '/data.next'`.

This bit mcp-apis (`oven/bun:1`, `USER bun`, `MCP_DATA_ROOT=/data`).

**Diagnosis signal:** container starts, logs `EACCES: permission denied, mkdir '/<root>.next'`, then the entrypoint's sync step exits (healthcheck may still flap through restarts).

**Fix (in the app code):** stage the temp dir *inside* the data root —
```ts
// bad:  const nextDir = `${destDir}.next`          // /data.next → EACCES
// good: const nextDir = path.join(destDir, '.next') // /data/.next → writable
```
or use the OS tmpdir. Workaround without code changes: set `MCP_DATA_ROOT` to a subdir (e.g. `/data/docs`) so sibling temp dirs land inside the writable volume.
