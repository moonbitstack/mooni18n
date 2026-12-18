"""Gate for the static documentation site. It checks the structure the site
promises: five-piece coverage, English pages, icons, shared navigation, local
links and anchors, the styling invariants (custom scrollbars, selection and
drag guards, ligatures, reduced motion, no radiused single-side bars), the
browser demo wiring, the docs workflow, and that docs/api.html matches its
generator. Usage: python3 scripts/check_site.py."""

import html
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
PAGES = ["index.html", "guide.html", "api.html", "workbench.html"]
REPO = "https://github.com/moonbitstack/mooni18n"
REQUIRED_ASSETS = [
    "assets/logo.svg",
    "assets/css/base.css",
    "assets/css/pages.css",
    "assets/css/interactions.css",
    "assets/js/theme.js",
    "assets/js/site.js",
    "assets/js/demo.js",
]
errors = []


def fail(message):
    errors.append(message)


def read(path):
    return path.read_text(encoding="utf-8")


def check_files():
    for name in PAGES:
        if not (DOCS / name).is_file():
            fail(f"missing required page docs/{name}")
    if not (ROOT / "docs" / "skills" / "mooni18n" / "SKILL.md").is_file():
        fail("missing docs/skills/mooni18n/SKILL.md")
    for rel in REQUIRED_ASSETS:
        if not (DOCS / rel).is_file():
            fail(f"missing docs/{rel}")
    if not (DOCS / "api.template.html").is_file():
        fail("missing docs/api.template.html")


def ids_of(path):
    text = read(path)
    return set(re.findall(r'\bid="([^"]+)"', text))


def check_html_pages():
    anchor_cache = {}
    for name in PAGES:
        path = DOCS / name
        if not path.is_file():
            continue
        text = read(path)
        if not re.match(r'<!DOCTYPE html>\s*<html lang="en">', text):
            fail(f"{name}: must open with <!DOCTYPE html> and <html lang=\"en\">")
        if '<meta name="viewport"' not in text:
            fail(f"{name}: missing viewport meta")
        if "<title>" not in text or "<meta name=\"description\"" not in text:
            fail(f"{name}: missing title or description")
        if len(re.findall(r"<h1\b", text)) != 1:
            fail(f"{name}: expected exactly one <h1>")
        icon = re.search(r'<link rel="icon" href="([^"]+)"', text)
        if not icon:
            fail(f"{name}: missing <link rel=\"icon\">")
        else:
            href = icon.group(1)
            if not href.startswith("data:image/svg+xml,"):
                fail(f"{name}: favicon must be an SVG data URI")
            if "xmlns='http://www.w3.org/2000/svg'" not in href:
                fail(f"{name}: favicon data URI needs xmlns with single quotes")
            if '"' in href:
                fail(f"{name}: favicon data URI must use single quotes inside href")
        header = re.search(r"<header class=\"site-header\">.*?</header>", text, re.S)
        footer = re.search(r"<footer class=\"site-footer\">.*?</footer>", text, re.S)
        if not header or REPO not in header.group(0):
            fail(f"{name}: top header lacks the GitHub repository link")
        if not footer or REPO not in footer.group(0):
            fail(f"{name}: footer lacks the GitHub repository link")
        nav = re.search(r'<nav class="top-nav".*?</nav>', text, re.S)
        if not nav:
            fail(f"{name}: missing top navigation")
        else:
            nav_text = nav.group(0)
            for target in ["index.html", "guide.html", "api.html", "workbench.html"]:
                if f'href="{target}"' not in nav_text:
                    fail(f"{name}: navigation missing {target}")
            current = re.findall(r'href="([^"]+)" aria-current="page"', nav_text)
            if len(current) != 1 or (current and current[0] != name):
                fail(f"{name}: aria-current must mark this page exactly once")
        for asset in [
            "assets/css/base.css",
            "assets/css/pages.css",
            "assets/css/interactions.css",
            "assets/js/theme.js",
            "assets/js/site.js",
        ]:
            if asset.split("/")[-1] not in text:
                fail(f"{name}: does not reference {asset}")
        for ref in re.findall(r'(?:href|src)="([^"]+)"', text):
            if re.match(r"^(https?:|mailto:|data:|#|javascript:)", ref):
                continue
            target = ref.split("#", 1)[0]
            fragment = ref.split("#", 1)[1] if "#" in ref else ""
            if not target:
                continue
            resolved = (DOCS / target).resolve()
            if not resolved.is_file():
                fail(f"{name}: broken local reference {ref}")
                continue
            if target.endswith(".html") and fragment:
                if target not in anchor_cache:
                    anchor_cache[target] = ids_of(resolved)
                if fragment not in anchor_cache[target]:
                    fail(f"{name}: broken anchor {ref}")
        for local_id in re.findall(r'href="#([^"]+)"', text):
            if local_id not in ids_of(path):
                fail(f"{name}: broken on-page anchor #{local_id}")


