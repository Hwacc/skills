#!/usr/bin/env python
"""Index generator — scan vault, build MOC.md with stale markers.
Usage: python index.py  (run from repo root or anywhere)
Reads OBSIDIAN_VAULT_PATH env var, falls back to ~/Documents/Obsidian Vault.

Folders are free-form: every top-level folder is a MOC section, and the script names
none of them. Section order and folder descriptions come from the `分类目录` table of
the existing MOC.md, so editing a row there sticks. A new folder is appended with a
placeholder for the agent to fill in; a folder that no longer exists drops out.

A subfolder of a section is a subsection. `<section>/<Name>.md` beside a `<Name>/`
folder is that folder's overview and is listed first."""
import os, re, shutil, tempfile
from datetime import datetime

KEEP_BACKUPS = 5

MOC_HEADER = """---
updated: {date}
skill_deps: [vault-note]
---

# MOC

> 快速索引，wikilink 直达每篇笔记 · ⚠️ = 需审查
"""

NO_DESC = "（待补充说明）"


def vault_path():
    home = os.path.expanduser("~")
    env = os.environ.get("OBSIDIAN_VAULT_PATH", "")
    if env and os.path.isdir(env):
        return env
    for p in [os.path.join(home, "Documents", "Obsidian Vault")]:
        if os.path.isdir(p):
            return p
    return os.path.join(home, "Documents", "Obsidian Vault")


def parse_frontmatter_fallback(text):
    """Minimal YAML frontmatter parser (scalars, inline lists, block lists)."""
    fm = {}
    cur = None
    for line in text.split("\n"):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if line.lstrip().startswith("- ") and cur is not None:
            if not isinstance(fm.get(cur), list):
                fm[cur] = []
            fm[cur].append(line.lstrip()[2:].strip().strip('"\''))
            continue
        if ":" not in line:
            continue
        k, v = line.split(":", 1)
        k = k.strip()
        v = v.strip()
        if v == "":
            fm[k] = []
            cur = k
        else:
            cur = None
            if v.startswith("[") and v.endswith("]"):
                fm[k] = [x.strip().strip('"\'') for x in v[1:-1].split(",") if x.strip()]
            else:
                fm[k] = v.strip('"\'')
    return fm


def parse_note(path, vault):
    """Return {title, path, section, project, tags, skill_deps, stale_after, updated, description}."""
    with open(path, encoding="utf-8", errors="ignore") as f:
        content = f.read()
    fm = {}
    if content.startswith("---"):
        end = content.find("---", 3)
        if end != -1:
            raw_fm = content[3:end]
            try:
                import yaml
                fm = yaml.safe_load(raw_fm) or {}
            except Exception:
                fm = parse_frontmatter_fallback(raw_fm)

    title = os.path.splitext(os.path.basename(path))[0]
    m = re.search(r'^#\s+(.+)$', content, re.MULTILINE)
    if m:
        title = m.group(1).strip()

    desc = ""
    if "description" in fm and isinstance(fm.get("description"), str):
        desc = str(fm["description"])
    elif "tags" in fm and isinstance(fm.get("tags"), list) and fm["tags"]:
        desc = ", ".join(str(t) for t in fm["tags"])

    parts = os.path.relpath(path, vault).split(os.sep)
    return {
        "title": title,
        "path": os.path.basename(path),
        "section": parts[0] if len(parts) > 1 else "",
        # a note under <section>/<subfolder>/... belongs to that subfolder
        "project": parts[1] if len(parts) > 2 else "",
        "tags": fm.get("tags", []),
        "skill_deps": fm.get("skill_deps", []),
        "stale_after": fm.get("stale_after", None),
        "updated": fm.get("updated", None),
        "description": desc,
    }


def is_stale(stale_after):
    """Check if stale_after date has passed."""
    if not stale_after:
        return False
    try:
        dt = datetime.strptime(str(stale_after)[:10], "%Y-%m-%d")
        return datetime.now() > dt
    except (ValueError, TypeError):
        return False


def wiki_link(note):
    """Obsidian resolves [[...]] by FILE NAME (or alias), never by the H1 heading.
    Link by file name; keep the H1 as display text when the two differ."""
    base = os.path.splitext(note["path"])[0]
    title = note["title"]
    for ch in "|[]":
        title = title.replace(ch, " ")
    title = " ".join(title.split())
    if title == base:
        return f"[[{base}]]"
    return f"[[{base}|{title}]]"


