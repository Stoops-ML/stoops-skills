# PROTOTYPE, throwaway. Three designs of the Ticket board page, switchable via ?variant=A|B|C.
# Run from the repo root:  uv run .scratch/ticket-board-page/prototype/build.py
# Writes .scratch/.status/prototype.html (gitignored) and opens nothing. The real page is
# written by board.sh; the parsing here is a rough copy of lib/tickets.sh, not a reference.
import json, re, time
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[2]
KNOWN = ["needs-triage", "needs-info", "ready-for-agent", "ready-for-human", "claimed", "resolved", "wontfix"]
CLOSED = {"resolved", "wontfix"}

SAMPLES = {
    "sample-login-hardening": ("spec", "# Login hardening\n\nStatus: ready-for-agent\n\n## Problem Statement\n\nMade-up spec, here only so the designs have open work to show.\n\n## Solution\n\nLock an account after repeated failures and tell its owner.\n", [
        ("01", "Record failed sign-ins", "resolved", "", "none", "xxxx"),
        ("02", "Lock the account after five failures", "claimed", "", "01", "xxx   "),
        ("03", "Email the owner when their account locks", "ready-for-agent", "", "01", "      "),
        ("04", "Unlock link that expires after an hour", "ready-for-agent", "", "02, 03", "       "),
        ("05", "Admin view of locked accounts", "needs-info", "", "02", "    "),
        ("06", "Choose the lockout wording", "ready-for-human", "", "none", "  "),
        ("07", "Rate limit by address as well as account", "needs-triage", "", "09", ""),
        ("08", "Drop the old captcha", "", "", "none", "   "),
    ]),
    "sample-report-export": ("map", "# Map: Report export\n\n## Destination\n\nMade-up map, here only to show wayfinder tickets.\n\n## Fog\n\n- Which formats matter?\n", [
        ("01", "What do people do with exported reports?", "resolved", "research", "none", ""),
        ("02", "How large can an export get?", "", "research", "01", ""),
        ("03", "Try a streaming export", "", "prototype", "02", ""),
    ]),
}


def field(text, name):
    m = re.search(rf"^\**{name}:\**[ \t]*(.*)$", text, re.M)
    return m.group(1).strip() if m else ""


def parse(feature, path, text, sample=False):
    num = re.match(r"\d+", Path(path).name).group()
    title = re.search(r"^#\s+(.*)$", text, re.M)
    title = re.sub(r"^\d+\s*[-.:)]*\s*", "", title.group(1)).replace("`", "") if title else ""
    body = re.sub(r"^#\s+.*\n", "", text, count=1, flags=re.M)
    for n in ("Status", "Type", "Blocked by"):
        body = re.sub(rf"^\**{n}:.*\n?", "", body, count=1, flags=re.M)
    boxes = re.findall(r"^\s*- \[([ xX])\]", text, re.M)
    first = lambda s: (s.split() or [""])[0]
    return {"id": f"{feature}/{num}", "f": feature, "n": num, "title": title,
            "s": first(field(text, "Status")) or "unknown", "type": first(field(text, "Type")),
            "by": re.findall(r"\d+", re.sub(r"\(.*?\)", "", field(text, "Blocked by"))),
            "done": sum(b != " " for b in boxes), "crit": len(boxes), "path": path, "sample": sample}, body


tickets, features, bodies = [], [], {}


def add(name, docs, items, sample=False):
    mine = []
    for path, text in items:
        t, body = parse(name, path, text, sample)
        mine.append(t)
        bodies[t["id"]] = body.strip()
    mine.sort(key=lambda t: int(t["n"]))
    by = {int(t["n"]): t for t in mine}
    for t in mine:
        t["open"] = t["s"] not in CLOSED
        t["wait"] = [b for b in t["by"] if int(b) in by and by[int(b)]["s"] not in CLOSED] if t["open"] else []
        t["blocks"] = [o["n"] for o in mine if int(t["n"]) in map(int, o["by"])]
        t["flags"] = ([] if t["s"] in KNOWN or (t["s"] == "unknown" and "map" in docs) else ["no status" if t["s"] == "unknown" else "unknown status"]) \
            + [f"waits on missing ticket {b}" for b in t["by"] if int(b) not in by] \
            + (["resolved with unticked criteria"] if t["s"] == "resolved" and t["done"] < t["crit"] else [])
    front = next((t for t in mine if t["s"] in ("unknown", "ready-for-agent") and not t["wait"]), None)
    if front:
        front["next"] = f"/wayfinder .scratch/{name}/map.md" if "map" in docs and "spec" not in docs else f"/implement {front['path']}"
    for d, text in docs.items():
        bodies[f"{name}/{d}"] = re.sub(r"^#\s+.*\n", "", text, count=1, flags=re.M).strip()
    tickets.extend(mine)
    features.append({"name": name, "docs": list(docs), "sample": sample})


for d in sorted((root / ".scratch").iterdir()):
    if not d.is_dir() or d.name.startswith("."):
        continue
    read = lambda p: p.read_text(encoding="utf-8")
    docs = {k: read(d / f"{k}.md") for k in ("spec", "map") if (d / f"{k}.md").exists()}
    items = [(p.relative_to(root).as_posix(), read(p)) for p in sorted((d / "issues").glob("[0-9]*.md"))]
    if docs or items:
        add(d.name, docs, items)
for name, (kind, doc, rows) in SAMPLES.items():
    items = []
    for n, title, status, type_, by, boxes in rows:
        text = f"# {n}: {title}\n\n**What to build:** Made-up ticket, here only so the designs have open work to show. It names `src/auth/lock.ts` and **some bold text**.\n\n**Blocked by:** {by}\n\n"
        text += (f"**Status:** {status}\n\n" if status else "") + (f"**Type:** {type_}\n\n" if type_ else "")
        if boxes:
            text += "## Acceptance criteria\n\n" + "".join(f"- [{b}] Sample criterion {i + 1}, long enough to show how a line wraps\n" for i, b in enumerate(boxes))
        items.append((f".scratch/{name}/issues/{n}-{re.sub('[^a-z]+', '-', title.lower()).strip('-')}.md", text))
    add(name, {kind: doc}, items, True)

esc = lambda o: json.dumps(o, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
page = (here / "page.html").read_text(encoding="utf-8")
page = page.replace("@@DATA@@", esc({"root": root.as_posix(), "at": int(time.time() * 1000), "features": features, "tickets": tickets}))
page = page.replace("@@BODIES@@", esc(bodies))
out = root / ".scratch/.status/prototype.html"
out.parent.mkdir(exist_ok=True)
out.write_bytes(page.encode("utf-8"))
print(f"{out}  {len(page) // 1024} KB, {len(tickets)} tickets")
