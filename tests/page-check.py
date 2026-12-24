# /// script
# requires-python = ">=3.12"
# dependencies = ["playwright>=1.50,<2"]
# ///
"""Drive the written Ticket board page in Chrome. Run it as `bash tests/page-check.sh`.

Each group of cases builds its own scratch repo, writes the page with the board
script, and prints one `ok   - ` or `FAIL - ` line per case. An argument selects
the groups whose names it gives. Exit code: 0 all passed, 1 a case failed, 2 the
check could not run.

Overrides, for trying the check itself:
  PAGE_CHECK_BOARD   the board script to write the page with (a broken copy)
  PAGE_CHECK_CHROME  the Chrome executable to drive (a missing one)
"""

import os
import shutil
import statistics
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from pathlib import Path

from playwright.sync_api import Error as PlaywrightError
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
BOARD = Path(os.environ.get("PAGE_CHECK_BOARD") or ROOT / "skills/ticket-board/board.sh").resolve()
BASH = os.environ.get("PAGE_CHECK_BASH") or shutil.which("bash")
NARROW = 400  # px

failed: list[str] = []


def check(name: str, ok: bool, got: object = "") -> None:
    if ok:
        print(f"ok   - {name}", flush=True)
    else:
        print(f"FAIL - {name}" + (f": got {got}" if got != "" else ""), flush=True)
        failed.append(name)


def cannot_run(why: str) -> None:
    print(f"page-check: {why}, so nothing was checked", file=sys.stderr)
    sys.exit(2)


# Scratch repos


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text.encode())


def ticket(repo: Path, feature: str, number: int, title: str, status: str, blocked: str = "none", type_: str = "", body: str = "") -> None:
    kind = f"**Type:** {type_}\n\n" if type_ else ""
    write(
        repo / f".scratch/{feature}/issues/{number:02}-t.md",
        f"# {number:02}: {title}\n\n{kind}**Blocked by:** {blocked}\n\n**Status:** {status}\n\n{body}- [x] Done\n- [ ] To do\n",
    )


def small_repo(repo: Path) -> None:
    """Three Features with tickets and one with only a Spec; five open tickets, two closed."""
    ticket(repo, "login", 1, "Count failed sign-ins", "resolved")
    ticket(repo, "login", 2, "Lock after repeated failures", "ready-for-agent", "01")
    ticket(repo, "login", 3, "Unlock by email", "ready-for-agent", "02")
    ticket(repo, "export", 1, "Export the audit log as CSV", "claimed")
    ticket(repo, "export", 2, "Dropped: export as XML", "wontfix")
    ticket(repo, "a-feature-with-a-rather-long-folder-name", 1, "Triage a café report — and its follow-ups", "needs-triage")
    ticket(repo, "a-feature-with-a-rather-long-folder-name", 2, "Ask which sessions the lockout ends", "open", type_="grilling")
    write(repo / ".scratch/planned/spec.md", "# Planned\n\n**Status:** ready-for-agent\n")


BIG_STATUSES = ["ready-for-agent", "resolved", "claimed", "needs-triage", "resolved", "needs-info", "ready-for-human", "wontfix"]


def big_repo(repo: Path) -> None:
    """500 tickets across 25 Features: Specs, maps, blockers and mixed statuses."""
    # About 4 KB a ticket, the average in this repo, in lines of about 100 bytes.
    body = ("A line of the ticket's text, about as long as the lines a real ticket has, with `some code` in it.\n" * 40) + "\n"
    for f in range(25):
        name = f"feature-{f:02}"
        if f % 5 == 0:
            write(repo / f".scratch/{name}/map.md", f"# Map {f}\n\n## Notes\n\nWhat is known about area {f}.\n")
        else:
            write(repo / f".scratch/{name}/spec.md", f"# Spec {f}\n\n## Problem\n\n" + "A sentence of the Spec. " * 60 + "\n")
        for n in range(1, 21):
            ticket(
                repo, name, n, f"Ticket {n} of area {f}: tidy the {BIG_STATUSES[n % 8]} path",
                BIG_STATUSES[(n + f) % 8], blocked=f"{n - 1:02}" if n % 3 == 0 else "none",
                type_="research" if f % 5 == 0 else "", body=body,
            )