def read_dir_table(moc_path):
    """The 分类目录 rows of an existing MOC.md, in order: [(folder, description)]."""
    if not os.path.isfile(moc_path):
        return []
    with open(moc_path, encoding="utf-8", errors="ignore") as f:
        content = f.read()
    i = content.find("## 分类目录")
    if i < 0:
        return []
    rows = []
    for line in content[i:].split("\n"):
        m = re.match(r"^\|\s*`([^`]+?)/?`\s*\|\s*(.*?)\s*\|\s*$", line)
        if m:
            rows.append((m.group(1).rstrip("/"), m.group(2)))
    return rows


def note_line(n):
    prefix = "⚠️ " if n["stale"] else ""
    desc = f" — {n['description']}" if n["description"] else ""
    return f"- {prefix}{wiki_link(n)}{desc}\n"


def by_stale_then_title(n):
    return (not n["stale"], n["title"])


def render_section(items, project_dirs):
    """A section's body: loose notes first, then one ### block per subfolder."""
    projects = {}
    loose = []
    for n in items:
        base = os.path.splitext(n["path"])[0]
        key = n["project"] or (base if base in project_dirs else "")
        if key:
            projects.setdefault(key, []).append(n)
        else:
            loose.append(n)

    out = ""
    for n in sorted(loose, key=by_stale_then_title):
        out += note_line(n)
    for key in sorted(projects, key=str.lower):
        notes = projects[key]
        overview = [n for n in notes if not n["project"]]
        rest = sorted((n for n in notes if n["project"]), key=by_stale_then_title)
        out += f"\n### {key}\n\n" if out else f"### {key}\n\n"
        for n in overview + rest:
            out += note_line(n)
    return out


def build_moc(vault):
    today = datetime.now().strftime("%Y-%m-%d")
    moc = MOC_HEADER.format(date=today)
    notes = []

    for root, dirs, files in os.walk(vault):
        at_vault_tidy = os.path.basename(root) == "vault-tidy"
        dirs[:] = [
            d for d in dirs
            if not d.startswith(".") and not (at_vault_tidy and re.match(r"^\d{4}-\d{2}-\d{2}$", d))
        ]
        for fname in files:
            if not fname.endswith(".md") or fname == "MOC.md":
                continue
            note = parse_note(os.path.join(root, fname), vault)
            note["stale"] = is_stale(note["stale_after"])
            notes.append(note)

    sections = {}
    misc_notes = []
    for note in notes:
        if note["section"]:
            sections.setdefault(note["section"], []).append(note)
        else:
            misc_notes.append(note)

    table = read_dir_table(os.path.join(vault, "MOC.md"))
    described = dict(table)
    order = [d for d, _ in table if d in sections]
    order += sorted((d for d in sections if d not in described), key=str.lower)

    for name in order:
        section_dir = os.path.join(vault, name)
        project_dirs = {
            d for d in os.listdir(section_dir)
            if os.path.isdir(os.path.join(section_dir, d)) and not d.startswith(".")
        }
        moc += f"\n\n## {name}\n\n"
        moc += render_section(sections[name], project_dirs)

    if misc_notes:
        moc += "\n\n## 其他\n\n"
        for n in sorted(misc_notes, key=lambda n: n["title"]):
            moc += f"- {wiki_link(n)}\n"

    rows = "".join(f"| `{d}/` | {described.get(d) or NO_DESC} |\n" for d in order)
    moc += f"""

---

## 分类目录

| 目录 | 用途 |
|------|------|
{rows}
> 自动生成于 {today} · `python index.py` · 本表决定分区顺序和目录说明，改这里即可，不必改脚本
"""

    return moc


def backup_moc(moc_path):
    """Copy the current MOC.md to the system temp folder, never into the vault: LiveSync
    would carry a backup to every device. Keeps the newest KEEP_BACKUPS."""
    if not os.path.isfile(moc_path):
        return None
    folder = os.path.join(tempfile.gettempdir(), "vault-note-moc-backups")
    os.makedirs(folder, exist_ok=True)
    dest = os.path.join(folder, "MOC-" + datetime.now().strftime("%Y%m%d-%H%M%S") + ".md")
    shutil.copy2(moc_path, dest)
    old = sorted(f for f in os.listdir(folder) if f.startswith("MOC-") and f.endswith(".md"))
    for f in old[:-KEEP_BACKUPS]:
        os.remove(os.path.join(folder, f))
    return dest


if __name__ == "__main__":
    vault = vault_path()
    moc_content = build_moc(vault)

    output = os.path.join(vault, "MOC.md")
    backup = backup_moc(output)
    with open(output, "w", encoding="utf-8") as f:
        f.write(moc_content)

    stale_count = moc_content.count("⚠️ ") - 1  # subtract header mention
    print(f"MOC.md generated ({stale_count} stale notes)")
    if backup:
        print(f"previous MOC.md saved to {backup}")
    if stale_count:
        print("Run with review to see which notes need attention.")
