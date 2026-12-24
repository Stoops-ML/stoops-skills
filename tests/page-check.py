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
    return page.evaluate(
        """[...document.querySelectorAll('#results .grp')].flatMap(g =>
             [...g.querySelectorAll('.row')].filter(r => r.checkVisibility())
               .map(r => g.querySelector('.name').textContent + '/' + r.querySelector('.num').textContent))"""
    )


def dropdown(key: str) -> str:
    return f".dd[data-k={key}]"


def open_dropdown(page, key: str) -> None:
    if page.get_attribute(dropdown(key), "open") is None:
        page.click(f"{dropdown(key)} summary")


def tick(page, key: str, *values: str, on: bool = True) -> None:
    open_dropdown(page, key)
    for value in values:
        page.set_checked(f'{dropdown(key)} input[value="{value}"]', on)


def press_all(page, key: str) -> None:
    """Press the dropdown's Deselect all / Select all button."""
    open_dropdown(page, key)
    page.click(f"{dropdown(key)} button[data-all]")


def summaries(page) -> list[str]:
    """What each closed dropdown says, in order."""
    return [" ".join(t.split()) for t in page.locator(".dd summary").all_inner_texts()]


def follow(page, link) -> None:
    """Click a link within the page, and let the page act on the new address."""
    link.click()
    page.evaluate("new Promise(done => setTimeout(done))")


def is_open(page, key: str) -> bool:
    return page.get_attribute(dropdown(key), "open") is not None


LONG = "a-feature-with-a-rather-long-folder-name"
OPEN = [f"{LONG}/01", f"{LONG}/02", "export/01", "login/02", "login/03"]
EVERY = [f"{LONG}/01", f"{LONG}/02", "export/01", "export/02", "login/01", "login/02", "login/03"]