def strip_css_comments(text):
    return re.sub(r"/\*.*?\*/", "", text, flags=re.S)


def supports_ranges(css):
    ranges = []
    token = "@supports not selector(::-webkit-scrollbar)"
    start = 0
    while True:
        idx = css.find(token, start)
        if idx == -1:
            break
        brace = css.find("{", idx)
        if brace == -1:
            break
        depth = 0
        pos = brace
        while pos < len(css):
            if css[pos] == "{":
                depth += 1
            elif css[pos] == "}":
                depth -= 1
                if depth == 0:
                    ranges.append((brace, pos + 1))
                    break
            pos += 1
        start = pos + 1
    return ranges


def css_leaf_blocks(css):
    stack = []
    i = 0
    n = len(css)
    while i < n:
        ch = css[i]
        if ch == "{":
            stack.append(css.find("\n", i) + 1 if "\n" in css[i:] else n)
            i += 1
        elif ch == "}":
            if stack:
                start = stack.pop()
                yield css[start:i]
            i += 1
        else:
            i += 1


def check_css():
    css_paths = list((DOCS / "assets" / "css").glob("*.css"))
    if not css_paths:
        fail("no stylesheets in docs/assets/css")
        return
    combined = ""
    for path in sorted(css_paths):
        raw = strip_css_comments(read(path))
        combined += "\n" + raw
        ranges = supports_ranges(raw)
        for match in re.finditer(r"scrollbar-(?:width|color)\s*:", raw):
            if not any(start <= match.start() < end for start, end in ranges):
                fail(
                    f"{path.name}: scrollbar-width/scrollbar-color outside "
                    f"@supports not selector(::-webkit-scrollbar): {match.group(0)}"
                )
        for body in css_leaf_blocks(raw):
            if "{" in body:
                continue
            radius = re.search(r"border-radius\s*:\s*([^;]+)", body)
            if re.search(r"border-(?:left|top)\s*:\s*[^;]*(?:solid|\d)", body) and radius:
                tokens = radius.group(1).strip().split()
                if any(tok not in ("0", "0px") for tok in tokens):
                    fail(
                        f"{path.name}: a radiused box has a single-side border: "
                        f"{body.strip()[:80]}"
                    )
    for token in [
        "user-select: none",
        "user-select: text",
        "-webkit-user-drag: none",
        "font-variant-ligatures: no-contextual",
        "prefers-reduced-motion: reduce",
        "@view-transition",
        "--scroll-progress",
        "::-webkit-scrollbar",
        "scrollbar-width: thin",
        "data-theme=\"dark\"",
    ]:
        if token not in combined:
            fail(f"stylesheet set is missing {token}")
    if not re.search(r"@media\s*\(max-width:\s*390px\)", combined):
        fail("stylesheet set has no 390px phone breakpoint")
    if "border-left" in combined and "clip-path" not in combined:
        fail("left accent rules should use a clipped trapezoid")


