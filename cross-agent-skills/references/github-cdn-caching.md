# GitHub CDN Caching & API Workaround

## Problem

`raw.githubusercontent.com` is behind Fastly CDN. Content is cached for ~5 minutes.
After pushing to `main`, the raw URL may serve stale content. Cache-busting query
parameters (`?v=timestamp`) do NOT reliably bypass Fastly's edge cache.

**Symptoms:**
- `curl https://raw.githubusercontent.com/Hwacc/skills/main/dev-conventions/SKILL.md` returns old version
- `git log` shows latest commit on `origin/main` but raw URL disagrees
- Commit-specific URL (`/commit_hash/dev-conventions/SKILL.md`) returns fresh content, branch URL doesn't

## Solution: GitHub Contents API

Use `https://api.github.com/repos/Hwacc/skills/contents/dev-conventions/SKILL.md` instead.
Returns JSON with base64-encoded content — no CDN, always fresh.

```bash
# Fetch
curl -fsSL -H "Accept: application/vnd.github.v3+json" \
  "https://api.github.com/repos/Hwacc/skills/contents/dev-conventions/SKILL.md" \
  -o raw.json

# Decode
python3 -c "
import json, base64
with open('raw.json') as f:
    data = json.load(f)
content = base64.b64decode(data['content']).decode('utf-8')
with open('dev-conventions/SKILL.md', 'w') as f:
    f.write(content)
"
```

Rate limit: 60 req/hour unauthenticated (plenty for bootstrap scripts).

## Alternative (not used)

Commit-specific raw URL also bypasses cache:
`https://raw.githubusercontent.com/Hwacc/skills/<sha>/dev-conventions/SKILL.md`
But requires knowing the latest commit hash — adds complexity.
