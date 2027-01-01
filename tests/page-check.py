# /// script
# requires-python = ">=3.12"
# dependencies = ["playwright>=1.50,<2"]
# ///
"""Drive the written Ticket board page in Chrome. Run it as `bash tests/page-check.sh`.

Each group of cases builds its own scratch repo, writes the page with the board
script, and prints one `ok   - ` or `FAIL - ` line per case. An argument selects
the groups whose names it gives, and `--except <group>` leaves that group out.
Exit code: 0 all passed, 1 a case failed, 2 the check could not run.

Overrides, for trying the check itself:
  PAGE_CHECK_BOARD   the board script to write the page with (a broken copy)
  PAGE_CHECK_CHROME  the Chrome executable to drive (a missing one)
"""

import json
import operator
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote, urlsplit
from urllib.request import url2pathname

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
def written_url(build, *args: str, name: str = "repo"):
    """A scratch repo made by `build`, with its page written; gives the page's address."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:  # under main's scratch directory
        repo = Path(tmp) / name
        repo.mkdir()
        # board.sh only needs the files; `git init` makes the scratch directory a repo of its own.
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        build(repo)
        yield write_page(repo, *args).as_uri()


def write_page(repo: Path, *args: str) -> Path:
    run = subprocess.run([BASH, BOARD.as_posix(), "--html", "--no-open", *args], cwd=repo, capture_output=True, text=True, encoding="utf-8")
    page = repo / ".scratch/.status/index.html"
    if run.returncode != 0 or not page.is_file():
        raise RuntimeError(f"board.sh wrote no page (exit {run.returncode}):\n{run.stderr}")
    return page


# Driving the page


@contextmanager
def opened(browser, url: str, width: int = 1280):
    """The page at `url`, with the script errors and the requests it makes as it is used, other
    than for its own version file on disk."""
    version_file = url.rsplit("/", 1)[0] + "/version.js"
    context = browser.new_context(viewport={"width": width, "height": 800})
    page = context.new_page()
    errors: list[str] = []
    requests: list[str] = []
    # On the context, so that a second tab's count too.
    context.on("weberror", lambda e: errors.append(str(e.error)))
    context.on("console", lambda m: m.type == "error" and errors.append(m.text))
    context.on("request", lambda r: r.url.split("#")[0] != url and r.url.split("?")[0] != version_file and requests.append(r.url))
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


def only_feature(page, name: str) -> None:
    """Leave one Feature ticked on the board."""
    press_all(page, "feature")
    tick(page, "feature", name)
    page.keyboard.press("Escape")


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
        check("list: the sidebar has every feature with tickets, not one with only a Spec", sorted(names) == sorted([LONG, "export", "login"]), names)
        got = side.filter(has_text="login").get_attribute("aria-label")
        check("list: a sidebar entry says its open count and how much is closed", got == "login: 2 open, 1 of 3 closed", got)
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
        check("filter: a closed dropdown says how much is ticked", summaries(page)[0] == "Feature 1 of 3", summaries(page)[0])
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
        only_feature(page, "login")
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
        page.wait_for_function("!location.hash.startsWith('#/feature/')")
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


def side_names(page) -> list[str]:
    """The Features the sidebar is showing, by name."""
    return sorted(page.locator("#features a:visible .name").all_inner_texts())


def counted(page) -> str:
    return " ".join(page.inner_text(".counts").split())


def sidebar_repo(repo: Path) -> None:
    """A Feature with open and closed tickets, a Completed one, and two without tickets."""
    ticket(repo, "live", 1, "Open one", "ready-for-agent")
    ticket(repo, "live", 2, "Closed one", "resolved")
    ticket(repo, "done", 1, "Finished lockout", "resolved")
    ticket(repo, "done", 2, "Dropped", "wontfix")
    write(repo / ".scratch/planned/spec.md", "# Planned\n\n**Status:** ready-for-agent\n")
    write(repo / ".scratch/shut/map.md", "# Shut\n")


def group_sidebar(browser) -> None:
    with written_url(sidebar_repo) as url, opened(browser, url) as (page, errors, _):
        box = page.get_by_role("checkbox", name="Hide completed features")
        got = box.is_checked(), side_names(page)
        check("sidebar: completed features are hidden at first, and ones without tickets left out", got == (True, ["live"]), got)
        want = "1 open across 1 feature and 3 closed across 2 features"
        check("sidebar: the counts say how many Features the tickets are in", counted(page) == want, counted(page))
        open_dropdown(page, "feature")
        got = sorted(page.locator(f"{dropdown('feature')} input").evaluate_all("is => is.map(i => i.value)"))
        check("sidebar: the Feature filter offers completed ones, and none without tickets", got == ["done", "live"], got)
        page.keyboard.press("Escape")
        tick(page, "status", "resolved")
        page.keyboard.press("Escape")
        got = rows(page)
        check("sidebar: the board still covers completed Features", got == ["done/01", "live/01", "live/02"], got)
        page.click("#reset")
        page.fill("#q", "lockout")
        got = page.inner_text("#results")
        check("sidebar: and so does search", "1 more match in closed tickets" in got, got)
        page.fill("#q", "planned")
        got = found(page)[1]
        check("sidebar: search still finds the Spec of a Feature without tickets", got == ["planned Spec"], got)
        page.click("#reset")
        box.uncheck()
        got = side_names(page), counted(page)
        check("sidebar: unticked, completed Features show, and the counts are the same", got == (["done", "live"], want), got)
        page.reload()
        got = box.is_checked(), side_names(page)
        check("sidebar: unticked survives a reload", got == (False, ["done", "live"]), got)
        tab = page.context.new_page()
        page.close()
        tab.goto(url)
        box = tab.get_by_role("checkbox", name="Hide completed features")
        got = box.is_checked(), side_names(tab)
        check("sidebar: and closing the tab", got == (False, ["done", "live"]), got)
        box.check()
        tab.reload()
        got = box.is_checked(), side_names(tab)
        check("sidebar: ticked again survives a reload", got == (True, ["live"]), got)
        for name in ("planned", "shut"):
            tab.goto(url + "#/feature/" + name)
            got = feature_title(tab)
            check(f"sidebar: {name}, without tickets, still has a page at its address", got == name, got)
        check("sidebar: no script errors", not errors, errors)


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
        check("closed: there is a tile per Completed feature, none for one without tickets", sorted(tiles) == ["done", "gone"], tiles)
        page.get_by_role("button", name="Show closed tickets").click()
        got = rows(page), page.locator("#results .tile").count()
        check("closed: its button shows the closed tickets", got == (["done/01", "done/02", "gone/01"], 0), got)
        page.click("#reset")
        only_feature(page, "gone")
        got = page.inner_text("#results"), page.locator("#results .tile .name").all_inner_texts()
        check("closed: a finished feature chosen on its own says it is closed", "Everything is closed" in got[0] and got[1] == ["gone"], got)
    with written_url(part_closed_repo) as url, opened(browser, url) as (page, _, _):
        got = page.locator("#results .row .st").get_attribute("title")
        check("closed: a status too long for its column is given in full on hover", got == LONG_STATUS, got)
        only_feature(page, "done")
        said = page.inner_text("#results")
        check("closed: a finished feature among open ones says it is closed", "Everything here is closed" in said, said)
        page.get_by_role("button", name="Show closed tickets").click()
        got = rows(page)
        check("closed: and its button shows that feature's tickets", got == ["done/01"], got)
    with written_url(bare_repo) as url, opened(browser, url) as (page, errors, _):
        said = page.inner_text("#results")
        check("closed: a repo with no tickets shows a plain message", "No tickets under .scratch/" in said and "closed" not in said, said)
        names = page.locator("#features a .name").all_inner_texts()
        check("closed: features with a Spec or a map and no tickets are not in the sidebar", names == [], names)
        page.fill("#q", "planned")
        got = found(page)[1], page.inner_text("#results")
        check("closed: with no tickets a search still lists the Specs that match", got[0] == ["planned Spec"] and "No tickets under .scratch/" in got[1], got)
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
        got = rows(page), page.input_value("#q"), urlsplit(page.url).fragment
        check("search: Reset clears it, from the address too", got == (OPEN, "", "/"), got)

    with written_url(search_repo) as url, opened(browser, url) as (page, errors, requests):
        page.add_init_script(PARSED)
        page.reload()
        parsed = "window.parsed.some(t => t.includes('hidden word'))"
        check("search: the texts aren't parsed before the first search", not page.evaluate(parsed))
        check("search: with no search there is no note", found(page) == ["", []], found(page))
        page.fill("#q", "ZANZIBAR")
        check("search: the texts are parsed by the first search", page.evaluate(parsed))
        got = rows(page)
        check("search: a word only in a ticket's body finds it, whatever its case", got == ["login/02", "login/03"], got)
        got = found(page)
        check("search: it gives the number of hidden closed matches", got[0].startswith("2 more matches in closed tickets. Show them"), got[0])
        check("search: it lists the Specs and maps that have the word", got[1] == ["export Map", "login Spec"], got[1])
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        got = rows(page)
        check("search: the status filter still applies", got == ["login/03"], got)
        tick(page, "feature", "export", on=False)
        page.keyboard.press("Escape")
        got = found(page)
        check("search: the Feature filter applies to the count and the documents", got[0].startswith("1 more match in closed tickets. Show it") and got[1] == ["login Spec"], got)
        tick(page, "blocked", "free", on=False)
        page.keyboard.press("Escape")
        got = found(page)
        check("search: hidden matches the blocked filter would still hide aren't counted", "closed" not in got[0], got)
        page.click("#reset")

        page.fill("#q", "zanzibar")
        follow(page, page.locator("#results .found a", has_text="Show them"))
        got = rows(page), found(page)[0], page.input_value("#q")
        check("search: the note's link shows the hidden matches, and then says nothing of them", got[0] == ["export/01", "login/01", "login/02", "login/03"] and "closed" not in got[1] and got[2] == "zanzibar", got)
        page.go_back()
        page.wait_for_function("!location.hash.includes('status=')")
        got = rows(page), page.input_value("#q")
        check("search: Back from there restores the search", got == (["login/02", "login/03"], "zanzibar"), got)
        follow(page, page.locator("#results .row").first)
        page.go_back()
        page.wait_for_function("!location.hash.startsWith('#/ticket/')")
        got = rows(page), page.input_value("#q"), urlsplit(page.url).fragment
        check("search: survives Back from a ticket, and is in the address", got == (["login/02", "login/03"], "zanzibar", "/?q=zanzibar"), got)

        page.fill("#q", "only in an open ticket")
        got = rows(page), found(page)
        check("search: with no hidden matches and no documents it says nothing", got == (["login/02"], ["", []]), got)
        for name, address, want in (("login Spec", "login/spec", "login"), ("export Map", "export/map", "export")):
            page.fill("#q", "zanzibar")
            follow(page, page.locator("#results .found a", has_text=name))
            got = feature_title(page), urlsplit(page.url).fragment.split("?")[0]
            check(f"search: the {name} link opens that document", got == (want, "/feature/" + address), got)
            follow(page, page.locator("#feature .crumb a"))
        page.fill("#q", "quixotic")
        got = rows(page), found(page), page.inner_text("#results")
        check("search: a word only in a map lists the map and no tickets", got[0] == [] and got[1][1] == ["export Map"] and "No tickets match" in got[2], got)

        for text, number in SPECIAL:
            page.fill("#q", text)
            got = rows(page)
            page.reload()
            again = rows(page), page.input_value("#q")
            check(f"search: {text} is found literally, also after a reload", got == [f"odd/{number:02}"] and again == (got, text), (got, again))
        check("search: none of it becomes an element", page.locator("#results b").count() == 0)
        check("search: no script errors", not errors, errors)
        check("search: no network requests", not requests, requests)


SPECIAL = [("<b>", 1), (".*", 2), ("\\", 3), ("%", 4), ("&", 5)]


def search_repo(repo: Path) -> None:
    ticket(repo, "login", 1, "Count", "resolved", body="About Zanzibar, a hidden word.\n\n")
    ticket(repo, "login", 2, "Lock", "claimed", body="About zanzibar. Only in an open ticket.\n\n")
    ticket(repo, "login", 3, "Zanzibar in the title", "ready-for-agent", "02")
    ticket(repo, "export", 1, "Dropped", "wontfix", body="About ZanziBar.\n\n")
    write(repo / ".scratch/login/spec.md", "# Spec\n\nZanzibar.\n")
    write(repo / ".scratch/export/map.md", "# Map\n\nZanzibar and Quixotic.\n")
    for text, number in SPECIAL:
        ticket(repo, "odd", number, f"Odd {number}", "claimed", body=f"Has {text} in it.\n\n")


def found(page) -> list:
    """What the search's note says, and the documents it links."""
    note = page.locator("#results .found")
    if not note.count():
        return ["", []]
    return [" ".join(note.inner_text().split()), note.locator("a[href^='#/feature/']").all_inner_texts()]


