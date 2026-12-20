# Migrating the public-facing VPS

Moving nginx + frps + certbot + fail2ban from one public host to another (expiry, bad line,
spec change). Goal: near-zero downtime, a rollback that stays available until the old box is
gone, and no service left half-configured in the process.

## 1. Inventory before promising anything

One pass over the old host answers "what actually has to move":

```bash
hostnamectl | grep -E 'Operating|Architecture'; nproc; free -h | tail -2; df -h /
systemctl list-unit-files --state=enabled --type=service   # also enabled-but-stopped
sudo ss -tlnp                                              # what really listens
ls -1 /etc/nginx/sites-enabled/                            # sites
for f in /etc/nginx/sites-*/[!.]*; do echo "== $f"; sudo grep -hE 'server_name|proxy_pass|auth_basic_user_file' "$f"; done
ls /etc/nginx/ssl /etc/letsencrypt/live /etc/letsencrypt/renewal
sudo grep -hE '^(authenticator|server) ' /etc/letsencrypt/renewal/*.conf   # standalone vs dns plugin
sudo cat /etc/frp/frps.toml  | sed -E 's/(token|password)\s*=.*/\1 = ***/'
sudo fail2ban-client status; sudo ls /etc/fail2ban/filter.d /etc/fail2ban/jail.d
sudo crontab -l; ls /etc/cron.d/                           # renewal hooks often live here
sudo ufw status numbered
```

Then list the DNS records that point at the old IP through the provider API — that list, not the
nginx config, is what defines "done".

**A port in `ufw` is not a service.** Before migrating something, confirm it is actually running
(`pgrep -a <binary>`); an allowance left behind by an uninstalled daemon is a cleanup item, not a
migration item. Decide explicitly what is *dropped* as well as what moves.

## 2. Back up and prove the copy

`tar czf` the config trees, `sha256sum` on the host, `scp` it back, `shasum -a 256` locally — equal
hashes before anything is touched on the target. Record component versions (`nginx -v`,
`frps -v`, `fail2ban-client --version`, `certbot --version`, OS) so the target can be matched.

## 3. Getting files onto the target without locking yourself out

**Packing on macOS and extracting as root on Linux chowns the top-level directories.** `tar`
preserves the archive's owner (`uid 501` on macOS) and root extraction applies it, so archiving
`etc/`, `usr/`, `var/`, `root/` rewrites `/`, `/etc`, `/usr`, `/var`, `/root` to that uid.

Consequences, in the order they bite:

1. **sshd refuses root key login** — StrictModes requires `/root` to be owned by root, so the key is
offered and rejected: `Permission denied (publickey,password)`. It reads like a key or
`semanage`'s problem, and the server is now unreachable for the agent that broke it.
2. `sudo` prints `WARN: uid is 0 but '/etc' is owned by 501` on **every** command.
3. `/etc` becomes writable by a non-root user — a genuine privilege hole, not cosmetic.
4. AppleDouble junk (`._name`) lands next to the real files; in `sites-enabled/` nginx tries to
   parse them as configs.

Fix (needs a password or out-of-band console, which is why the fallback matters):

```bash
chown root:root / /etc /usr /var /root
chown -R root:root /etc/systemd /usr/local /etc/nginx /etc/letsencrypt /etc/fail2ban /var/www
find / -xdev -name '._*' -delete
find / -xdev -uid 501 -maxdepth 5      # must print nothing
```

Prevention, in order of preference:

```bash
sudo tar xzf pkg.tar.gz -C / --no-same-owner      # ignore archive ownership
COPYFILE_DISABLE=1 tar czf pkg.tar.gz -C stage .  # no AppleDouble when packing on macOS
rsync -a --no-owner --no-group stage/ host:/     # or avoid tar entirely
```

Before extracting anything over `/` as root, confirm you hold a working password or console path
for that host.

**Do not verify a staged copy through its symlinks.** A vhost dir that uses
`sites-enabled/x -> /etc/nginx/sites-available/x` keeps that **absolute** target inside the tar,
so grepping the staged copy resolves against the *local* `/etc` (usually nothing) and you conclude
"this file doesn't reference X" about a file that does. Grep the file on the target, or copy with
`cp -h` / `tar -h` to dereference.

## 4. The package install already started the service

`apt-get install nginx` enables **and starts** it with distro defaults. `systemctl start nginx`
then does nothing (the unit is already active), so freshly dropped vhosts never load.

Symptom that identifies it: `nginx -T` shows your `listen 443 ssl` blocks (config is fine) while
`ss -tlnp` shows only `:80`, and `error.log` holds `using inherited sockets from "5;6;"`.