def group_list(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        got = rows(page)
        check("list: the open tickets are listed, by feature and number", got == OPEN, got)
        counts = page.inner_text("#open-count"), page.inner_text("#closed-count")
        check("list: the headline counts open and closed tickets", counts == ("5", "2"), counts)
        got = summaries(page)
        check("list: everything starts ticked except resolved and wontfix", got == ["Feature all", "Status 4 of 6", "Type all", "Blocked all"], got)
        open_dropdown(page, "status")
        unticked = page.eval_on_selector_all(f"{dropdown('status')} input:not(:checked)", "is => is.map(i => i.value)")
        check("list: the two unticked statuses are the closed ones", unticked == ["resolved", "wontfix"], unticked)
        side = page.locator("#features a")
        names = side.locator(".name").all_inner_texts()
        check("list: the sidebar has every feature, one with only a Spec too", sorted(names) == sorted([LONG, "export", "login", "planned"]), names)
        got = side.filter(has_text="login").get_attribute("aria-label")
        check("list: a sidebar entry says its open count and how much is closed", got == "login: 2 open, 1 of 3 closed", got)
        got = side.filter(has_text="planned").get_attribute("aria-label")
        check("list: a feature with only a Spec says so", got == "planned: spec, no tickets yet", got)
        texts = [" ".join(t.split()) for t in page.locator("#results .row .st").all_inner_texts()]
        check("list: every row writes its status", texts == ["needs-triage", "open", "claimed", "ready-for-agent", "ready-for-agent"], texts)
        got = page.locator("#results .row", has_text="Unlock by email").inner_text()
        check("list: a row says what blocks it", "blocked by 02" in got, got)


def group_filter(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        tick(page, "feature", LONG, "export", on=False)
        got = rows(page)
        check("filter: unticking features hides their tickets", got == ["login/02", "login/03"], got)
        check("filter: the dropdown stays open while boxes are ticked", is_open(page, "feature"))
        check("filter: a closed dropdown says how much is ticked", summaries(page)[0] == "Feature 2 of 4", summaries(page)[0])
        page.keyboard.press("Escape")
        check("filter: Escape closes the dropdown", not is_open(page, "feature"))
        open_dropdown(page, "status")
        page.click("#open-count")
        check("filter: a click elsewhere closes the dropdown", not is_open(page, "status"))
        open_dropdown(page, "status")
        open_dropdown(page, "type")
        check("filter: opening a dropdown closes the other", not is_open(page, "status") and is_open(page, "type"))

        page.click("#reset")
        got = rows(page), summaries(page)[0]
        check("filter: Reset restores the starting state", got == (OPEN, "Feature all"), got)
        tick(page, "status", "claimed", on=False)
        tick(page, "type", "none", on=False)
        tick(page, "blocked", "free", on=False)
        page.keyboard.press("Escape")
        page.click("button[data-sort=title]")
        got = summaries(page)
        check("filter: every closed dropdown says how much is ticked", got == ["Feature all", "Status 3 of 6", "Type 1 of 2", "Blocked 1 of 2"], got)
        page.click("#reset")
        got = summaries(page), page.get_attribute("button[data-sort=n]", "aria-pressed")
        check("filter: Reset restores every filter and the sort", got == (["Feature all", "Status 4 of 6", "Type all", "Blocked all"], "true"), got)
        open_dropdown(page, "status")
        got = [" ".join(t.split()) for t in page.locator(f"{dropdown('status')} label .st").all_inner_texts()]
        check("filter: the Status dropdown writes each status", got == ["needs-triage", "ready-for-agent", "claimed", "resolved", "wontfix", "open"], got)
        page.keyboard.press("Escape")

        for key in ("feature", "status", "type", "blocked"):
            open_dropdown(page, key)
            first = page.evaluate(f"document.querySelector('{dropdown(key)} .pop').firstElementChild.textContent")
            press_all(page, key)
            none = rows(page)
            after = page.inner_text(f"{dropdown(key)} button[data-all]")
            check(f"filter: {key}: Deselect all, at the top, unticks everything and shows no tickets", first == "Deselect all" and none == [], (first, none))
            check(f"filter: {key}: with nothing ticked the button is Select all", after == "Select all", after)
            press_all(page, key)
            got = rows(page)
            check(f"filter: {key}: Select all ticks everything", got == (EVERY if key == "status" else OPEN), got)
            page.click("#reset")

        tick(page, "status", "resolved", "wontfix")
        got = rows(page)
        check("filter: ticking the closed statuses shows the closed tickets", got == EVERY, got)
        tick(page, "blocked", "free", on=False)
        got = rows(page)
        check("filter: with only blocked ticked, closed tickets don't show", got == ["login/03"], got)
        tick(page, "blocked", "free")
        tick(page, "blocked", "blocked", on=False)
        got = rows(page)
        check("filter: with only free ticked, closed tickets don't show", got == [f"{LONG}/01", f"{LONG}/02", "export/01", "login/02"], got)

        page.click("#reset")
        tick(page, "type", "none", on=False)
        got = rows(page)
        check("filter: tickets with no type can be unticked", got == [f"{LONG}/02"], got)

        page.click("#reset")
        follow(page, page.locator("#features a", has_text="login"))
        got = rows(page), summaries(page)[0]
        check("filter: a sidebar feature shows that feature's tickets", got == (["login/02", "login/03"], "Feature 1 of 4"), got)
        follow(page, page.locator("#all"))
        got = rows(page)
        check("filter: All tickets brings every feature back", got == OPEN, got)


def sort_repo(repo: Path) -> None:
    ticket(repo, "a", 1, "Zebra", "claimed")
    ticket(repo, "a", 2, "apple", "ready-for-agent")
    ticket(repo, "a", 10, "Mango", "needs-triage")
    ticket(repo, "b", 1, "Yak", "claimed")
    ticket(repo, "b", 2, "Ant", "needs-info")


def group_sort(browser) -> None:
    with written_url(sort_repo) as url, opened(browser, url) as (page, _, _):
        for key, want in (
            ("title", ["a/02", "a/10", "a/01", "b/02", "b/01"]),
            ("status", ["a/10", "a/02", "a/01", "b/02", "b/01"]),
            ("n", ["a/01", "a/02", "a/10", "b/01", "b/02"]),
        ):
            page.click(f"button[data-sort={key}]")
            got = rows(page)
            check(f"sort: by {key}, within each feature", got == want, got)
        first = page.locator("#results .grp summary").first
        first.click()
        got = rows(page)
        check("sort: a feature's group collapses", got == ["b/01", "b/02"], got)
        page.click("button[data-sort=title]")
        got = rows(page)
        check("sort: a collapsed group stays collapsed", got == ["b/02", "b/01"], got)
        first.click()
        got = rows(page)
        check("sort: a collapsed group opens again", len(got) == 5, got)


def group_address(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        page.click("button[data-sort=title]")
        want = rows(page), summaries(page)
        page.reload()
        got = rows(page), summaries(page)
        pressed = page.get_attribute("button[data-sort=title]", "aria-pressed")
        check("address: filters and sort survive a reload", got == want and pressed == "true" and "login/02" in got[0], got)
        follow(page, page.locator("#features a", has_text="export"))
        page.go_back()
        page.wait_for_function("!location.hash.includes('feature=')")
        got = rows(page), summaries(page)
        pressed = page.get_attribute("button[data-sort=title]", "aria-pressed")
        check("address: Back restores the filters and the sort", got == want and pressed == "true", (got, pressed))
        press_all(page, "type")
        page.reload()
        got = rows(page)
        check("address: a filter with nothing ticked survives a reload", got == [], got)
        for name, tail in (
            ("an unknown filter value", "#/?status=nonsense"),
            ("an unknown sort", "#/?sort=toString"),
            ("an unknown page", "#/no/such/page"),
            ("a broken escape", "#/?status=%E0%A4%A"),
        ):
            page.goto("about:blank")
            page.goto(url + tail)
            got = rows(page)
            check(f"address: {name} still shows a board", got == OPEN, got)
        page.goto("about:blank")
        page.goto(url + "#/?status=claimed&status=nonsense")
        got = rows(page)
        check("address: the known values of a filter still apply beside an unknown one", got == ["export/01"], got)


def fixed_parts(page) -> list:
    return [
        page.inner_text("#open-count"),
        page.inner_text("#closed-count"),
        page.locator("#features a .name").all_inner_texts(),
        page.locator("#features a").evaluate_all("els => els.map(e => e.getAttribute('aria-label'))"),
    ]


def group_fixed(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        bar = page.locator("#results .grp", has_text="login").locator("[role=img]")
        want = "2 ready-for-agent, 1 resolved"
        got = bar.get_attribute("aria-label"), (bar.get_attribute("title") or "").replace("\n", ", ")
        check("fixed: a status bar gives its exact counts on hover and to a screen reader", got == (want, want), got)
        before = fixed_parts(page)
        tick(page, "status", "ready-for-agent", on=False)
        tick(page, "status", "resolved")
        got = bar.get_attribute("aria-label")
        check("fixed: the status bar does not change with the filters", got == want, got)
        press_all(page, "feature")
        got = fixed_parts(page)
        check("fixed: the headline counts and the sidebar do not change with the filters", got == before, got)


def closed_repo(repo: Path) -> None:
    ticket(repo, "done", 1, "First", "resolved")
    ticket(repo, "done", 2, "Second", "wontfix")
    ticket(repo, "gone", 1, "Third", "resolved")
    write(repo / ".scratch/shut/spec.md", "# Shut\n\n**Status:** resolved\n")
    write(repo / ".scratch/planned/spec.md", "# Planned\n\n**Status:** ready-for-agent\n")


LONG_STATUS = "waiting-on-somebody-else-entirely"


def part_closed_repo(repo: Path) -> None:
    ticket(repo, "done", 1, "First", "resolved")
    ticket(repo, "live", 1, "Second", LONG_STATUS)


def bare_repo(repo: Path) -> None:
    write(repo / ".scratch/planned/spec.md", "# Planned\n\n**Status:** ready-for-agent\n")
    write(repo / ".scratch/charted/map.md", "# Charted\n")


def group_closed(browser) -> None:
    with written_url(closed_repo) as url, opened(browser, url) as (page, _, _):
        said = page.inner_text("#results")
        check("closed: with no open tickets the page says everything is closed", "Everything is closed" in said and rows(page) == [], said)
        tiles = page.locator("#results .tile .name").all_inner_texts()
        check("closed: there is a tile per finished feature", sorted(tiles) == ["done", "gone", "shut"], tiles)
        page.get_by_role("button", name="Show closed tickets").click()
        got = rows(page), page.locator("#results .tile").count()
        check("closed: its button shows the closed tickets", got == (["done/01", "done/02", "gone/01"], 0), got)
        page.click("#reset")
        follow(page, page.locator("#features a", has_text="gone"))
        got = page.inner_text("#results"), page.locator("#results .tile .name").all_inner_texts()
        check("closed: a finished feature chosen in the sidebar says it is closed", "Everything is closed" in got[0] and got[1] == ["gone"], got)
    with written_url(part_closed_repo) as url, opened(browser, url) as (page, _, _):
        got = page.locator("#results .row .st").get_attribute("title")
        check("closed: a status too long for its column is given in full on hover", got == LONG_STATUS, got)
        follow(page, page.locator("#features a", has_text="done"))
        said = page.inner_text("#results")
        check("closed: a finished feature among open ones says it is closed", "Everything here is closed" in said, said)
        page.get_by_role("button", name="Show closed tickets").click()
        got = rows(page)
        check("closed: and its button shows that feature's tickets", got == ["done/01"], got)
    with written_url(bare_repo) as url, opened(browser, url) as (page, errors, _):
        said = page.inner_text("#results")
        check("closed: a repo with no tickets shows a plain message", "No tickets under .scratch/" in said and "closed" not in said, said)
        names = page.locator("#features a .name").all_inner_texts()
        check("closed: features with a Spec or a map and no tickets are in the sidebar", sorted(names) == ["charted", "planned"], names)
        check("closed: no script errors with no tickets", not errors, errors)


BACKGROUND = "getComputedStyle(document.body).backgroundColor"


def group_theme(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        page.emulate_media(color_scheme="light")
        light = page.evaluate(BACKGROUND)
        page.emulate_media(color_scheme="dark")
        dark = page.evaluate(BACKGROUND)
        check("theme: the page follows the system's setting", light != dark, (light, dark))
        page.click("#theme")
        got = page.evaluate(BACKGROUND)
        check("theme: the toggle overrides it", got == light, got)
        page.reload()
        got = page.evaluate(BACKGROUND)
        check("theme: the choice is remembered", got == light, got)
        page.click("#theme")
        page.emulate_media(color_scheme="light")
        got = page.evaluate(BACKGROUND)
        check("theme: the toggle switches back", got == dark, got)


def group_search(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        page.fill("#q", "UNLOCK")
        got = rows(page)
        check("search: finds a title whatever its case", got == ["login/03"], got)
        page.reload()
        got = rows(page), page.input_value("#q")
        check("search: survives a reload", got == (["login/03"], "UNLOCK"), got)
        page.fill("#q", "café")
        got = rows(page)
        check("search: finds a non-ASCII title", got == [f"{LONG}/01"], got)
        page.fill("#q", "no such title")
        got = rows(page)
        check("search: a title that matches nothing shows no tickets", got == [], got)
        page.click("#reset")
        got = rows(page), page.input_value("#q")
        check("search: Reset clears it", got == (OPEN, ""), got)


def group_clean(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, errors, requests):
        # Use the page, so that a handler that throws or fetches is seen.
        tick(page, "feature", "export", on=False)
        press_all(page, "status")
        page.fill("#q", "lock")
        page.click("#reset")
        page.click("button[data-sort=status]")
        page.locator("#results [role=img]").first.hover()
        page.locator("#results .grp summary").first.click()
        page.click("#theme")
        page.locator("#features a", has_text="login").click()
        page.wait_for_timeout(300)
        listed = len(rows(page))
        check("clean: the page was drawn", listed == 2, f"{listed} rows")
        check("clean: no script errors", not errors, errors)
        check("clean: no network requests", not requests, requests)


# The parts of the page that scroll sideways or reach past its right edge.
SIDEWAYS = """() => {
  const view = document.documentElement.clientWidth;
  return [document.documentElement, ...document.querySelectorAll('body *')].filter(e => e.checkVisibility()).filter(e => {
    const scrolls = e === document.documentElement || ['auto', 'scroll'].includes(getComputedStyle(e).overflowX);
    return scrolls && e.scrollWidth > e.clientWidth || e.getBoundingClientRect().right > view + 0.5;
  }).map(e => e.tagName + '.' + e.className + ' ' + e.scrollWidth + '/' + e.clientWidth);
}"""


def group_narrow(browser) -> None:
    for name, build in (("open tickets", small_repo), ("everything closed", closed_repo)):
        with written_url(build) as url, opened(browser, url, width=NARROW) as (page, _, _):
            drawn = page.locator("#results .row, #results .tile").count()
            got = page.evaluate(SIDEWAYS)
            check(f"narrow: {name}: nothing scrolls sideways at {NARROW} px", drawn > 0 and not got, (drawn, got))
            for key in ("feature", "status", "type", "blocked"):
                open_dropdown(page, key)
                box = page.locator(f"{dropdown(key)} .pop").bounding_box()
                got = page.evaluate(SIDEWAYS)
                check(f"narrow: {name}: the {key} dropdown fits", box["x"] >= 0 and box["x"] + box["width"] <= NARROW and not got, (box, got))
    with written_url(small_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        tick(page, "status", "resolved", "wontfix")
        texts = [t.strip() for t in page.locator("#results .row .st").all_inner_texts()]
        check(f"narrow: every row still writes its status at {NARROW} px", len(texts) == 7 and all(texts), texts)
        check(f"narrow: closed tickets add no sideways scroll", not page.evaluate(SIDEWAYS), page.evaluate(SIDEWAYS))


# Milliseconds from the start of the navigation until the page has been painted.
SHOWN = "addEventListener('load', () => requestAnimationFrame(() => setTimeout(() => { window.shownAt = performance.now() })))"
# Milliseconds to tick or untick a status, the page's handlers and layout included.
APPLY = """value => {
  const box = document.querySelector(`.dd[data-k=status] input[value="${value}"]`), start = performance.now();
  box.click();
  document.body.offsetHeight;
  return performance.now() - start;
}"""


def group_speed(browser) -> None:
    with written_url(big_repo) as url:
        loads, filters, listed, narrowed = [], [], 0, 0
        for _ in range(5):
            context = browser.new_context(viewport={"width": 1280, "height": 800})
            context.add_init_script(SHOWN)
            page = context.new_page()
            page.goto(url, wait_until="load")
            page.wait_for_function("window.shownAt !== undefined")
            loads.append(page.evaluate("window.shownAt"))
            tick(page, "status", "resolved", "wontfix")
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
    "sort": group_sort,
    "address": group_address,
    "fixed": group_fixed,
    "closed": group_closed,
    "theme": group_theme,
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
