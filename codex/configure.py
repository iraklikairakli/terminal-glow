#!/usr/bin/env python3
"""terminal-glow — add / remove our settings in Codex's config.toml.

  configure.py install   <config.toml> <notify-script>
  configure.py uninstall <config.toml>
  configure.py check     <config.toml>

Edits are line-based so the user's formatting and comments survive; every line
we add ends with "# terminal-glow" so uninstall can remove exactly those lines.
A setting the user already has is never overwritten. Exit codes: 0 ok, 1 error,
2 file is not valid TOML (left untouched).
"""
import json
import os
import re
import sys

MARK = "# terminal-glow"
TUI_KEYS = [
    ("theme", '"catppuccin-mocha"'),
    ("status_line", json.dumps([
        "model-with-reasoning", "fast-mode", "current-dir", "git-branch",
        "context-used", "five-hour-limit", "weekly-limit",
    ]).replace('","', '", "')),
    ("status_line_use_colors", "true"),
    ("terminal_title", '["run-state", "project-name"]'),
]

HEADER = re.compile(r'^\s*\[\[?\s*([^\]]+?)\s*\]\]?\s*(#.*)?$')
KEY = re.compile(r'^\s*("?)([A-Za-z0-9_.-]+)\1\s*=')

try:
    import tomllib
except ImportError:  # Python < 3.11: skip validation
    tomllib = None


def parses(text):
    if tomllib is None:
        return True
    try:
        tomllib.loads(text)
        return True
    except tomllib.TOMLDecodeError:
        return False


def table_of(lines):
    """Yield (index, table-name-or-None, line) — None is the top level."""
    cur = None
    for i, line in enumerate(lines):
        m = HEADER.match(line)
        if m and not line.lstrip().startswith("#"):
            cur = m.group(1).strip()
            yield i, cur, line, True
        else:
            yield i, cur, line, False


def keys_in(lines, table):
    return {KEY.match(l).group(2) for _, t, l, h in table_of(lines)
            if t == table and not h and KEY.match(l)}


def strip_ours(lines):
    """Remove our lines; keep a [tui] header we added if the user put keys under it."""
    out = []
    for i, _table, line, is_header in table_of(lines):
        if not line.rstrip().endswith(MARK):
            out.append(line)
            continue
        if is_header:
            j = i + 1
            while j < len(lines) and not (HEADER.match(lines[j]) and not lines[j].lstrip().startswith("#")):
                l = lines[j].strip()
                if l and not l.startswith("#") and not l.endswith(MARK):
                    out.append(line.rstrip()[: -len(MARK)].rstrip() + "\n")   # user's keys live here now
                    break
                j += 1
    return out


def install(path, notify):
    text = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
    if text and not parses(text):
        return 2
    lines = strip_ours(text.splitlines(keepends=True))
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    notes = []

    # top-level notify — must come before the first table header
    if "notify" in keys_in(lines, None):
        notes.append("kept your own `notify` program (Codex allows only one)")
    else:
        lines.insert(0, f"notify = {json.dumps([notify])}  {MARK}\n")

    # [tui] keys
    tui_header = next((i for i, t, l, h in table_of(lines) if h and t == "tui"), None)
    have = keys_in(lines, "tui") | {k[4:] for k in keys_in(lines, None) if k.startswith("tui.")}
    add = [f"{k} = {v}  {MARK}\n" for k, v in TUI_KEYS if k not in have]
    kept = [k for k, _ in TUI_KEYS if k in have]
    if kept:
        notes.append("kept your own [tui] " + ", ".join(kept))
    if add:
        if tui_header is not None:
            lines[tui_header + 1:tui_header + 1] = add
        elif any(k.startswith("tui.") for k in keys_in(lines, None)):
            # `tui.x = …` at the top level already defines the table: a [tui] header would be invalid
            lines[0:0] = ["tui." + l for l in add]
        else:
            lines.append(f"# ✨ Codex look & feel from terminal-glow (./uninstall.sh removes it)  {MARK}\n")
            lines.append(f"[tui]  {MARK}\n")
            lines.extend(add)

    new = "".join(lines)
    if not parses(new):
        print("refusing to write: result would not be valid TOML", file=sys.stderr)
        return 1
    with open(path, "r+" if os.path.exists(path) else "w", encoding="utf-8") as f:
        f.seek(0); f.write(new); f.truncate()   # in place: keeps symlinks
    for n in notes:
        print(n)
    return 0


def uninstall(path):
    if not os.path.exists(path):
        return 0
    text = open(path, encoding="utf-8").read()
    new = "".join(strip_ours(text.splitlines(keepends=True)))
    if new == text:
        return 0
    if not parses(new):
        print("refusing to write: result would not be valid TOML", file=sys.stderr)
        return 1
    with open(path, "r+", encoding="utf-8") as f:
        f.seek(0); f.write(new); f.truncate()
    return 0


def check(path):
    if not os.path.exists(path):
        print("missing"); return 1
    text = open(path, encoding="utf-8").read()
    if not parses(text):
        print("invalid TOML"); return 2
    lines = text.splitlines(keepends=True)
    ours = [l for l in lines if l.rstrip().endswith(MARK)]
    print(f"{len(ours)} terminal-glow line(s)")
    return 0 if ours else 1


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "install" and len(sys.argv) == 4:
        sys.exit(install(sys.argv[2], sys.argv[3]))
    if cmd == "uninstall" and len(sys.argv) == 3:
        sys.exit(uninstall(sys.argv[2]))
    if cmd == "check" and len(sys.argv) == 3:
        sys.exit(check(sys.argv[2]))
    print(__doc__, file=sys.stderr)
    sys.exit(1)