@contextmanager
def written_url(build, *args: str):
    """A scratch repo made by `build`, with its page written; gives the page's address."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:  # under main's scratch directory
        repo = Path(tmp) / "repo"
        repo.mkdir()
        # board.sh only needs the files; `git init` makes the scratch directory a repo of its own.
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        build(repo)
        run = subprocess.run([BASH, BOARD.as_posix(), "--html", "--no-open", *args], cwd=repo, capture_output=True, text=True, encoding="utf-8")
        page = repo / ".scratch/.status/index.html"
        if run.returncode != 0 or not page.is_file():
            raise RuntimeError(f"board.sh wrote no page (exit {run.returncode}):\n{run.stderr}")
        yield page.as_uri()


# Driving the page


@contextmanager
def opened(browser, url: str, width: int = 1280):
    """The page at `url`, with the script errors and the requests it makes as it is used."""
    context = browser.new_context(viewport={"width": width, "height": 800})
    page = context.new_page()
    errors: list[str] = []
    requests: list[str] = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("console", lambda m: m.type == "error" and errors.append(m.text))
    context.on("request", lambda r: r.url.split("#")[0] != url and requests.append(r.url))
    page.on("websocket", lambda ws: requests.append(ws.url))
    try:
        page.goto(url, wait_until="load")
        yield page, errors, requests
    finally:
        context.close()


def rows(page) -> list[str]:
    """The ticket rows showing, as `<feature>/<number>`."""
    return page.eval_on_selector_all(
        "#rows tr",
        "trs => trs.filter(tr => tr.cells.length === 7 && tr.checkVisibility())"
        ".map(tr => tr.cells[0].textContent + '/' + tr.cells[1].textContent)",
    )


LONG = "a-feature-with-a-rather-long-folder-name"
OPEN = [f"{LONG}/01", f"{LONG}/02", "export/01", "login/02", "login/03"]


def group_list(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        got = rows(page)
        check("list: the open tickets are listed, by feature and number", got == OPEN, got)
        counts = page.inner_text("#open-count"), page.inner_text("#closed-count")
        check("list: the headline counts open and closed tickets", counts == ("5", "2"), counts)
        check("list: a feature with only a Spec is listed with its note", page.locator("#rows", has_text="spec, no tickets yet").count() == 1)


def group_filter(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        page.select_option("#f-feature", "login")
        got = rows(page)
        check("filter: the feature filter narrows the tickets to that feature", got == ["login/02", "login/03"], got)
        page.select_option("#f-feature", "")
        got = rows(page)
        check("filter: choosing every feature brings the rest back", got == OPEN, got)


def group_search(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        page.fill("#f-title", "UNLOCK")
        got = rows(page)
        check("search: finds a title whatever its case", got == ["login/03"], got)
        page.fill("#f-title", "café")
        got = rows(page)
        check("search: finds a non-ASCII title", got == [f"{LONG}/01"], got)
        page.fill("#f-title", "no such title")
        got = rows(page)
        check("search: a title that matches nothing shows no tickets", got == [], got)
        page.fill("#f-title", "")
        got = rows(page)
        check("search: an empty search shows every ticket", got == OPEN, got)


def group_clean(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, errors, requests):
        # Use the page, so that a handler that throws or fetches is seen.
        page.select_option("#f-feature", "login")
        page.fill("#f-title", "lock")
        page.click("#f-reset")
        page.locator(".seg").first.hover()
        page.wait_for_timeout(300)
        listed = len(rows(page))
        check("clean: the page was drawn", listed == len(OPEN), f"{listed} rows")
        check("clean: no script errors", not errors, errors)
        check("clean: no network requests", not requests, requests)


def group_narrow(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        listed = len(rows(page))
        wide, view = page.evaluate("[document.documentElement.scrollWidth, document.documentElement.clientWidth]")
        check(f"narrow: the page does not scroll sideways at {NARROW} px", listed > 0 and wide <= view, f"{wide} px wide in {view}, {listed} rows")


# Milliseconds from the start of the navigation until the page has been painted.
SHOWN = "addEventListener('load', () => requestAnimationFrame(() => setTimeout(() => { window.shownAt = performance.now() })))"
# Milliseconds to choose a status, as the browser reports it (input, then change), and lay the page out.
APPLY = """value => {
  const select = document.getElementById('f-status'), start = performance.now();
  select.value = value;
  for (const type of ['input', 'change']) select.dispatchEvent(new Event(type, { bubbles: true }));
  document.body.offsetHeight;
  return performance.now() - start;
}"""


def group_speed(browser) -> None:
    # --all, so that today's page holds all 500 and not only the open ones.
    with written_url(big_repo, "--all") as url:
        loads, filters, listed, narrowed = [], [], 0, 0
        for _ in range(5):
            context = browser.new_context(viewport={"width": 1280, "height": 800})
            context.add_init_script(SHOWN)
            page = context.new_page()
            page.goto(url, wait_until="load")
            page.wait_for_function("window.shownAt !== undefined")
            loads.append(page.evaluate("window.shownAt"))
            listed = len(rows(page))
            filters.append(page.evaluate(APPLY, "claimed"))
            narrowed = len(rows(page))
            context.close()
        check("speed: the page lists 500 tickets", listed == 500, listed)
        check("speed: the filter narrows them", 0 < narrowed < 500, narrowed)
        print(f"       500 tickets: loaded in {statistics.median(loads):.0f} ms (slowest {max(loads):.0f} ms)")
        print(f"       500 tickets: filter applied in {statistics.median(filters):.0f} ms (slowest {max(filters):.0f} ms)")


GROUPS = {
    "list": group_list,
    "filter": group_filter,
    "search": group_search,
    "clean": group_clean,
    "narrow": group_narrow,
    "speed": group_speed,
}


def drive(wanted: list[str]) -> None:
    chrome = os.environ.get("PAGE_CHECK_CHROME")
    with sync_playwright() as playwright:
        try:
            # Headless: no window opens. `channel` is the installed Google Chrome, not Playwright's Chromium.
            browser = playwright.chromium.launch(headless=True, channel="chrome", executable_path=chrome)
        except PlaywrightError as e:
            cannot_run(f"Google Chrome is missing or won't start ({str(e).splitlines()[0]})")
        try:
            for name, group in GROUPS.items():
                if wanted and name not in wanted:
                    continue
                try:
                    group(browser)
                except Exception as e:  # a broken page fails its group, and the others still run
                    check(f"{name}: ran to the end", False, f"{type(e).__name__}: {e}")
        finally:
            browser.close()


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    wanted = sys.argv[1:]
    unknown = [w for w in wanted if w not in GROUPS]
    if unknown:
        cannot_run(f"no group named {', '.join(unknown)} (the groups: {', '.join(GROUPS)})")
    if not BASH:
        cannot_run("bash is missing")

    # Everything the run writes goes in one directory, removed at the end: the scratch repos,
    # and the profile and artifact directories that Playwright and Chrome can leave in temp.
    with tempfile.TemporaryDirectory(prefix="page-check-", ignore_cleanup_errors=True) as scratch:
        os.environ["TEMP"] = os.environ["TMP"] = os.environ["TMPDIR"] = tempfile.tempdir = scratch
        drive(wanted)
    if os.path.exists(scratch):
        check("cleanup: the scratch files are removed", False, scratch)

    if failed:
        print(f"FAILED: {len(failed)} case(s):")
        for name in failed:
            print(f"  {name}")
        return 1
    print("all passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