def check_js():
    theme = read(DOCS / "assets" / "js" / "theme.js")
    for token in [
        '"system"',
        '"light"',
        '"dark"',
        '"scheduled"',
        "sessionStorage",
        "Intl.DateTimeFormat",
        "timeZone",
        "hour",
        "7",
        "19",
        "prefers-color-scheme: dark",
    ]:
        if token not in theme:
            fail(f"theme.js missing {token}")
    if "localStorage" in theme:
        fail("theme.js must use sessionStorage, not localStorage")
    site = read(DOCS / "assets" / "js" / "site.js")
    for token in ["dragstart", "selectstart", "ctrlKey", "metaKey", "at-top", "copy-btn", "--scroll-progress"]:
        if token not in site:
            fail(f"site.js missing {token}")
    demo = read(DOCS / "assets" / "js" / "demo.js")
    for token in [
        "../engine/mooni18n.js",
        "browser_negotiate",
        "browser_plural",
        "browser_format",
        "browser_catalog",
    ]:
        if token not in demo:
            fail(f"demo.js missing {token}")
    for forbidden in ["Intl.Locale", "Intl.PluralRules", "new Intl."]:
        if forbidden in demo:
            fail(f"demo.js re-implements browser i18n through {forbidden}")
    dm = read(DOCS / "assets" / "js" / "demo.js")
    if "segmenter" in dm or "pluralRules" in dm:
        fail("demo.js should only call the compiled library")


def check_structure():
    logo = read(DOCS / "assets" / "logo.svg")
    if "<svg" not in logo or "xmlns=\"http://www.w3.org/2000/svg\"" not in logo:
        fail("logo.svg must be a standalone SVG with xmlns")
    if "viewBox=" not in logo:
        fail("logo.svg missing viewBox")
    if "<title>" not in logo or "i18n" not in logo:
        fail("logo.svg must carry a title naming i18n")
    if logo.count('class="spine ') != 4:
        fail("logo.svg must draw four book spines")
    if "Q" not in logo or "C" not in logo:
        fail("logo.svg should carry rounded spine tops and curved letters")
    if "prefers-color-scheme: dark" not in logo:
        fail("logo.svg should adapt to dark colour schemes")
    if "<image" in logo or "href=" in logo:
        fail("logo.svg must be self-contained")
    gitignore = read(ROOT / ".gitignore")
    if "docs/engine/" not in gitignore:
        fail(".gitignore must ignore docs/engine/")
    moonignore = read(ROOT / ".moonignore")
    if "src/examples/" not in moonignore:
        fail(".moonignore must ignore src/examples/")
    result = subprocess.run(
        ["git", "ls-files", "--", "docs/engine"],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    if result.returncode == 0 and result.stdout.strip():
        fail("docs/engine build output must not be committed")
    workflow = ROOT / ".github" / "workflows" / "docs.yml"
    if not workflow.is_file():
        fail("missing .github/workflows/docs.yml")
    else:
        wf = read(workflow)
        for token in [
            "name: Docs",
            "ubuntu-26.04",
            "actions/configure-pages@v6",
            "actions/upload-pages-artifact@v5",
            "actions/deploy-pages@v5",
            "src/examples/browser",
            "docs/engine/mooni18n.js",
            "gen_api.py",
            "git diff --exit-code docs/api.html",
            "check_snippets.py",
            "check_site.py",
        ]:
            if token not in wf:
                fail(f"docs.yml missing {token}")
    result = subprocess.run(
        [sys.executable, str(ROOT / "scripts" / "gen_api.py"), "--check"],
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    if result.returncode != 0:
        fail("docs/api.html is out of date: " + (result.stderr or result.stdout).strip())


def main():
    check_files()
    check_html_pages()
    check_css()
    check_js()
    check_structure()
    if errors:
        for message in errors:
            print("FAIL: " + message)
        print(f"{len(errors)} site check(s) failed")
        return 1
    print(
        f"site check passed: {len(PAGES)} pages, "
        f"{len(REQUIRED_ASSETS)} assets, API fresh, blocks self-checked"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
