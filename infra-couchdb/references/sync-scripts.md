# Obsidian Sync Scripts

Two scripts bridge the vault and CouchDB:

## obsidian-sync.py (Pull — remote side)

Pulls vault changes from CouchDB to local filesystem.

```bash
python sync.py              # Daemon mode, polls every hour
python sync.py --once       # One-shot incremental pull
python sync.py --full       # Full re-sync, overwrites local
```

Env vars: `COUCHDB_URL`, `COUCHDB_USER`, `COUCHDB_PASS`, `SYNC_INTERVAL` (default 3600s)

## vault-push.py (Push — Mac side)

Pushes all vault files to CouchDB. Run after writing notes.

```bash
python3 <path/to/vault-push.py>
```

Uses direct CouchDB auth via local network `192.168.1.9:5984` (credentials from Keychain/Vaultwarden, never stored in the skill).

## Key design decisions

- **Bulk docs API** for efficiency — all files pushed in one request
- **_changes feed** for incremental pull — only changed documents, not full scan
- **`last_seq` state file** prevents replaying old changes
- **`if last_seq:` guard** prevents corrupting state on network failures
- **`since=None` omits parameter** instead of sending empty string
- **Deleted documents** trigger `os.remove()` locally