# The controls showing that Tab doesn't come to.
def unreached(page) -> list[str]:
    total = page.evaluate("""() => { window.controls = [...document.querySelectorAll('a[href], button, input, summary')]
        .filter(e => e.checkVisibility() && !e.disabled); return window.controls.length }""")
    page.evaluate("document.activeElement.blur(); scrollTo(0, 0)")
    seen: set[int] = set()
    for _ in range(total + 5):
        page.keyboard.press("Tab")
        seen.add(page.evaluate("window.controls.indexOf(document.activeElement)"))
    return page.evaluate("seen => window.controls.filter((e, i) => !seen.includes(i)).map(e => e.outerHTML.slice(0, 80))", list(seen))


def focused(page) -> str:
    """The focused ticket row, as `<feature>/<number>`, or what else has the focus."""
    return page.evaluate(
        """(() => { const a = document.activeElement, g = a.closest('.grp');
             return !a.matches('.row') ? a.tagName + '#' + a.id : (g ? g.querySelector('.name').textContent + '/' : '') + a.querySelector('.num').textContent })()"""
    )


def press(page, key: str, times: int = 1) -> str:
    for _ in range(times):
        page.keyboard.press(key)
    return focused(page)


def group_keyboard(browser) -> None:
    with written_url(feature_repo) as url, opened(browser, url) as (page, errors, _):
        got = press(page, "j"), press(page, "j"), press(page, "k")
        check("keyboard: j and k move between the tickets", got == ("login/02", "login/03", "login/02"), got)
        got = press(page, "k"), press(page, "j", 5)
        check("keyboard: they stop at the ends", got == ("login/02", "login/03"), got)
        press(page, "k")
        page.keyboard.press("Enter")
        page.wait_for_function("document.querySelector('#ticket h1')")
        check("keyboard: Enter opens the focused ticket", title(page) == "Second", title(page))
        got = press(page, "/")
        check("keyboard: / reaches search from a ticket's page too", got == "INPUT#q" and page.locator("#results").is_visible(), got)
        page.keyboard.type("jk/")
        got = page.input_value("#q"), focused(page)
        check("keyboard: in the search box j, k and / are only typed", got == ("jk/", "INPUT#q"), got)
        page.click("#reset")
        got = press(page, "/"), page.input_value("#q")
        check("keyboard: / focuses search without typing into it", got == ("INPUT#q", ""), got)

        page.evaluate("document.activeElement.blur()")
        for key in ("Control+j", "Alt+j", "Meta+j", "Control+/", "Alt+/", "Meta+/"):
            page.keyboard.press(key)
            got = focused(page)
            check(f"keyboard: {key} is left alone", got == "BODY#", got)
        page.evaluate("""() => { window.taken = []; addEventListener('keydown', e => e.defaultPrevented && window.taken.push(e.key)) }""")
        for key in ("Control+k", "Alt+k", "Meta+k"):
            page.keyboard.press(key)
        check("keyboard: and isn't swallowed", page.evaluate("window.taken") == [], page.evaluate("window.taken"))

        page.locator("#results .grp summary").first.click()
        page.evaluate("document.activeElement.blur()")
        got = press(page, "j")
        check("keyboard: a collapsed group's tickets are passed over", got != "login/02", got)
        page.locator("#results .grp summary").first.click()

        got = unreached(page)
        check("keyboard: Tab reaches every control on the board", not got, got)
        open_dropdown(page, "status")
        got = unreached(page)
        check("keyboard: Tab reaches every control in an open dropdown", not got, got)
        page.keyboard.press("Escape")
        page.goto(url + "#/ticket/login/02")
        got = unreached(page)
        check("keyboard: Tab reaches every control on a ticket's page", not got, got)
        page.goto(url + "#/feature/login")
        got = unreached(page)
        check("keyboard: Tab reaches every control on a Feature's page", not got, got)
        page.evaluate("document.activeElement.blur()")
        got = press(page, "j"), press(page, "j")
        check("keyboard: j moves through a Feature's page's tickets", got == ("02", "03"), got)
        check("keyboard: no script errors", not errors, errors)

    with written_url(long_repo) as url, opened(browser, url) as (page, errors, _):
        press(page, "j", 40)
        press(page, "k", 30)
        got = page.evaluate("[document.activeElement.getBoundingClientRect().top, document.querySelector('.top').getBoundingClientRect().bottom]")
        check("keyboard: a ticket moved to isn't left under the filter row", got[0] >= got[1] - 1, got)
        check("keyboard: no script errors on a long board", not errors, errors)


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
        listed = page.locator("#feature .row").count()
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
    with written_url(flags_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        tick(page, "status", "resolved", "wontfix")
        page.keyboard.press("Escape")
        for name, address in (("flagged rows", "#/"), ("a flagged ticket's page", "#/ticket/a/01")):
            page.goto(url + address)
            got = page.locator(".flag:visible").count(), page.evaluate(SIDEWAYS)
            check(f"narrow: {name}: the reasons show and nothing scrolls sideways", got[0] > 0 and not got[1], got)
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
    with written_url(ticket_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        page.goto(url + "#/ticket/login/02")
        got = title(page), page.evaluate(SIDEWAYS)
        check(f"narrow: a ticket's page doesn't scroll sideways at {NARROW} px", bool(got[0]) and not got[1], got)
    with written_url(feature_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        page.goto(url + "#/feature/login")
        got = feature_title(page), page.evaluate(SIDEWAYS)
        check(f"narrow: a Feature's page doesn't scroll sideways at {NARROW} px", bool(got[0]) and not got[1], got)


# Milliseconds from the start of the navigation until the page has been painted.
SHOWN = "addEventListener('load', () => requestAnimationFrame(() => setTimeout(() => { window.shownAt = performance.now() })))"
# Milliseconds to tick or untick a status, the page's handlers and layout included.
APPLY = """value => {
  const box = document.querySelector(`.dd[data-k=status] input[value="${value}"]`), start = performance.now();
  box.click();
  document.body.offsetHeight;
  return performance.now() - start;
}"""


# Milliseconds to search, the page's handlers and layout included; the first also parses the texts.
SEARCH = """text => {
  const box = document.getElementById('q'), start = performance.now();
  box.value = text;
  box.dispatchEvent(new Event('input', { bubbles: true }));
  document.body.offsetHeight;
  return performance.now() - start;
}"""


# Milliseconds to open the first ticket listed: the address, the texts' parse, the page and its layout.
OPEN_TICKET = """() => new Promise(done => {
  const row = document.querySelector('#results .row'), start = performance.now();
  if (!row.href) return done(0);  // an older board, tried for comparison, has no ticket pages
  addEventListener('hashchange', () => { document.body.offsetHeight; done(performance.now() - start) }, { once: true });
  row.click();
})"""


def group_speed(browser) -> None:
    with written_url(big_repo) as url:
        loads, reload_times, filters, searches, first_opens, opens, listed, narrowed, matched = [], [], [], [], [], [], 0, 0, 0
        for _ in range(5):
            context = browser.new_context(viewport={"width": 1280, "height": 800})
            context.add_init_script(SHOWN)
            page = context.new_page()
            page.goto(url, wait_until="load")
            page.wait_for_function("window.shownAt !== undefined")
            loads.append(page.evaluate("window.shownAt"))
            # Before any search or ticket, so this open is the one that parses the texts.
            first_opens.append(page.evaluate(OPEN_TICKET))
            page.goto(url, wait_until="load")
            page.evaluate("scrollTo(0, document.body.scrollHeight / 2)")
            page.reload(wait_until="load")  # the texts are unparsed again
            page.wait_for_function("window.shownAt !== undefined")
            reload_times.append(page.evaluate("window.shownAt"))
            page.evaluate("scrollTo(0, 0)")
            tick(page, "status", "resolved", "wontfix")
            listed = len(rows(page))
            filters.append(page.evaluate(APPLY, "claimed"))
            narrowed = len(rows(page))
            searches.append(page.evaluate(SEARCH, "a line of the ticket"))
            matched = len(rows(page))
            opens.append(page.evaluate(OPEN_TICKET))
            context.close()
        check("speed: the page lists 500 tickets", listed == 500, listed)
        check("speed: the filter narrows them", 0 < narrowed < 500, narrowed)
        check("speed: a search every text matches keeps them all", matched == narrowed, (matched, narrowed))
        # The Spec's limits, held to the median of the five runs.
        for what, times, limit, holds in (
            ("the board loads within 300 ms", loads, 300, operator.le),
            ("the board reloads halfway down within 300 ms", reload_times, 300, operator.le),
            ("a filter applies in under 50 ms", filters, 50, operator.lt),
            ("the first search, which parses the texts, takes under 50 ms", searches, 50, operator.lt),
            ("the first ticket opened, which parses the texts, takes under 50 ms", first_opens, 50, operator.lt),
            ("a ticket opens in under 50 ms", opens, 50, operator.lt),
        ):
            took = f"median {statistics.median(times):.0f} ms, slowest {max(times):.0f} ms"
            print(f"       500 tickets: {what}: {took}")
            check(f"speed: {what}", holds(statistics.median(times), limit), took)


# Ticket pages

# A ticket with all the markdown the Spec lists, and text that must stay text.
RICH = r"""# 02: Show the *whole* ticket

**Type:** task

**Blocked by:** 01, 09 (not written yet)

**Status:** claimed

## What to build

A paragraph with **bold**, *italic*, _also italic_, `code <b>` and a [web link](https://example.com/a?b=1&c=2).
It goes on to a second line, where snake_case_name and 2 * 3 * 4 stay as they are.

- [ ] Not done yet
- [x] Done already
  - nested item
    1. deeper, numbered
- plain item

| Column | Other |
|--------|-------|
| a \| b | `c`   |

```sh
Status: not a header field
<script>window.ran = "fence"</script>
```

> A quote with **bold**.

---

<img src=x onerror="window.ran = 'img'">
<script>window.ran = "script"</script>
[click me](javascript:window.ran='link')
[outside](../../../../outside.txt)
[a file](../../../lib/some%20file.sh)

**bold with `a**b`** then *italic with `src/*`* end.

![an image](picture.png)
"""


def ticket_repo(repo: Path) -> None:
    write(repo / ".scratch/login/issues/01-first.md", "# 01: Count failed sign-ins\n\n**Status:** resolved\n")
    write(repo / ".scratch/login/issues/02-rich.md", RICH.replace("\n", "\r\n"))
    write(repo / ".scratch/login/issues/03-last.md", "# 03: Unlock by email\n\n**Blocked by:** 2\n\n**Status:** ready-for-agent\n\nNo final newline")
    write(repo / ".scratch/twins/issues/01-one.md", "# 01: First twin\n\n**Status:** claimed\n\nBody of the first.\n")
    write(repo / ".scratch/login/issues/04-why.md", "# 04: Explains\n\n**Blocked by:** export ticket 01 (the writer), which edits the same file.\n\n**Status:** claimed\n")
    write(repo / ".scratch/login/issues/05-span.md", "# 05: Span\n\n**Status:** claimed\n\n```bash run.sh``` is the command.\n\n- [ ] After it\n")
    write(repo / ".scratch/twins/issues/01-two.md", "# 01: Second twin\n\n**Status:** claimed\n\nBody of the second.\n")
    write(repo / ".scratch/twins/issues/02-empty.md", "")


def title(page) -> str:
    return page.inner_text("#ticket h1") if page.locator("#ticket h1").is_visible() else ""


def open_ticket(page, text: str) -> None:
    follow(page, page.locator("#results .row", has_text=text))


def detail(page, term: str) -> list[str]:
    """What the ticket's side column says under `term`, one entry per link or note."""
    return page.evaluate(
        """term => { const dt = [...document.querySelectorAll('#ticket dt')].find(d => d.textContent === term);
             return dt ? [...dt.nextElementSibling.children].map(c => c.textContent + (c.tagName === 'A' ? '' : ' (no link)')) : [] }""",
        term,
    )


def repo_of(url: str) -> Path:
    return Path(url2pathname(urlsplit(url).path)).parents[2]


# Records the start of every string the page parses as JSON.
PARSED = """window.parsed = []; const parse = JSON.parse;
JSON.parse = function (text) { window.parsed.push(String(text)); return parse.apply(this, arguments) };"""


def group_ticket(browser) -> None:
    with written_url(ticket_repo) as url, opened(browser, url) as (page, errors, requests):
        page.add_init_script(PARSED)
        page.reload()
        early = page.evaluate("window.parsed.some(t => t.includes('What to build'))")
        parsed = page.evaluate("window.parsed.length")
        check("ticket: the texts aren't parsed while only the board is shown", parsed > 0 and not early, (parsed, early))
        open_ticket(page, "Show the *whole* ticket")
        late = page.evaluate("window.parsed.some(t => t.includes('What to build'))")
        check("ticket: they are parsed once a ticket is opened", late)
        check("ticket: a row opens its ticket", title(page) == "Show the *whole* ticket" and not page.locator("#results").is_visible(), title(page))
        address = page.url
        check("ticket: the ticket has its own address", address.endswith("#/ticket/login/02"), address)
        got = detail(page, "Status"), detail(page, "Type")
        check("ticket: it shows its status and type", [g[0].split(" (")[0] for g in got if g] == ["claimed", "task"], got)
        page.reload()
        check("ticket: the address can be reloaded", title(page) == "Show the *whole* ticket", title(page))
        with opened(browser, url) as (other, _, _):
            other.goto(address)
            other.reload()
            check("ticket: the address opens in a new tab", title(other) == "Show the *whole* ticket", title(other))
        href = None
        follow(page, page.locator("#ticket .crumb a").first)
        href = page.locator("#results .row", has_text="Unlock by email").get_attribute("href")
        check("ticket: a row is a link to the ticket's address", href == "#/ticket/login/03", href)
        for gone in ("#/ticket/login/07", "#/ticket/nope/01", "#/ticket/login", "#/ticket/%E0%A4%A/01"):
            page.goto("about:blank")
            page.goto(url + gone)
            got = rows(page)
            check(f"ticket: the address {gone} shows the board", "login/02" in got and title(page) == "", got)

        page.goto(url + "#/ticket/login/02")
        got = detail(page, "Blocked by")
        check("ticket: it links what blocks it, and says which is missing", got == ["01 Count failed sign-ins", "09 is missing (no link)"], got)
        got = detail(page, "Blocks"), detail(page, "Previous"), detail(page, "Next")
        check("ticket: it links what it blocks, and the previous and next ticket", got == (["03 Unlock by email"], ["01 Count failed sign-ins"], ["03 Unlock by email"]), got)
        for term, want in (("Previous", "Count failed sign-ins"), ("Next", "Unlock by email"), ("Blocks", "Unlock by email"), ("Blocked by", "Count failed sign-ins")):
            page.goto(url + ("#/ticket/login/02"))
            follow(page, page.locator(f"#ticket dt:text-is('{term}') + dd a").first)
            check(f"ticket: the {term} link goes to the right ticket", title(page) == want, title(page))
        page.goto(url + "#/ticket/login/01")
        got = title(page), detail(page, "Previous"), detail(page, "Next")
        check("ticket: the first ticket has a next ticket and no previous one", got == ("Count failed sign-ins", [], ["02 Show the *whole* ticket"]), got)
        page.goto(url + "#/ticket/login/04")
        said = page.inner_text("#ticket .md")
        check("markdown: a Blocked by line that says more than numbers stays in the text", "export ticket 01 (the writer), which edits the same file." in said, said)

        page.goto(url + "#/ticket/login/05")
        got = page.locator("#ticket .md pre").count(), page.locator("#ticket .md input[type=checkbox]").count()
        check("markdown: a line that starts with a three-backtick code span opens no fence", got == (0, 1), got)

        page.goto(url + "#/ticket/login/02")
        md = page.locator("#ticket .md")
        said = md.inner_text()
        counts = {sel: md.locator(sel).count() for sel in ("h2", "strong", "em", "pre code", "blockquote strong", "hr", "table th", "table td", "ul ul ol li")}
        check("markdown: headings, emphasis, code, quotes, rules, tables and nested lists are formatted", counts == {"h2": 1, "strong": 3, "em": 3, "pre code": 1, "blockquote strong": 1, "hr": 1, "table th": 2, "table td": 2, "ul ul ol li": 1}, counts)
        boxes = md.locator("input[type=checkbox]").evaluate_all("is => is.map(i => [i.checked, i.disabled, i.parentElement.textContent.trim().split('nested')[0]])")
        check("markdown: criteria are ticked and unticked boxes", boxes == [[False, True, "Not done yet"], [True, True, "Done already"]], boxes)
        cells = md.locator("table td").all_inner_texts()
        check("markdown: an escaped pipe stays in its cell", cells == ["a | b", "c"], cells)
        check("markdown: underscores in words and spaced asterisks stay", "snake_case_name and 2 * 3 * 4" in said, said)
        header = [w for w in ("Blocked by", "Type:", "Status: claimed", "Show the") if w in said]
        check("markdown: the header fields and title aren't repeated", not header and "Status: not a header field" in said, header)
        link = md.locator("a", has_text="web link")
        got = link.get_attribute("href"), link.get_attribute("target")
        check("markdown: a web link opens in a new tab", got == ("https://example.com/a?b=1&c=2", "_blank"), got)
        hrefs = md.locator("a").evaluate_all("as => as.map(a => a.getAttribute('href'))")
        check("unsafe: only web links and links within the repo are links", len(hrefs) == 2 and all(h.startswith(("https://", "vscode://file/")) for h in hrefs), hrefs)
        inside = md.locator("a", has_text="a file").get_attribute("href")
        check("markdown: a link to a repo file opens in VS Code", inside.startswith("vscode://file/") and inside.endswith("/repo/lib/some%20file.sh"), inside)
        shown = [w for w in ("<img src=x onerror=", "<script>window.ran = \"script\"</script>", "<script>window.ran = \"fence\"</script>", "[click me](javascript:window.ran='link')", "[outside](../../../../outside.txt)", "code <b>") if w not in said]
        check("unsafe: HTML, script and javascript links are shown as text", not shown, shown)
        got = md.locator("strong code, em code").all_inner_texts()
        check("markdown: emphasis around a code span with an asterisk keeps both", got == ["a**b", "src/*"], got)
        check("markdown: an image is plain text", "![an image](picture.png)" in said, said)
        ran = page.evaluate("window.ran || null"), page.locator("#ticket img, #ticket script, #ticket .md b").count()
        check("unsafe: none of it runs or becomes an element", ran == (None, 0), ran)

        page.goto(url + "#/ticket/login/03")
        check("ticket: a text with no final newline is shown", "No final newline" in page.inner_text("#ticket .md"))
        page.goto(url)
        seen = {}
        for text in ("First twin", "Second twin"):
            open_ticket(page, text)
            seen[text] = (title(page), urlsplit(page.url).fragment, page.inner_text("#ticket .md").strip())
            page.go_back()
            page.wait_for_function("!location.hash.startsWith('#/ticket/')")
        check("ticket: two tickets with one number each have their own address",
              [v[0] for v in seen.values()] == list(seen) and seen["First twin"][1] != seen["Second twin"][1]
              and [v[2] for v in seen.values()] == ["Body of the first.", "Body of the second."], seen)
        follow(page, page.locator("#results .grp", has_text="twins").locator(".row").last)
        got = title(page), page.inner_text("#ticket .md").strip(), urlsplit(page.url).fragment
        check("ticket: an empty ticket file has a page at its own address", got == ("(no title)", "", "/ticket/twins/02"), got)
        check("ticket: no script errors", not errors, errors)
        check("ticket: no network requests", not requests, requests)


def group_path(browser) -> None:
    with written_url(ticket_repo, name="my repo") as url, opened(browser, url) as (page, errors, _):
        page.context.grant_permissions(["clipboard-read", "clipboard-write"])
        page.goto(url + "#/ticket/login/02")
        page.reload()
        file = repo_of(url) / ".scratch/login/issues/02-rich.md"
        shown = page.inner_text("#ticket .path code")
        native = os.path.isabs(shown) and os.path.samefile(shown, file) and ("/" not in shown if os.sep == "\\" else True)
        check("path: the path is absolute and in the system's form", native and "my repo" in shown, shown)
        href = page.get_attribute("#ticket .path a", "href")
        want = "vscode://file/" + quote(shown.replace("\\", "/").lstrip("/"), safe="/:")
        check("path: the VS Code link is right for a path with a space", href == want and "my%20repo" in href, (href, want))
        for how in ("", "refused"):
            if how:
                page.add_init_script("navigator.clipboard.writeText = () => Promise.reject(new Error('refused'))")
                page.reload()
            page.evaluate("navigator.clipboard.readText().then(() => 0)")
            page.evaluate("""() => { const a = document.createElement('textarea'); a.value = 'before'; document.body.append(a);
                                  a.select(); document.execCommand('copy'); a.remove() }""")
            page.click("#ticket .path button")
            page.wait_for_function("document.querySelector('#said').textContent !== ''")
            got = page.evaluate("navigator.clipboard.readText()"), page.inner_text("#said")
            name = "path: the copy button copies exactly the path shown and says so" + (" when the clipboard API is refused" if how else "")
            check(name, got == (shown, "Copied"), got)
        check("path: no script errors", not errors, errors)


def long_repo(repo: Path) -> None:
    for n in range(1, 61):
        ticket(repo, "long", n, f"Ticket number {n}", "claimed" if n % 2 else "ready-for-agent", body="Text.\n\n" * 80)


def group_back(browser) -> None:
    with written_url(long_repo) as url, opened(browser, url) as (page, errors, _):
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        page.click("button[data-sort=title]")
        page.evaluate("scrollTo(0, 400)")
        page.wait_for_timeout(100)
        state = lambda: (rows(page), summaries(page), page.get_attribute("button[data-sort=title]", "aria-pressed"), page.evaluate("scrollY"))
        want = state()
        check("back: the board is scrolled before leaving", want[3] == 400, want[3])
        visible = page.evaluate("[...document.querySelectorAll('#results .row')].findIndex(r => r.getBoundingClientRect().top > 200)")
        for name, leave in (("", lambda: None), (" after reading further and reloading the ticket", lambda: (page.evaluate("scrollTo(0, 900)"), page.reload()))):
            follow(page, page.locator("#results .row").nth(visible))
            top = page.evaluate("scrollY")
            check(f"back: a ticket opens at its top{name}", top == 0, top)
            leave()
            page.go_back()
            page.wait_for_function("!location.hash.startsWith('#/ticket/')")
            page.wait_for_timeout(100)
            got = state()
            check(f"back: Back restores the filters, sort and scroll position{name}", got == want, (got[1:], want[1:]))
        follow(page, page.locator("#results .row").nth(visible))
        follow(page, page.locator("#ticket .crumb a").first)
        page.wait_for_timeout(100)
        got = state()
        check("back: the ticket's link to the board does the same", got == want, (got[1:], want[1:]))
        tick(page, "status", "claimed")
        tick(page, "status", "ready-for-agent", on=False)
        page.keyboard.press("Escape")
        want = state()
        visible = page.evaluate("[...document.querySelectorAll('#results .row')].findIndex(r => r.getBoundingClientRect().top > 200)")
        follow(page, page.locator("#results .row").nth(visible))
        page.go_back()
        page.wait_for_function("!location.hash.startsWith('#/ticket/')")
        page.wait_for_timeout(100)
        got = state()
        check("back: a filter changed just before opening a ticket keeps the position", want[3] > 0 and got == want, (got[1:], want[1:]))
        check("back: no script errors", not errors, errors)


# Feature pages

SPEC = """# Sign-in spec

**Status:** ready-for-agent

## Problem

See [the first ticket](issues/01-first.md), [the map](map.md), [the other Spec](../bare-spec/spec.md#part),
[the script](../../lib/a.sh), [the web](https://example.com/) and [elsewhere](../../../x.md).

""" + "Filler.\n\n" * 60 + """## Notes

First notes.

""" + "Filler.\n\n" * 60 + """## Notes

Second notes.

```
## Not a section
```

""" + "Filler.\n\n" * 60


def feature_repo(repo: Path) -> None:
    write(repo / ".scratch/login/spec.md", SPEC.replace("\n", "\r\n"))
    write(repo / ".scratch/login/map.md", "# Sign-in map\n\n## Fog\n\nSee [the Spec](spec.md) and [ticket 2](./issues/02-second.md).\n")
    write(repo / ".scratch/login/issues/01-first.md", "# 01: First\n\n**Status:** resolved\n\nBack to [the Spec](../spec.md).\n")
    write(repo / ".scratch/login/issues/02-second.md", "# 02: Second\n\n**Status:** claimed\n")
    write(repo / ".scratch/login/issues/03-third.md", "# 03: Third\n\n**Status:** ready-for-agent\n")
    write(repo / ".scratch/bare-spec/spec.md", "# Bare Spec\n\n## Only part\n\nText.\n")
    write(repo / ".scratch/charted/map.md", "# Charted map\n\nNo sections here.\n")
    ticket(repo, "tickets only", 1, "Alone", "resolved")


def feature_title(page) -> str:
    return page.inner_text("#feature h1") if page.locator("#feature h1").is_visible() else ""


def listed(page) -> list[str]:
    """The numbers of the tickets on the Feature's page, in order."""
    # Not inner text: a row that isn't painted yet has none.
    return page.locator("#feature .row:visible .num").all_text_contents()


def tabs(page) -> list:
    return page.locator("#feature .tabs a").evaluate_all("as => as.map(a => [a.textContent, a.getAttribute('aria-current') === 'page'])")


def outline(page) -> list[str]:
    return page.locator("#feature .outline button").all_inner_texts()


def top_of(page, selector: str, nth: int) -> float:
    return page.locator(selector).nth(nth).evaluate("e => e.getBoundingClientRect().top")


def group_feature(browser) -> None:
    with written_url(feature_repo, name="my repo") as url, opened(browser, url) as (page, errors, requests):
        check("feature: with no Feature named the page starts on the board", feature_title(page) == "" and page.locator("#results").is_visible())
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        follow(page, page.locator("#features a", has_text="login"))
        got = feature_title(page), urlsplit(page.url).fragment, page.locator("#results").is_visible()
        check("feature: a sidebar entry opens the Feature's page, with the board's filters", got == ("login", "/feature/login?status=ready-for-agent", False), got)
        got = listed(page)
        check("feature: it lists the tickets the filters let through", got == ["03"], got)
        got = page.locator("#features a[aria-current]").all_inner_texts()
        check("feature: the sidebar marks the Feature showing", len(got) == 1 and got[0].startswith("login"), got)
        said = " ".join(page.inner_text("#feature .progress").split())
        bar = page.locator("#feature .progress [role=img]").get_attribute("aria-label")
        check("feature: it shows the progress", said == "2 open, 1 closed" and bar == "1 ready-for-agent, 1 claimed, 1 resolved", (said, bar))
        follow(page, page.locator("#feature .row", has_text="Third"))
        check("feature: its rows open their tickets", title(page) == "Third", title(page))
        follow(page, page.locator("#ticket .crumb a", has_text="login"))
        check("feature: a ticket's breadcrumb leads to its Feature", feature_title(page) == "login", feature_title(page))
        follow(page, page.locator("#feature .crumb a"))
        got = rows(page), summaries(page)[1]
        check("feature: the way back to the board keeps the filters", got[0] == ["login/03"] and got[1] == "Status 1 of 3", got)

        # Tabs
        page.goto(url + "#/feature/login")
        got = tabs(page), "First notes." in page.inner_text("#feature .md")
        check("feature: with a Spec and a map there is a tab for each, the Spec first", got == ([["Spec", True], ["Map", False]], True), got)
        follow(page, page.locator("#feature .tabs a", has_text="Map"))
        page.reload()
        got = tabs(page), "See the Spec" in page.inner_text("#feature .md"), urlsplit(page.url).fragment
        check("feature: the address remembers which tab is showing", got == ([["Spec", False], ["Map", True]], True, "/feature/login/map"), got)
        follow(page, page.locator("#feature .md a", has_text="the Spec"))
        got = tabs(page), urlsplit(page.url).fragment
        check("links: a link to a Spec opens it here", got == ([["Spec", True], ["Map", False]], "/feature/login/spec"), got)

        # Outline
        got = outline(page)
        check("outline: it lists the Spec's sections, and not its title or fenced text", got == ["Problem", "Notes", "Notes"], got)
        for nth in (2, 1):
            page.locator("#feature .outline button").nth(nth).click()
            got = top_of(page, "#feature .md h2:text-is('Notes')", nth - 1)
            check(f"outline: choosing section {nth + 1} goes to it, though two share a heading", -1 <= got < 100, got)
        got = urlsplit(page.url).fragment
        check("outline: choosing a section leaves the address alone", got == "/feature/login/spec", got)
        page.evaluate("scrollTo(0, 0)")
        follow(page, page.locator("#feature .tabs a", has_text="Map"))
        got = outline(page)
        check("outline: it follows the tab", got == ["Fog"], got)

        page.goto(url + "#/feature/login/map")
        page.goto(url + "#/feature/login/spec")
        page.locator("#feature .outline button").nth(2).click()
        below = page.evaluate("scrollY")
        follow(page, page.locator("#features a", has_text="login"))
        got = below, page.evaluate("scrollY"), feature_title(page)
        check("feature: choosing the showing Feature in the sidebar goes to its top", below > 0 and got[1:] == (0, "login"), got)

        # Links
        page.goto(url + "#/feature/login/spec")
        md = page.locator("#feature .md")
        links = dict(md.locator("a").evaluate_all("as => as.map(a => [a.textContent, [a.getAttribute('href'), a.getAttribute('target')]])"))
        inside = [links.get(name, [None])[0] for name in ("the first ticket", "the map", "the other Spec")]
        check("links: links to a ticket, a map and another Spec point into the page", inside == ["#/ticket/login/01", "#/feature/login/map", "#/feature/bare-spec/spec"], inside)
        script = links.get("the script", [""])[0] or ""
        check("links: a link to another file in the repo opens in VS Code", script.startswith("vscode://file/") and script.endswith("/my%20repo/lib/a.sh"), script)
        check("links: a web link opens in a new tab", links.get("the web") == ["https://example.com/", "_blank"], links.get("the web"))
        check("links: a link that leaves the repo is shown as text", "elsewhere" not in links and "[elsewhere](../../../x.md)" in md.inner_text(), links)
        for name, want in (("the first ticket", ("First", "")), ("the map", ("", "login")), ("the other Spec", ("", "bare-spec"))):
            page.goto(url + "#/feature/login/spec")
            follow(page, page.locator("#feature .md a", has_text=name))
            got = title(page), feature_title(page)
            check(f"links: {name} opens its page", got == want, got)
        page.goto(url + "#/ticket/login/01")
        follow(page, page.locator("#ticket .md a", has_text="the Spec"))
        check("links: a ticket's link to its Spec opens it here", feature_title(page) == "login", feature_title(page))

        # The other shapes of Feature
        for name, address, want_tabs, want_outline, want_rows in (
            ("only a Spec", "bare-spec", [], ["Only part"], []),
            ("only a map", "charted", [], [], []),
            ("neither a Spec nor a map", "tickets%20only", [], [], []),
        ):
            page.goto(url + "#/feature/" + address)
            got = tabs(page), outline(page), listed(page)
            check(f"feature: with {name} the page shows what there is", got == (want_tabs, want_outline, want_rows), got)
        page.goto(url + "#/feature/bare-spec")
        said = page.inner_text("#feature")
        check("feature: with no tickets it says so", "spec, no tickets yet" in said and "Only part" in said, said)
        page.goto(url + "#/feature/charted")
        said = page.inner_text("#feature")
        check("feature: a map with no sections is shown without an outline", "No sections here." in said and not page.locator("#feature .outline").count(), said)
        page.goto(url + "#/feature/tickets%20only")
        got = feature_title(page), page.locator("#feature .md").count()
        check("feature: with no Spec or map there is no document", got == ("tickets only", 0), got)
        page.goto(url + "#/feature/charted/spec")
        check("feature: a tab the Feature no longer has shows the one it has", "No sections here." in page.inner_text("#feature"))
        for gone in ("#/feature/nope", "#/feature/%E0%A4%A"):
            page.goto("about:blank")
            page.goto(url + gone)
            got = rows(page)
            check(f"feature: the address {gone} shows the board", bool(got) and feature_title(page) == "", got)

        # Paths
        page.context.grant_permissions(["clipboard-read", "clipboard-write"])
        page.goto(url + "#/feature/login")
        repo = repo_of(url)
        lines = page.locator("#feature .path")
        shown = lines.locator("code").all_inner_texts()
        wanted = [repo / ".scratch/login", repo / ".scratch/login/spec.md", repo / ".scratch/login/map.md"]
        same = len(shown) == 3 and all(os.path.isabs(a) and os.path.samefile(a, b) for a, b in zip(shown, wanted))
        check("paths: the folder, the Spec and the map show their full paths", same and (os.sep != "\\" or "/" not in "".join(shown)), shown)
        for nth, path in enumerate(shown):
            lines.nth(nth).locator("button").click()
            page.wait_for_function("document.querySelector('#said').textContent !== ''")
            copied = page.evaluate("navigator.clipboard.readText()")
            href = lines.nth(nth).locator("a").get_attribute("href")
            want = "vscode://file/" + quote(path.replace("\\", "/").lstrip("/"), safe="/:") + ("/" if nth == 0 else "")
            check(f"paths: path {nth + 1} has both icons, for that path", (copied, href) == (path, want), (copied, href, want))
        got = lines.locator("a").evaluate_all("as => as.map(a => a.title)")
        check("paths: the folder's VS Code icon says it opens as a workspace", len(got) == 3 and "workspace" in got[0] and not any("workspace" in t for t in got[1:]), got)
        page.set_viewport_size({"width": 950, "height": 800})
        got = page.locator("#feature .row .title").first.bounding_box()["width"]
        check("feature: a ticket's title keeps its room in a narrower window", got > 150, got)
        check("feature: no script errors", not errors, errors)
        check("feature: no network requests", not requests, requests)

    with written_url(feature_repo, "bare-spec") as url, opened(browser, url) as (page, errors, _):
        got = feature_title(page), urlsplit(page.url).fragment
        check("start: a named Feature starts on its page", got == ("bare-spec", "/feature/bare-spec"), got)
        follow(page, page.locator("#feature .crumb a"))
        page.reload()
        got = feature_title(page), page.locator("#results").is_visible()
        check("start: going to the board and reloading stays on the board", got == ("", True), got)
        page.goto("about:blank")
        page.goto(url + "#/ticket/login/02")
        check("start: an address that names a page wins", title(page) == "Second", title(page))
        check("start: no script errors", not errors, errors)

    with written_url(closed_repo) as url, opened(browser, url) as (page, errors, _):
        follow(page, page.locator("#results .tile", has_text="done"))
        got = feature_title(page), "Everything is closed" in page.inner_text("#feature")
        check("feature: a finished Feature's tile opens its page", got == ("done", True), got)
        check("feature: no script errors from a tile", not errors, errors)


def narrowing_repo(repo: Path) -> None:
    ticket(repo, "login", 1, "Count", "resolved", body="About Zanzibar.\n\n")
    ticket(repo, "login", 2, "Zebra", "claimed", type_="research")
    ticket(repo, "login", 3, "Apple", "ready-for-agent", "02")
    ticket(repo, "login", 4, "Mango zanzibar", "ready-for-agent")
    write(repo / ".scratch/login/spec.md", "# Spec\n\nZanzibar stays. Unrelated words too.\n")
    write(repo / ".scratch/login/map.md", "# Map\n\nSee [done](../done/spec.md).\n")
    ticket(repo, "export", 1, "Export", "needs-info")
    ticket(repo, "done", 1, "First", "resolved")
    ticket(repo, "done", 2, "Second", "wontfix")
    write(repo / ".scratch/done/spec.md", "# Done\n")
    write(repo / ".scratch/planned/spec.md", "# Planned\n")


def controls(page) -> list:
    """Which of the filter row's controls show on the Feature's page."""
    row = [f".dd[data-k={k}]" for k in ("feature", "status", "type", "blocked")] + ["#q", "#reset", "#sort"]
    return [s for s in row if page.locator(f"#feature {s}:visible").count()]


def group_narrowing(browser) -> None:
    """The filters, search and sort on a Feature's page."""
    with written_url(narrowing_repo) as url, opened(browser, url) as (page, errors, requests):
        sidebar = lambda name: follow(page, page.locator(f'#features a[data-feature="{name}"]'))
        sidebar("login")
        got = controls(page)
        check("narrowing: a Feature's page has the filter row, without the Feature filter", got == [".dd[data-k=status]", ".dd[data-k=type]", ".dd[data-k=blocked]", "#q", "#reset", "#sort"], got)
        got = listed(page)
        check("narrowing: closed tickets are hidden by default", got == ["02", "03", "04"], got)
        open_dropdown(page, "status")
        got = [" ".join(t.split()) for t in page.locator(f"{dropdown('status')} label").all_inner_texts()]
        check("narrowing: the dropdowns count this Feature's tickets", got == ["needs-info 0", "ready-for-agent 2", "claimed 1", "resolved 1", "wontfix 0"], got)
        tick(page, "status", "resolved")
        got = listed(page)
        check("narrowing: open tickets stay first", got == ["02", "03", "04", "01"], got)
        page.keyboard.press("Escape")
        page.click("button[data-sort=title]")
        got = listed(page)
        check("narrowing: the sort applies, open tickets still first", got == ["03", "04", "02", "01"], got)
        follow(page, page.locator("#feature .crumb a"))
        got = rows(page), summaries(page)[1], page.get_attribute("button[data-sort=title]", "aria-pressed")
        check("narrowing: what is selected there applies on the board", got == (["done/01", "export/01", "login/03", "login/01", "login/04", "login/02"], "Status 4 of 5", "true"), got)

        page.click("#reset")
        only_feature(page, "export")
        tick(page, "blocked", "blocked", on=False)
        page.keyboard.press("Escape")
        sidebar("login")
        got = listed(page)
        check("narrowing: the board's filters apply on a Feature's page, its Feature filter doesn't", got == ["02", "04"], got)
        open_dropdown(page, "status")
        press_all(page, "status")
        page.keyboard.press("Escape")
        page.click("#reset")
        follow(page, page.locator("#feature .crumb a"))
        got = summaries(page), rows(page)
        check("narrowing: Reset there leaves the board's Feature selection", got == (["Feature 1 of 3", "Status 3 of 5", "Type all", "Blocked all"], ["export/01"]), got)

        page.click("#reset")
        sidebar("login")
        spec = page.inner_text("#feature .md")
        page.fill("#q", "zanzibar")
        got = listed(page), page.inner_text("#feature .md") == spec, "Unrelated words" in spec
        check("narrowing: a search narrows the ticket list only", got == (["04"], True, True), got)
        said = " ".join(page.inner_text("#feature .listing").split())
        check("narrowing: it says how many closed tickets also match", "1 more match in closed tickets. Show it" in said and "Also in" not in said, said)
        fragment = urlsplit(page.url).fragment
        check("narrowing: the Feature page's address keeps the search", fragment == "/feature/login?q=zanzibar", fragment)
        follow(page, page.locator("#feature .found a"))
        got = listed(page), urlsplit(page.url).fragment.startswith("/feature/login?status=")
        check("narrowing: its offer shows them, on the same page", got == (["04", "01"], True), got)
        page.go_back()
        page.wait_for_function("!location.hash.includes('status=')")
        got = listed(page), page.input_value("#q")
        check("narrowing: Back from there restores the filters", got == (["04"], "zanzibar"), got)

        page.click("#reset")
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        address = page.url
        page.reload()
        got = listed(page), summaries(page)[1]
        check("narrowing: a reload keeps the filters", got == (["03", "04"], "Status 2 of 5"), got)
        with opened(browser, address) as (other, _, _):
            got = listed(other), summaries(other)[1]
            check("narrowing: so does opening the address afresh", got == (["03", "04"], "Status 2 of 5"), got)
        follow(page, page.locator("#feature .tabs a", has_text="Map"))
        got = listed(page), urlsplit(page.url).fragment.startswith("/feature/login/map?status=")
        check("narrowing: and the other document's tab", got == (["03", "04"], True), got)
        sidebar("export")
        follow(page, page.locator("#ticket .crumb a, #feature .crumb a").first)
        sidebar("login")
        follow(page, page.locator("#feature .row").first)
        follow(page, page.locator("#ticket .crumb a", has_text="login"))
        got = listed(page)
        check("narrowing: and the way through a ticket's page", got == ["03", "04"], got)
        page.click("#reset")

        press(page, "/")
        got = focused(page), urlsplit(page.url).fragment.split("?")[0], page.locator("#feature #q").count()
        check("narrowing: / reaches the Feature page's search and stays there", got[0] == "INPUT#q" and got[1].startswith("/feature/login") and got[2] == 1, got)
        page.evaluate("document.activeElement.blur()")
        tick(page, "status", "claimed", on=False)
        page.keyboard.press("Escape")
        page.evaluate("document.activeElement.blur()")
        got = press(page, "j"), press(page, "j"), press(page, "j"), press(page, "k")
        check("narrowing: j and k move between the tickets showing", got == ("03", "04", "04", "03"), got)
        page.click("#reset")

        page.uncheck("#hide-done")
        sidebar("done")
        said = " ".join(page.inner_text("#feature .listing").split())
        check("narrowing: a completed Feature says everything is closed", "Everything here is closed" in said and "2 tickets are resolved or wontfix" in said and listed(page) == [], said)
        page.get_by_role("button", name="Show closed tickets").click()
        got = listed(page)
        check("narrowing: and its button shows the closed tickets", got == ["01", "02"], got)
        page.click("#reset")
        page.fill("#q", "no such words")
        said = page.inner_text("#feature .listing")
        check("narrowing: filters that match nothing say so", "No tickets match these filters." in said, said)
        page.click("#reset")

        page.goto(url + "#/feature/planned")  # without tickets, so not in the sidebar
        said = page.inner_text("#feature")
        check("narrowing: a Feature with no tickets shows its note and no filter row", "no tickets yet" in said and controls(page) == [], (said, controls(page)))
        got = unreached(page)
        check("narrowing: no script errors, and nothing out of reach", not errors and not got, (errors, got))
        check("narrowing: no network requests", not requests, requests)

    with written_url(narrowing_repo) as url, opened(browser, url + "#/feature/login") as (page, errors, _):
        repo = repo_of(url)
        open_dropdown(page, "status")
        got = [reloads(page, lambda: announce(repo, "dropdown"), 3500), is_open(page, "status")]
        got.append(reloads(page, lambda: page.keyboard.press("Escape")))
        check("narrowing: no reload while a dropdown is open on a Feature's page", got == [False, True, True], got)

        def type_on() -> None:
            announce(repo, "typing")
            for _step in range(10):
                page.keyboard.type("e")
                page.wait_for_timeout(500)
            page.evaluate("sessionStorage.setItem('last-key', Date.now())")
            page.keyboard.type("x")

        page.focus("#q")
        got = reloads(page, type_on), page.evaluate("performance.timeOrigin - sessionStorage.getItem('last-key')"), cursor(page), focused(page)
        check("narrowing: nor while search is typed in there, and the reload keeps the box", got[0] and got[1] >= 2000 and got[2] == ["e" * 10 + "x", 11, 11] and got[3] == "INPUT#q", got)
        check("narrowing: no script errors around a reload", not errors, errors)


def this_repo(repo: Path) -> None:
    shutil.copytree(ROOT / ".scratch", repo / ".scratch", ignore=shutil.ignore_patterns(".status"))


def group_repo(browser) -> None:
    with written_url(this_repo) as url, opened(browser, url) as (page, errors, requests):
        press_all(page, "status")
        press_all(page, "status")  # everything ticked, whatever statuses this repo has
        addresses = page.locator("#results .row").evaluate_all("rs => rs.map(r => r.getAttribute('href'))")
        untitled = []
        for address in addresses:
            page.evaluate("a => { location.hash = a }", address)
            page.wait_for_function("a => document.querySelector('#ticket h1') && location.hash === a", arg=address)
            page.evaluate("new Promise(done => setTimeout(done))")
            if not title(page):
                untitled.append(address)
        files = len(list((ROOT / ".scratch").glob("*/issues/[0-9]*.md")))
        check("repo: every ticket in this repo has a page", len(addresses) == files > 0 and not untitled, (len(addresses), files, untitled))
        page.evaluate("location.hash = '#/'")
        folders = [d for d in (ROOT / ".scratch").iterdir() if (d / "spec.md").is_file() or (d / "map.md").is_file() or any(d.glob("issues/[0-9]*.md"))]
        features = ["#/feature/" + quote(d.name, safe="") for d in folders]
        unopened, documents = [], 0
        for address in features:
            for tab in ("", "/map"):
                page.evaluate("a => { location.hash = a }", address + tab)
                page.evaluate("new Promise(done => setTimeout(done))")
                if not feature_title(page):
                    unopened.append(address + tab)
            documents += page.locator("#feature .md").count() > 0
        check("repo: every Feature in this repo has a page", len(features) > 0 and documents > 0 and not unopened, (len(features), documents, unopened))
        check("repo: they open without a script error", not errors, errors)
        check("repo: and without a network request", not requests, requests)


# Up next, criteria progress, problem flags and the page's age


def next_repo(repo: Path) -> None:
    ticket(repo, "charted", 1, "Chart it", "ready-for-agent")
    write(repo / ".scratch/charted/map.md", "# Charted\n")
    ticket(repo, "login", 1, "First", "resolved")
    ticket(repo, "login", 2, "Second", "ready-for-agent", "01")
    ticket(repo, "login", 3, "Third", "ready-for-agent", "02")
    write(repo / ".scratch/login/spec.md", "# Spec\n")
    ticket(repo, "stuck", 1, "Waiting", "needs-info")


def strip(page) -> list:
    """Each entry of the Up next strip that is showing: its Feature, ticket and command."""
    return page.locator("#next li:visible").evaluate_all(
        "ls => ls.map(l => [l.querySelector('.name').textContent, l.querySelector('a').textContent, l.querySelector('code').textContent])"
    )


def copied(page, button) -> tuple:
    """What a copy button leaves in the clipboard, and what the page says."""
    page.evaluate("document.querySelector('#said').textContent = ''")
    button.click()
    page.wait_for_function("document.querySelector('#said').textContent !== ''")
    return page.evaluate("navigator.clipboard.readText()"), page.inner_text("#said")


CHART = "/wayfinder .scratch/charted/map.md"
BUILD = "/implement .scratch/login/issues/02-t.md"
STRIP = [["charted", "01 Chart it", CHART], ["login", "02 Second", BUILD]]


def group_upnext(browser) -> None:
    with written_url(next_repo) as url, opened(browser, url) as (page, errors, _):
        page.context.grant_permissions(["clipboard-read", "clipboard-write"])
        got = strip(page)
        check("upnext: the strip shows every Feature's frontier ticket and its command", got == STRIP, got)
        for key in ("feature", "status"):
            press_all(page, key)
        page.keyboard.press("Escape")
        page.fill("#q", "no such words")
        got = rows(page), strip(page)
        check("upnext: whatever the filters and the search say", got == ([], STRIP), got)
        page.click("#reset")
        got = copied(page, page.locator("#next li", has_text="login").locator("button"))
        check("upnext: its button copies exactly the command shown, and says so", got == (BUILD, "Copied"), got)
        follow(page, page.locator("#next a", has_text="Second"))
        got = title(page), page.locator("#ticket .cmd code").all_inner_texts()
        check("upnext: the frontier ticket's own page has the same command", got == ("Second", [BUILD]), got)
        got = copied(page, page.locator("#ticket .cmd button"))
        check("upnext: and copies it", got == (BUILD, "Copied"), got)
        page.goto(url + "#/ticket/charted/01")
        got = page.locator("#ticket .cmd code").all_inner_texts()
        check("upnext: a map's frontier ticket has the /wayfinder command", got == [CHART], got)
        page.goto(url + "#/ticket/login/03")
        got = title(page), page.locator("#ticket .cmd").count()
        check("upnext: another ticket's page has no command", got == ("Third", 0), got)
        check("upnext: no script errors", not errors, errors)
    with written_url(closed_repo) as url, opened(browser, url) as (page, errors, _):
        got = page.locator("#next").is_visible(), "Up next" in page.inner_text("body")
        check("upnext: with no frontier ticket there is no strip", got == (False, False), got)
        check("upnext: no script errors with no frontier", not errors, errors)


def progress_repo(repo: Path) -> None:
    for number, name, boxes in (
        (1, "Half", "- [x] a\n- [ ] b\n"),
        (2, "Bare", ""),
        (3, "Full", "- [x] a\n- [X] b\n"),
        (4, "Odd", "- [x] a\r\n  - [ ] indented\r\n  - [X] indented\r\n- [ ] b\r\n- [ ] c\r\n\r\n```\r\n- [x] fenced\r\n```\r\n"),
        (5, "Fresh", "- [ ] a\n"),
    ):
        write(repo / f".scratch/a/issues/0{number}-t.md", f"# 0{number}: {name}\n\n**Status:** claimed\n\n{boxes}")


def progress(page) -> dict:
    """What each row says of its criteria, by number."""
    return dict(page.locator("#results .row").evaluate_all("rs => rs.map(r => [r.querySelector('.num').textContent, r.querySelector('.done').textContent])"))


def group_progress(browser) -> None:
    with written_url(progress_repo) as url, opened(browser, url) as (page, errors, _):
        got = progress(page)
        check("progress: each row counts ticked and all checkbox lines, outside fenced code", got == {"01": "1/2", "02": "", "03": "2/2", "04": "2/5", "05": "0/1"}, got)
        got = page.locator("#results .row .done").first.get_attribute("title")
        check("progress: it says in words what the numbers are", got == "1 of 2 criteria ticked", got)
        page.click("button[data-sort=progress]")
        got = rows(page)
        check("progress: sorting by it puts the least done first and tickets with none last", got == ["a/05", "a/04", "a/01", "a/03", "a/02"], got)
        page.reload()
        got = rows(page), page.get_attribute("button[data-sort=progress]", "aria-pressed")
        check("progress: that sort survives a reload", got == (["a/05", "a/04", "a/01", "a/03", "a/02"], "true"), got)
        page.goto(url + "#/ticket/a/04")
        got = detail(page, "Criteria")
        check("progress: a ticket's page shows it", [g.split(" (")[0] for g in got] == ["2 of 5 ticked"], got)
        page.goto(url + "#/ticket/a/02")
        got = title(page), detail(page, "Criteria")
        check("progress: a ticket with no criteria shows none", got == ("Bare", []), got)
        check("progress: no script errors", not errors, errors)


def flags_repo(repo: Path) -> None:
    def file(feature, number, head, body=""):
        write(repo / f".scratch/{feature}/issues/{number:02}-t.md", f"# {number:02}: T{number}\n\n{head}\n\n{body}")

    file("a", 1, "**Status:** waiting-on-somebody-else-entirely")
    file("a", 2, "No header here.")
    file("a", 3, "**Blocked by:** 01, 09\n\n**Status:** claimed")
    file("a", 4, "**Status:** resolved", "- [x] a\n- [ ] b\n- [ ] c\n")
    file("a", 5, "**Status:** wontfix", "- [ ] a\n")
    file("a", 6, "**Blocked by:** 1, 02\n\n**Status:** claimed", "- [ ] a\n")
    file("a", 7, "**Status:** resolved", "- [x] a\n")
    file("a", 8, "**Status:** resolved", "- [ ] a\n")
    file("m", 1, "No header here.")
    write(repo / ".scratch/m/map.md", "# Map\n")


FLAGS = {
    "a/01": ["unrecognised status \u201cwaiting-on-somebody-else-entirely\u201d"],
    "a/02": ["no status"],
    "a/03": ["waits on ticket 09, which doesn\u2019t exist"],
    "a/04": ["resolved with 2 criteria unticked"],
    "a/08": ["resolved with 1 criterion unticked"],
}


def flagged(page) -> dict:
    """The reasons on each flagged row, by `<feature>/<number>`."""
    return page.evaluate(
        """Object.fromEntries([...document.querySelectorAll('#results .grp')].flatMap(g =>
             [...g.querySelectorAll('.row')].filter(r => r.querySelector('.flag'))
               .map(r => [g.querySelector('.name').textContent + '/' + r.querySelector('.num').textContent,
                          [...r.querySelectorAll('.flag')].map(f => f.textContent)])))"""
    )


def group_flags(browser) -> None:
    with written_url(flags_repo) as url, opened(browser, url) as (page, errors, _):
        tick(page, "status", "resolved", "wontfix")
        page.keyboard.press("Escape")
        listed, got = len(rows(page)), flagged(page)
        check("flags: each wrong ticket's row says why, and no other row is flagged", listed == 9 and got == FLAGS, (listed, got))
        seen = {}
        for address in [f"a/0{n}" for n in range(1, 9)] + ["m/01"]:
            page.goto(url + "#/ticket/" + address)
            said = page.locator("#ticket .flag").all_inner_texts()
            if said or not title(page):
                seen[address] = said
        check("flags: a ticket's page says the same", seen == FLAGS, seen)
        follow(page, page.locator('#features a[data-feature="a"]'))  # with the closed statuses still ticked
        got = page.locator("#feature .flag").count()
        check("flags: the rows of a Feature's page have them too", got == len(FLAGS), got)
        check("flags: no script errors", not errors, errors)


FAR = "app/.scratch/login/issues/07-t.md"
GONE = "app/.scratch/a-feature-with-a-rather-long-folder-name/issues/01-gone.md"


def blockers_repo(repo: Path) -> None:
    write(repo / FAR, "# 07: Far\n\n**Status:** claimed\n")
    ticket(repo, "login", 1, "Waits far away", "ready-for-agent", f"`{FAR}`")
    ticket(repo, "login", 2, "Waits on nothing there", "ready-for-agent", GONE)


def group_blockers(browser) -> None:
    with written_url(blockers_repo) as url, opened(browser, url) as (page, errors, _):
        got = page.locator("#results .row .blocked").all_inner_texts()
        want = [f"blocked by {GONE} (broken)", "blocked by app/login 07"]
        check("blockers: a row names another Feature's blocker, and marks a broken one", all(w in got for w in want), got)
        # The list shows every blocker whole: nothing is cut off, so no hover is needed.
        cut = "() => [...document.querySelectorAll('#results .row .blocked')].filter(e => e.scrollWidth > e.clientWidth || e.scrollHeight > e.clientHeight).map(e => e.innerText)"
        got = page.evaluate(cut)
        check("blockers: a row shows its blocker whole", not got, got)
        wide = page.viewport_size
        page.set_viewport_size({"width": 400, "height": 800})
        got = page.evaluate(cut)
        check("blockers: also in a narrow window", not got, got)
        page.set_viewport_size(wide)
        page.goto(url + "#/ticket/login/01")
        got = detail(page, "Blocked by")
        check("blockers: a ticket's page names it by Component, Feature and number", got == ["app/login 07 Far"], got)
        follow(page, page.locator("#ticket dd a", has_text="app/login 07"))
        got = title(page), detail(page, "Blocks")
        check("blockers: and links to it, which links back", got == ("Far", ["login 01 Waits far away"]), got)
        page.goto(url + "#/ticket/login/02")
        got = detail(page, "Blocked by"), page.locator("#ticket .flag").all_inner_texts()
        check("blockers: a broken one is named and flagged",
              got == ([f"{GONE} is not a ticket (no link)"], [f"waits on \u201c{GONE}\u201d, which is not a ticket"]), got)
        page.set_viewport_size({"width": 400, "height": 800})
        wide = page.evaluate("document.documentElement.scrollWidth")
        check("blockers: its path doesn't make the page scroll sideways at 400 px", wide <= 400, wide)
        check("blockers: no script errors", not errors, errors)


def group_age(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, errors, _):
        page.context.grant_permissions(["clipboard-read", "clipboard-write"])
        made = page.evaluate("JSON.parse(document.getElementById('board-data').textContent).generated")
        for after, want in ((5, "less than a minute old"), (60, "1 minute old"), (59 * 60, "59 minutes old"), (3 * 3600 + 60, "3 hours old"), (2 * 86400, "2 days old")):
            page.clock.set_fixed_time(datetime.fromtimestamp(made + after, timezone.utc))
            page.reload()
            got = page.inner_text("#age")
            check(f"age: {after} seconds after it was written the page is {want}", got.lower() == want, got)
        got = page.get_by_role("button", name="Copy /ticket-board").count()
        check("age: there is no button that copies the refresh command", got == 0, got)
        check("age: no script errors", not errors, errors)


# An open tab that follows the page as it is rewritten

NOTICE_TIMEOUT = 5000  # ms: the page looks every 2 seconds, with room for a slow machine


def live_repo(repo: Path) -> None:
    small_repo(repo)
    write(repo / ".scratch/login/spec.md", "# Login\n\nThe Spec as it was.\n")


def shows(page, text: str) -> bool:
    """Whether `text` comes up in the part of the page showing, with nobody touching the tab."""
    try:
        page.wait_for_function("t => document.querySelector('main').innerText.includes(t)", arg=text, timeout=NOTICE_TIMEOUT)
        return True
    except PlaywrightError:
        return False


def group_live(browser) -> None:
    with written_url(live_repo, name="my repo") as url, opened(browser, url) as (page, errors, requests):
        repo = repo_of(url)
        ticket_tab, feature_tab = page.context.new_page(), page.context.new_page()
        board, one, feature = url + "#/?status=ready-for-agent&sort=title", url + "#/ticket/login/02", url + "#/feature/login"
        page.goto(board)
        ticket_tab.goto(one)
        feature_tab.goto(feature)
        ticket(repo, "login", 2, "Lock after five failures", "ready-for-agent", "01")
        write(repo / ".scratch/login/spec.md", "# Login\n\nThe Spec as it is now.\n")
        write_page(repo)
        for name, tab, address, text in (
            ("the board", page, board, "Lock after five failures"),
            ("a ticket page", ticket_tab, one, "Lock after five failures"),
            ("a Feature page", feature_tab, feature, "The Spec as it is now."),
        ):
            got = shows(tab, text), tab.url
            check(f"live: {name} open in its own tab shows a rewrite, at the same address", got == (True, address), got)
        got = rows(page), title(ticket_tab), feature_title(feature_tab)
        check("live: and each tab is where it was", got == (["login/02", "login/03"], "Lock after five failures", "login"), got)

        (repo / ".scratch/login/issues/02-t.md").unlink()
        write_page(repo)
        ticket_tab.wait_for_function("!document.querySelector('#board').hidden", timeout=NOTICE_TIMEOUT)
        got = title(ticket_tab), rows(ticket_tab)
        check("live: a tab whose ticket has gone shows the board", got[0] == "" and "login/03" in got[1] and "login/02" not in got[1], got)
        check("live: no script errors", not errors, errors)
        check("live: no network requests", not requests, requests)

    with written_url(live_repo) as url, opened(browser, url) as (page, errors, _):
        repo = repo_of(url)
        ticket(repo, "login", 2, "Lock after five failures", "ready-for-agent", "01")
        write_page(repo, "login")
        got = shows(page, "Lock after five failures"), feature_title(page), page.url
        check("live: a rewrite that names a start Feature leaves a tab on the board there", got == (True, "", url), got)

        # A page and a version file that disagree, as when a write stopped between the two.
        loads: list[str] = []
        page.on("load", lambda p: loads.append(p.url))
        version_file = repo / ".scratch/.status/version.js"
        counts = []
        for version in ("one", "two", "one"):
            announce(repo, version)
            page.wait_for_timeout(NOTICE_TIMEOUT)
            counts.append(len(loads))
        check("live: a version the page doesn't have reloads it once, and never again", counts == [1, 2, 2], counts)
        check("live: no script errors when they disagree", not errors, errors)

        for name, content in (("missing", None), ("empty", ""), ("cut short", 'window.boardLatest = {"vers')):
            loads.clear()
            errors.clear()
            version_file.unlink(missing_ok=True)
            if content is not None:
                write(version_file, content)
            page.wait_for_timeout(2500)
            tick(page, "status", "claimed", on=False)
            got = rows(page), len(loads)
            # Chrome itself logs a file it can't find; the page can't stop that.
            thrown = [e for e in errors if "ERR_FILE_NOT_FOUND" not in e]
            check(f"live: with the version file {name} the page works and stays", got == ([r for r in OPEN if r != "export/01"], 0) and not thrown, (got, thrown))
            page.click("#reset")
        ticket(repo, "login", 2, "Lock after six failures", "ready-for-agent", "01")
        write_page(repo)
        check("live: once the version file is back, so are the updates", shows(page, "Lock after six failures"))

    with written_url(live_repo) as url, opened(browser, "about:blank") as (page, errors, _):
        repo = repo_of(url)
        # With the page's clock stopped the 2-second look never comes, as in a tab in the background.
        page.clock.install()
        page.goto(url)
        page.clock.pause_at(datetime.now(timezone.utc) + timedelta(hours=1))
        page.wait_for_timeout(500)
        ticket(repo, "login", 2, "Lock after five failures", "ready-for-agent", "01")
        write_page(repo)
        page.wait_for_timeout(2500)
        before = "Lock after five failures" in page.inner_text("main")
        page.evaluate("document.dispatchEvent(new Event('visibilitychange'))")
        got = before, shows(page, "Lock after five failures")
        check("live: a tab that becomes visible looks at once", got == (False, True), got)

    live_place(browser)
    live_gone(browser)
    live_narrow(browser)
    live_waiting(browser)
    live_failed(browser)


def place_repo(repo: Path) -> None:
    long_repo(repo)
    write(repo / ".scratch/long/spec.md", SPEC)
    ticket(repo, "early", 1, "In a Feature before the long one", "claimed")
    ticket(repo, "late", 1, "In a Feature after it", "claimed")


def settled(page) -> None:
    page.wait_for_timeout(200)


def mark(page) -> None:
    """Mark the page as loaded now, for `reloaded` to miss the mark after a reload."""
    page.evaluate("window.before = true")


def reloaded(page, timeout: int = NOTICE_TIMEOUT) -> None:
    page.wait_for_function("!window.before && document.readyState === 'complete'", timeout=timeout)
    settled(page)


def reloads(page, act, timeout: int = NOTICE_TIMEOUT) -> bool:
    """Whether the tab reloads itself after `act`, with nobody touching it."""
    mark(page)
    act()
    try:
        reloaded(page, timeout)
        return True
    except PlaywrightError:
        return False


def announce(repo: Path, version: str) -> None:
    """Name a version the page doesn't have, which reloads it once, without the time a rewrite takes."""
    write(repo / ".scratch/.status/version.js", 'window.boardLatest = {"version":"%s"};\n' % version)


def scrolled(page) -> float:
    return page.evaluate("scrollY")


def cursor(page) -> list:
    return page.evaluate("(q => [q.value, q.selectionStart, q.selectionEnd])(document.getElementById('q'))")


def collapsed(page) -> list[str]:
    return page.locator("#results .grp:not([open]) .name").all_inner_texts()


def live_place(browser) -> None:
    """What a reload keeps, in tabs open on different addresses."""
    with written_url(place_repo) as url, opened(browser, url + "#/?status=claimed&sort=title&q=t") as (page, errors, _):
        repo = repo_of(url)
        one, feature = page.context.new_page(), page.context.new_page()
        one.goto(url + "#/?status=claimed&sort=title")
        follow(one, one.locator("#results .row").nth(5))
        one_url = one.url
        feature.goto(url + "#/feature/long")
        page.locator("#results .grp summary", has_text="early").click()
        page.locator("#results .grp", has_text="long").locator(".row").nth(12).focus()
        press(feature, "j", 3)
        for tab, y in ((page, 300), (one, 900), (feature, 2500)):
            tab.evaluate("y => scrollTo(0, y)", y)
            settled(tab)
        state = lambda: (page.url, summaries(page), page.input_value("#q"), page.get_attribute("button[data-sort=title]", "aria-pressed"))
        want, row, feature_row = state(), focused(page), focused(feature)
        for tab in (page, one, feature):
            mark(tab)
        ticket(repo, "new", 1, "In a Feature that wasn't there", "claimed")
        write_page(repo)
        for tab in (page, one, feature):
            reloaded(tab)
        got = [scrolled(tab) for tab in (page, one, feature)]
        check("live: a reload keeps the scroll position on the board, a ticket page and a Feature page", got == [300, 900, 2500], got)
        got = one.url, title(one) != "", feature.url, feature_title(feature)
        check("live: and each tab its own address", got == (one_url, True, url + "#/feature/long", "long"), got)
        check("live: it keeps the filters, search text and sort", state() == want, (state(), want))
        got = collapsed(page), rows(page)
        check("live: a collapsed Feature stays so, and a new one shows expanded", got[0] == ["early"] and "new/01" in got[1], got)
        got = focused(page), focused(feature)
        check("live: the focused ticket is still focused", got == (row, feature_row) and row.startswith("long/"), (got, row, feature_row))
        at = rows(page).index(row)
        got = press(page, "j")
        check("live: and j moves on from it", got == rows(page)[at + 1], got)

        follow(one, one.locator("#ticket .crumb a").first)
        got = one.url
        check("live: a ticket page's link to the board still has the filters and sort", got == url + "#/?status=claimed&sort=title", got)
        one.evaluate("scrollTo(0, 500)")
        settled(one)
        got = scrolled(one)
        follow(one, one.locator("#results .row").nth(25))
        got = got, scrolled(one)
        check("live: after a reload a link to a ticket starts at the top", got == (500, 0), got)
        one.evaluate("scrollTo(0, 700)")
        settled(one)
        got = scrolled(one)
        follow(one, one.locator("#features a", has_text="long"))
        got = got, scrolled(one)
        check("live: and so does a link to a Feature", got == (700, 0), got)

        page.evaluate("scrollTo(0, 350)")
        settled(page)
        follow(page, page.locator("#results .row:visible").nth(20))
        got = [reloads(page, lambda: announce(repo, "while on a ticket"))]
        page.go_back()
        page.wait_for_function("!location.hash.startsWith('#/ticket/')")
        settled(page)
        got += [scrolled(page), collapsed(page)]
        check("live: Back to the board after a reload returns to where it was left", got == [True, 350, ["early"]], got)

        page.fill("#q", "ticket")
        page.evaluate("document.getElementById('q').setSelectionRange(2, 4)")
        got = reloads(page, lambda: announce(repo, "in the search box")), focused(page), cursor(page)
        check("live: a focused search box keeps the focus and its cursor", got == (True, "INPUT#q", ["ticket", 2, 4]), got)
        check("live: no script errors when keeping the place", not errors, errors)


def live_gone(browser) -> None:
    """What was focused or collapsed isn't there after the rewrite."""
    with written_url(small_repo) as url, opened(browser, url) as (page, errors, _):
        repo = repo_of(url)
        page.locator("#results .grp summary", has_text="export").click()
        press(page, "j", 3)
        want = focused(page), collapsed(page)

        def remove() -> None:
            (repo / ".scratch/login/issues/02-t.md").unlink()
            shutil.rmtree(repo / ".scratch/export")
            write_page(repo)

        got = reloads(page, remove, 15000), rows(page), collapsed(page), focused(page)
        check("live: the focused ticket and the collapsed Feature are there to lose", want == ("login/02", ["export"]), want)
        check("live: with both gone the page still loads", got == (True, [f"{LONG}/01", f"{LONG}/02", "login/03"], [], "BODY#"), got)

        def bring_back() -> None:
            ticket(repo, "export", 1, "Export the audit log as CSV", "claimed")
            write_page(repo)

        got = reloads(page, bring_back, 15000), collapsed(page)
        check("live: a Feature that comes back shows expanded", got == (True, []), got)

        # The only claimed ticket, open from a board that shows nothing else.
        filtered = url + "#/?status=claimed&sort=title"
        page.goto(filtered)
        follow(page, page.locator("#results .row").first)
        ticket(repo, "export", 1, "Export the audit log as CSV", "resolved")
        got = [reloads(page, lambda: write_page(repo), 15000)]
        ticket(repo, "export", 1, "Export the audit log as CSV", "claimed")
        got += [reloads(page, lambda: write_page(repo), 15000), page.evaluate("document.querySelector('#ticket .crumb a').href")]
        check("live: a filter whose status no ticket had for a while is still there on a ticket page", got == [True, True, filtered], got)
        ticket(repo, "login", 3, "Unlock by email", "claimed")
        (repo / ".scratch/export/issues/01-t.md").unlink()
        got = reloads(page, lambda: write_page(repo), 15000), page.url, rows(page)
        check("live: a tab whose ticket has gone shows the board with its filters and sort", got == (True, filtered, ["login/03"]), got)
        check("live: no script errors when they have gone", not errors, errors)


def wrapping_repo(repo: Path) -> None:
    for n in range(1, 81):
        ticket(repo, "long", n, f"Ticket {n} " + "with a title that takes several lines " * (n % 4), "claimed")


def live_narrow(browser) -> None:
    """Rows of different heights, which the browser only measures once they have been in view."""
    first = """() => { const top = document.elementsFromPoint(200, 300).map(e => e.closest('.row')).find(Boolean);
                       return top && [top.querySelector('.num').textContent, Math.round(top.getBoundingClientRect().top)] }"""
    with written_url(wrapping_repo) as url, opened(browser, url, NARROW) as (page, errors, _):
        for _step in range(12):
            page.mouse.wheel(0, 300)
            page.wait_for_timeout(50)
        settled(page)
        want = page.evaluate(first), scrolled(page)
        got = reloads(page, lambda: announce(repo_of(url), "narrow")), (page.evaluate(first), scrolled(page))
        check("live: a narrow board shows the same tickets at the same place after a reload", want[1] > 1000 and got == (True, want), (got, want))
        check("live: no script errors on a narrow board", not errors, errors)


def live_waiting(browser) -> None:
    with written_url(small_repo) as url, opened(browser, url) as (page, errors, _):
        repo = repo_of(url)
        page.focus("#q")
        got = reloads(page, lambda: announce(repo, "focused"), 3500)
        check("live: a focused search box with no typing doesn't hold a reload back", got, got)

        def type_on() -> None:
            announce(repo, "typing")
            for _step in range(10):  # 5 seconds, so that the page has looked at least twice
                page.keyboard.type("e")
                page.wait_for_timeout(500)
            page.evaluate("sessionStorage.setItem('last-key', Date.now())")
            page.keyboard.type("x")

        got = reloads(page, type_on), page.evaluate("performance.timeOrigin - sessionStorage.getItem('last-key')"), cursor(page)
        check("live: none within 2 seconds of the last key typed in search, and one after that", got[0] and 2000 <= got[1] < 4000, got)
        check("live: no letter typed is lost", got[2] == ["e" * 10 + "x", 11, 11], got[2])
        page.click("#reset")

        open_dropdown(page, "status")
        held = [reloads(page, lambda: announce(repo, version)) for version in ("dropdown", "a newer one meanwhile")]
        # With the file gone the 2-second look finds nothing, so only the closing can bring the reload.
        (repo / ".scratch/.status/version.js").unlink()
        got = held, is_open(page, "status"), reloads(page, lambda: page.keyboard.press("Escape"))
        check("live: none while a dropdown is open, and one as soon as it is closed", got == ([False, False], True, True), got)
        got = reloads(page, lambda: announce(repo, "a newer one meanwhile"))
        check("live: and only one, for the newest version", not got, got)
        errors[:] = [e for e in errors if "ERR_FILE_NOT_FOUND" not in e]  # Chrome's own, as above

        page.click("#results .row")
        page.go_back()
        open_dropdown(page, "status")
        page.go_forward()
        page.wait_for_function("location.hash.startsWith('#/ticket/')")
        got = is_open(page, "status"), reloads(page, lambda: announce(repo, "left open"))
        check("live: a dropdown left open on the board doesn't hold back a ticket page", got == (True, True), got)
        check("live: no script errors when waiting", not errors, errors)


def fail_update(repo: Path) -> None:
    """Have the plugin's hook try to rewrite the page after a change, with a board script that fails."""
    plugin = repo.parent / "plugin"
    write(plugin / "hooks/board-refresh.sh", (ROOT / "hooks/board-refresh.sh").read_text(encoding="utf-8"))
    write(plugin / "lib/board-rewrite.sh", (ROOT / "lib/board-rewrite.sh").read_text(encoding="utf-8"))
    write(plugin / "lib/board-changes.pl", (ROOT / "lib/board-changes.pl").read_text(encoding="utf-8"))
    write(plugin / "skills/ticket-board/board.sh", "exit 1\n")
    ticket(repo, "login", 2, "Lock after five failures", "ready-for-agent", "01")
    event = json.dumps({"hook_event_name": "Stop", "cwd": str(repo)})
    subprocess.run([BASH, (plugin / "hooks/board-refresh.sh").as_posix()], input=event.encode(), check=True)


FAILED = "Last update failed"


def notice(page) -> str:
    """The failure notice, where a reader sees it: beside the page's age."""
    return page.locator("aside footer #failed").inner_text().strip() if page.locator("#failed:visible").count() else ""


def notice_comes_up(page) -> bool:
    """Whether the notice comes up by itself, about as soon as the page looks."""
    try:
        page.wait_for_function("t => document.querySelector('aside footer').innerText.includes(t)", arg=FAILED, timeout=3000)
        return True
    except PlaywrightError:
        return False


def live_failed(browser) -> None:
    with written_url(live_repo) as url, opened(browser, url) as (page, errors, requests):
        repo = repo_of(url)
        page.context.grant_permissions(["clipboard-read", "clipboard-write"])
        ticket_tab, feature_tab = page.context.new_page(), page.context.new_page()
        ticket_tab.goto(url + "#/ticket/login/02")
        feature_tab.goto(url + "#/feature/login")
        tabs_open = {"the board": page, "a ticket page": ticket_tab, "a Feature page": feature_tab}
        page.wait_for_timeout(2500)
        got = [notice(tab) for tab in tabs_open.values()]
        check("live: no failure notice while updates succeed", got == ["", "", ""], got)
        # What a screen reader announces is a change inside a live region that was already there.
        spoken = page.locator("footer").get_by_role("status")
        got = spoken.count(), spoken.all_inner_texts()
        check("live: the notice's live region is there before it is needed", got == (1, [""]), got)

        for tab in tabs_open.values():
            mark(tab)
        page.evaluate("""() => { window.spoken = 0;
            new MutationObserver(() => window.spoken++).observe(document.querySelector('footer [role=status]'), { childList: true, characterData: true, subtree: true }) }""")
        fail_update(repo)
        for name, tab in tabs_open.items():
            got = notice_comes_up(tab), notice(tab), tab.evaluate("window.before === true")
            check(f"live: {name} says in words that an update failed, without reloading", got == (True, FAILED, True), got)
        got = spoken.all_inner_texts()
        check("live: a screen reader is told", got == [FAILED], got)
        page.wait_for_timeout(4500)
        got = page.evaluate("window.spoken")
        check("live: once, not each time the page looks", got == 1, got)
        got = page.inner_text("#age")
        check("live: the age is still there", got == "Less than a minute old", got)
        check("live: the last good page is still there", "Lock after five failures" not in ticket_tab.inner_text("main") and title(ticket_tab) != "", title(ticket_tab))

        late = page.context.new_page()
        late.goto(url)
        got = notice_comes_up(late), notice(late)
        check("live: a tab opened after the failure says so too", got == (True, FAILED), got)

        for name, address in (("the board", "#/"), ("a ticket page", "#/ticket/login/02"), ("a Feature page", "#/feature/login")):
            late.set_viewport_size({"width": NARROW, "height": 800})
            late.goto(url + address)
            got = notice_comes_up(late), late.evaluate(SIDEWAYS)
            check(f"live: with the notice {name} doesn't scroll sideways at {NARROW} px", got == (True, []), got)

        write_page(repo)
        for name, tab in tabs_open.items():
            reloaded(tab)
            tab.wait_for_timeout(2500)  # it has looked at the version file again
            got = notice(tab), "Lock after five failures" in tab.inner_text("main")
            check(f"live: after the next good write {name} reloads and the notice is gone", got == ("", True), got)
        check("live: no script errors around a failure", not errors, errors)
        check("live: no network requests around a failure", not requests, requests)


# The "Specs and maps" page


def docs_repo(repo: Path) -> None:
    """Features with a Spec, a map or both: one with work left, one completed, two without tickets.
    One more has tickets and neither."""
    write(repo / ".scratch/login/spec.md", "# Sign-in spec\n")
    write(repo / ".scratch/login/map.md", "# Sign-in map\n")
    ticket(repo, "login", 1, "First", "resolved")
    ticket(repo, "login", 2, "Second", "claimed")
    ticket(repo, "login", 3, "Third", "ready-for-agent")
    write(repo / ".scratch/done/spec.md", "# Done spec\n")
    ticket(repo, "done", 1, "Finished", "resolved")
    write(repo / ".scratch/bare-spec/spec.md", "# Bare spec\n\n**Status:** ready-for-agent\n")
    write(repo / ".scratch/charted/map.md", "# Charted map\n")
    ticket(repo, "no-documents", 1, "Alone", "claimed")


def docs_entries(page) -> list:
    """What the page lists: each Feature's name, its counts or note, and its links."""
    return page.locator("#docs li:visible").evaluate_all(
        """items => items.map(li => [li.querySelector('.name').textContent, li.querySelector('.dim').textContent,
             [...li.querySelectorAll('a')].map(a => a.textContent)])"""
    )


def group_docs(browser) -> None:
    with written_url(docs_repo) as url, opened(browser, url) as (page, errors, requests):
        link = page.get_by_role("link", name="Specs and maps")
        under = page.evaluate("document.getElementById('all').nextElementSibling?.textContent")
        check("docs: the link is under All tickets", under == "Specs and maps", under)
        follow(page, link)
        got = urlsplit(page.url).fragment, page.locator("#results").is_visible(), page.locator("#docs h1").inner_text()
        check("docs: it opens a page with its own address", got == ("/docs", False, "Specs and maps"), got)
        got = page.locator("aside a[aria-current]").all_inner_texts()
        check("docs: the link alone is marked as current", got == ["Specs and maps"], got)
        got = docs_entries(page)
        want = [
            ["bare-spec", "spec, no tickets yet", ["Spec"]],
            ["charted", "map, no tickets yet", ["Map"]],
            ["done", "0 open, 1 closed", ["Spec"]],
            ["login", "2 open, 1 closed", ["Spec", "Map"]],
        ]
        check("docs: it lists every Feature with a Spec or map, by name, with its counts or note and documents", got == want, got)
        for feature, doc, heading in (("login", "Spec", "Sign-in spec"), ("login", "Map", "Sign-in map"), ("done", "Spec", "Done spec"), ("bare-spec", "Spec", "Bare spec"), ("charted", "Map", "Charted map")):
            page.goto(url + "#/docs")
            follow(page, page.locator("#docs li", has_text=feature).get_by_role("link", name=f"{feature} {doc}"))
            got = feature_title(page), page.locator("#feature .md h2").first.inner_text()
            check(f"docs: the {doc} link of {feature} opens that document", got == (feature, heading), got)
        got = page.locator("aside a[aria-current]").evaluate_all("as => as.map(a => a.id)")
        check("docs: the link isn't marked away from its page", "docs-link" not in got, got)
        follow(page, link)
        follow(page, page.locator("#all"))
        got = rows(page) != [], page.locator("#docs").is_visible()
        check("docs: All tickets leaves it for the board", got == (True, False), got)
        check("docs: no script errors", not errors, errors)
        check("docs: no network requests", not requests, requests)

    with written_url(many_docs_repo) as url, opened(browser, url) as (page, errors, _):
        follow(page, page.locator("#docs-link"))
        page.evaluate("scrollTo(0, 600)")
        settled(page)
        mark(page)
        page.reload()
        reloaded(page)
        got = urlsplit(page.url).fragment, page.locator("#docs").is_visible(), scrolled(page)
        check("docs: a reload stays on the page and keeps the scroll position", got == ("/docs", True, 600), got)
        link = page.locator("#docs a").nth(30)
        for name, leave in (("", lambda: None), (" after reloading the document", page.reload)):
            top = scrolled(page)
            follow(page, link)
            leave()
            page.go_back()
            page.wait_for_function("location.hash === '#/docs'")
            settled(page)
            got = scrolled(page), top
            check(f"docs: Back from a document returns to the page and the place{name}", got[0] == got[1] > 0, got)
        follow(page, page.locator("#all"))
        got = rows(page)
        check("docs: and the board is there to go back to", got != [], got)
        check("docs: no script errors around a reload", not errors, errors)

    with written_url(sort_repo) as url, opened(browser, url) as (page, errors, _):
        follow(page, page.locator("#docs-link"))
        got = page.inner_text("#docs")
        check("docs: a repo with no Spec or map says so", "No Specs or maps under .scratch/." in got and not docs_entries(page), got)

    with written_url(long_names_repo) as url, opened(browser, url, width=NARROW) as (page, _, _):
        page.goto(url + "#/docs")
        got = len(docs_entries(page)), page.evaluate(SIDEWAYS)
        check(f"docs: the page doesn't scroll sideways at {NARROW} px", got == (2, []), got)


def many_docs_repo(repo: Path) -> None:
    ticket(repo, "a", 1, "First", "claimed")
    for n in range(60):
        write(repo / f".scratch/feature-{n:02}/spec.md", f"# Spec {n}\n")


def long_names_repo(repo: Path) -> None:
    write(repo / f".scratch/{LONG}/spec.md", "# Long\n")
    write(repo / f".scratch/{LONG}/map.md", "# Long\n")
    ticket(repo, LONG, 1, "First", "claimed")
    write(repo / ".scratch/an-unbroken_name_that_goes_on_and_on_far_past_what_a_narrow_page_holds_in_one_line/spec.md", "# Longer\n")


# Components


def components_repo(repo: Path) -> None:
    """Root Features and four Components, one nested inside another and one with only closed
    tickets. `alpha` is a Feature of the root, of `app` and of `app/sub`."""
    ticket(repo, "alpha", 1, "Root work", "ready-for-agent")
    write(repo / ".scratch/alpha/spec.md", "# Root alpha\n\nThe quokka.\n")
    app = repo / "app"
    ticket(app, "alpha", 1, "Screen work", "ready-for-agent")
    ticket(app, "alpha", 2, "Screen done", "resolved")
    write(app / ".scratch/alpha/spec.md", "# App alpha\n\nThe wombat.\n")
    ticket(app, "beta", 1, "More screen work", "claimed")
    ticket(app / "sub", "alpha", 1, "Nested work", "ready-for-agent")
    ticket(repo / "app-x", "gamma", 1, "Other work", "ready-for-agent")
    write(repo / "app-x/.scratch/planned/map.md", "# Planned\n")
    ticket(repo / "lib", "old", 1, "Shipped work", "resolved")


def outlined(page, list_: str) -> list[str]:
    """What a list shows, in order: each Component's heading as `# <name>`, each Feature by name."""
    return page.evaluate(
        """list => [...document.querySelectorAll(`${list} > .comp, ${list} > a, ${list} > .grp`)]
             .filter(e => e.checkVisibility())
             .map(e => e.matches('.comp') ? '# ' + e.textContent : e.querySelector('.name').textContent)""",
        list_,
    )


def component_box(name: str) -> str:
    return f'{dropdown("feature")} input[data-component="{name}"]'


def box_state(page, name: str) -> str:
    return page.eval_on_selector(component_box(name), "b => b.indeterminate ? 'partly' : b.checked ? 'ticked' : 'unticked'")


APP = ["app/alpha/01", "app/beta/01"]
ELSEWHERE = ["alpha/01", "app/sub/alpha/01", "app-x/gamma/01"]
ACROSS = ["alpha/01", *APP, "app/sub/alpha/01", "app-x/gamma/01"]


def group_components(browser) -> None:
    with written_url(components_repo) as url, opened(browser, url) as (page, errors, _):
        got = outlined(page, "#features")
        want = ["alpha", "# app", "alpha", "beta", "# app/sub", "alpha", "# app-x", "gamma"]
        check("components: the sidebar lists Features under their Component, root first", got == want, got)
        got = page.locator("#features a").evaluate_all("as => as.map(a => a.dataset.feature)")
        check("components: each sidebar entry is its own Feature", len(set(got)) == 6, got)
        page.get_by_role("checkbox", name="Hide completed features").uncheck()
        got = outlined(page, "#features")
        check("components: a Component with only completed Features has its heading when they show", got == [*want, "# lib", "old"], got)

        got = outlined(page, "#results")
        want = ["alpha", "# app", "app/alpha", "app/beta", "# app/sub", "app/sub/alpha", "# app-x", "app-x/gamma"]
        check("components: the main list groups Features under their Component, root first", got == want, got)

        open_dropdown(page, "feature")
        got = [" ".join(t.split()) for t in page.locator(f"{dropdown('feature')} label").all_inner_texts()]
        want = ["alpha 1", "app 3", "alpha 2", "beta 1", "app/sub 1", "alpha 1", "app-x 1", "gamma 1", "lib 1", "old 1"]
        check("components: the Feature filter groups Features under their Component", got == want, got)
        page.set_checked(component_box("app"), False)
        got = rows(page), summaries(page)[0]
        check("components: unticking a Component hides its own Features, not a nested one's", got == (ELSEWHERE, "Feature 4 of 6"), got)
        got = outlined(page, "#results")
        check("components: and its heading", "# app" not in got and "# app/sub" in got, got)
        unticked_at = page.evaluate("location.hash")
        page.set_checked(component_box("app"), True)
        got = rows(page)
        check("components: ticking a Component shows its Features again", got == ACROSS, got)
        tick(page, "feature", "app/beta", on=False)
        got = rows(page), box_state(page, "app")
        want = ["alpha/01", "app/alpha/01", "app/sub/alpha/01", "app-x/gamma/01"], "partly"
        check("components: a Feature is unticked on its own, and its Component is then partly ticked", got == want, got)
        page.set_checked(component_box("app"), True)
        got = rows(page), box_state(page, "app")
        check("components: ticking a partly ticked Component ticks all of it", got == (ACROSS, "ticked"), got)
        page.keyboard.press("Escape")

        page.fill("#q", "SUB")
        got = rows(page)
        check("components: search matches a Component's name", got == ["app/sub/alpha/01"], got)
        page.fill("#q", "lib")
        got = page.inner_text("#results")
        check("components: and counts its closed tickets", "1 more match in closed tickets" in got, got)
        page.fill("#q", "app-x")
        got = found(page)[1]
        check("components: and finds its Specs and maps", got == ["app-x/planned Map"], got)
        page.fill("#q", "wombat")
        got = found(page)[1]
        check("components: a Spec link names the Component's Feature", got == ["app/alpha Spec"], got)
        follow(page, page.locator("#results .found a"))
        got = feature_title(page), "wombat" in page.inner_text("#feature .md")
        check("components: and opens its Spec, not the root's of the same name", got == ("app/alpha", True), got)
        follow(page, page.locator("#docs-link"))
        follow(page, page.get_by_role("link", name="alpha Spec", exact=True))
        got = feature_title(page), "quokka" in page.inner_text("#feature .md")
        check("components: the root Feature of that name has its own", got == ("alpha", True), got)

        page.goto("about:blank")
        page.goto(url + unticked_at)
        got = rows(page), box_state(page, "app")
        check("components: the address keeps an unticked Component", got == (ELSEWHERE, "unticked"), (unticked_at, got))
        press_all(page, "feature")
        page.set_checked(component_box("app"), True)
        page.keyboard.press("Escape")
        got = page.evaluate("location.hash")
        check("components: the address names a wholly ticked Component", got == "#/?component=app", got)
        page.reload()
        got = rows(page)
        check("components: reload keeps the view", got == APP, got)
        follow(page, page.locator('#features a[data-feature="app-x/gamma"]'))
        page.go_back()
        page.wait_for_function("!location.hash.startsWith('#/feature/')")
        got = rows(page)
        check("components: Back keeps the view", got == APP, got)
        repo = repo_of(url)
        ticket(repo / "app", "delta", 1, "New work", "ready-for-agent")
        write_page(repo)
        page.reload()
        got = rows(page)
        check("components: a ticked Component takes in its new Feature", got == [*APP, "app/delta/01"], got)

        every = ["alpha/01", *APP, "app/delta/01", "app/sub/alpha/01", "app-x/gamma/01"]
        for name, tail, want in (
            ("a Component", "#/?component=app%2Fsub", ["app/sub/alpha/01"]),
            ("a Component and a Feature", "#/?component=app-x&feature=alpha", ["alpha/01", "app-x/gamma/01"]),
            ("a known Component beside an unknown one", "#/?component=nope&component=app-x", ["app-x/gamma/01"]),
            ("an unknown Component", "#/?component=nope", every),
            ("an unknown Feature", "#/?feature=nope%2Falpha", every),
            ("an unknown Feature's page", "#/feature/nope%2Falpha", every),
        ):
            page.goto("about:blank")
            page.goto(url + tail)
            got = rows(page)
            check(f"components: an address naming {name}", got == want, got)
        check("components: no script errors", not errors, errors)
    with written_url(small_repo) as url, opened(browser, url) as (page, _, _):
        got = page.locator(".comp, input[data-component], .of-comp").count()
        check("components: a repo with no Components has no headings or Component boxes", got == 0, got)
    with written_url(deep_repo) as url, opened(browser, url, NARROW) as (page, _, _):
        got = page.evaluate(SIDEWAYS)
        open_dropdown(page, "feature")
        got += page.evaluate(SIDEWAYS)
        check(f"components: a long Component name doesn't make the page scroll sideways at {NARROW} px", got == [], got)


def deep_repo(repo: Path) -> None:
    ticket(repo / ("an-unbroken_component_name_that_goes_on_and_on/" * 3), "alpha", 1, "Deep work", "claimed")


GROUPS = {
    "docs": group_docs,
    "list": group_list,
    "filter": group_filter,
    "sort": group_sort,
    "address": group_address,
    "fixed": group_fixed,
    "closed": group_closed,
    "sidebar": group_sidebar,
    "theme": group_theme,
    "search": group_search,
    "keyboard": group_keyboard,
    "ticket": group_ticket,
    "feature": group_feature,
    "narrowing": group_narrowing,
    "path": group_path,
    "back": group_back,
    "repo": group_repo,
    "upnext": group_upnext,
    "progress": group_progress,
    "flags": group_flags,
    "blockers": group_blockers,
    "age": group_age,
    "live": group_live,
    "clean": group_clean,
    "narrow": group_narrow,
    "speed": group_speed,
    "components": group_components,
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
                if name not in wanted:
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
    named, excepted = [], []
    args = iter(sys.argv[1:])
    for arg in args:
        if arg == "--except":
            excepted.append(next(args, ""))
        else:
            named.append(arg)
    unknown = [w for w in named + excepted if w not in GROUPS]
    if unknown:
        what = ", ".join(w or "(nothing after --except)" for w in unknown)
        cannot_run(f"no group named {what} (the groups: {', '.join(GROUPS)})")
    wanted = [g for g in named or GROUPS if g not in excepted]
    if not wanted:
        cannot_run("every group asked for is excepted")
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