```bash
sudo systemctl restart nginx     # not start
grep -c 'listen 443' <(sudo nginx -T)
sudo ss -tlnp | grep -E ':(80|443)\b'
for d in <hostnames>; do curl -k -sS -m 8 --resolve $d:443:127.0.0.1 -o /dev/null -w "$d %{http_code}\n" https://$d/; done
```

That last loop is the real pre-cutover test: SNI picks the right block, TLS proves the certificate,
and `502` is the *expected* answer while the tunnel is still on the old host.

## 5. Certificates

Copy `/etc/letsencrypt` **whole** (`accounts/`, `archive/`, `live/`, `renewal/`) instead of
reissuing — the renewal `.conf` records which authenticator each lineage used, so:

- `authenticator = standalone` needs `:80` free during renewal. If you rely on the packaged
  `certbot.timer` (whose plain `certbot renew` knows nothing about your web server), put the hooks
  **in the renewal conf** so every invocation honours them:
  ```
  [renewalparams]
  pre_hook = systemctl stop nginx
  post_hook = systemctl start nginx
  ```
- `authenticator = dns-cloudflare` needs `python3-certbot-dns-cloudflare` plus the credentials ini
  at the path the conf expects, mode 600, copied with it.
- **Stop renewal on the old host in the same change.** Two hosts renewing one lineage race each
  other into CA rate limits; the old host's hook (`stop nginx`) also leaves nothing behind to
  explain the failure later.
- Prove it: `sudo certbot renew --dry-run` must report success for **every** lineage before you
  walk away. Do this during the migration, not sixty days later.

## 6. Firewall: open only what nginx needs

Probing from a host behind Clash/TUN lies (every SYN is answered — see the port-probe note in
`frp-intranet-penetration`); probe from a direct host and read the failure mode:

- instant `ConnectionRefused` → the firewall allows it, nothing listens (normal before deploy)
- ~6 s timeout → packets dropped: host firewall (`ufw`, `Default: deny incoming`) **or** the
  provider's security group. Check `ufw status` / `iptables -L INPUT -n` on the target before
  asking the user to open anything in a cloud console.

Open the web ports and the frp **control** port only. The frp `remotePort`s must stay closed —
nginx reaches them at `127.0.0.1:<remotePort>` — and dashboards belong on `127.0.0.1`. Tightening
is free while you are already in there.

## 7. Cutover order: tunnel first, DNS second

frpc connects out to one frps, so the tunnel moves as a unit. Keep the old path alive across the
DNS cache window with a **transient** unit and a copy of the old config:

```bash
sudo cp /etc/frp/frpc.toml /etc/frp/frpc-legacy.toml      # still points at the OLD host
sudo sed -i 's/^serverAddr = .*/serverAddr = "<new-ip>"/' /etc/frp/frpc.toml
sudo systemctl restart frpc                              # main instance → new host
sudo systemd-run --unit=frpc-legacy --collect --property=Restart=no \
     /usr/local/bin/frpc -c /etc/frp/frpc-legacy.toml     # transient, stop by unit name
```

**Start the legacy instance *after* the main one has moved.** frps rejects duplicate proxy names,
so a legacy client that connects while the main client still owns them logs
`login to server success` and then **no** `start proxy success` — it stays connected with zero
proxies and the old path dies silently while DNS still points there. Verify from the old host
(`ss -tlnp | grep -E ':(<remotePorts>)$'`), never from the client's own log.

**Never `pkill -f <name>`** to clean up: the pattern also matches the remote command line you are
running under, so the session kills itself mid-script — truncated output, half-applied changes.
Use a transient systemd unit (stoppable by unit name) or a pidfile.

Then flip DNS in one sweep and check the grey-cloud TTL first: a DNS-only record with TTL 1 s
propagates at once (legacy path can be dropped immediately after), TTL 300 s means keep it alive
for five-plus minutes. Patch every record whose content equals the old IP and print old→new per
record so the sweep is auditable.

## 8. Verify, then keep the old host as rollback

Run the per-hostname matrix through the public path. Expected non-200s, so they are not mistaken
for failures: `401` = Basic Auth working, `403` = missing key or CF allowlist, `404` = API root,
`502` = tunnel not yet connected.

Keep the old host's services **running but drained** until its expiry date: stop only its renewal
cron, leave nginx/frps in place, and mark it in the inventory as "do not add config here".
Rollback = point DNS and `frpc` back, which is minutes of work; deleting the old config closes
that door early.

## 9. Update the knowledge base, not just the server

Grep the vault and every skill for the old IP. Update **current-state** documents — inventory,
deployment notes, agent-skill role tables and triggers — and leave historical/incident notes
intact: rewriting the IP inside a post-mortem falsifies the record.
