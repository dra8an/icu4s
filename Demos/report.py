"""Writes Verification/demos-report.md from Demos/results.json (Demos/build.py; decision 180).

    python3 -I -B Demos/report.py
"""
import json
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
results = json.load(open(os.path.join(ROOT, "Demos", "results.json")))


def kb(n):
    return "%.1f KB" % (n / 1024) if n is not None else "–"


def data_summary(r):
    """The kinds of the data, with their bytes, and the locales with data."""
    kinds, locales = [], set()
    for line in r.get("data", []):
        m = re.match(r"data: (\S+)\s+([\d,]+) bytes(.*)", line)
        if not m or m.group(1) in ("the", "in"):
            continue
        kinds.append("%s %s" % (m.group(1), kb(int(m.group(2).replace(",", "")))))
        found = re.search(r"Locales with data: ([^.]*)\.", m.group(3))
        if found:
            locales.update(x for x in found.group(1).split() if x != "und")
    return kinds, sorted(locales)


def row(r):
    kinds, locales = data_summary(r)
    s = r.get("static", {})
    sh = r.get("shared")
    shared = ("%s / %s" % (kb(sh["library_content"]), kb(sh["app_content"])) + ("" if sh["same_output"] else " (output differs!)")) if sh else "–"
    shared_total = kb(sh["library_content"] + sh["app_content"]) if sh else "–"
    return ("| **%s** %s | %s | %s | %s (%s); locales: %s | %s / %s | %s | %s |"
            % (r["name"], r["title"], "<br>".join("`%s`" % a for a in r["apis"]), ", ".join(r["products"]),
               kb(r.get("data_bytes", 0)), ", ".join(kinds) or "none", ", ".join(locales) or "none",
               kb(s.get("file")), kb(s.get("content")), shared, shared_total))


toolchain = subprocess.run(["swift", "--version"], capture_output=True, text=True).stdout.strip().split("\n")[0]
commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
reference = 132672   # the app-size reference app (a region's name): Verification/benchmarks/app-size-*.txt
out = ["# The demos: what each one costs",
       "",
       "Made by `python3 -I -B Demos/build.py --shared` and `python3 -I -B Demos/report.py` (decision 180) at %s, with %s; macOS arm64, release, stripped. "
       "Each demo is a package of its own under `Demos/`; run one with `swift run -c release` in its folder after `Demos/build.py` has written its data." % (commit, toolchain),
       "",
       "- **Data**: the bytes the data tool writes into the app (the kinds and the locales the app's code and its `icu-data.json` name).",
       "- **Static app**: the app with icu4s linked into it, stripped: the file / its content (the sum of its sections; the file moves in steps of 16 KB pages). The data is inside it.",
       "- **Shared**: a dynamic library built only for this app (a wrapper target of the demo that re-exports its modules: the `…Kit` product), stripped with `strip -x`, and the app linked against it (with the same data): library content / app content. The library exports all public code of its modules, so it keeps more than the static link, which keeps only what the app reaches.",
       "- The Swift runtime is a system library and is counted in neither. The reference app (only a region's name) is %s of file." % kb(reference),
       "",
       "## Scenarios and mixed demos",
       "",
       "| Demo | APIs used | Modules | Data | Static app (file / content) | Shared: library / app (content) | Shared total |",
       "|---|---|---|---|---|---|---|"]
for group in ("scenario", "mixed"):
    for r in results.values():
        if r["group"] == group:
            out.append(row(r) if "error" not in r else "| **%s** | build failed: %s |  |  |  |  |  |" % (r["name"], r["error"][:200].replace("\n", " ")))
out += ["", "## Growth ladder", "",
        "Each step adds modules to the one before; the app calls one thing of each. Static links only.", "",
        "| Step | Modules | Data | + data | Static content | + code and data |", "|---|---|---|---|---|---|"]
previous = None
for r in results.values():
    if r["group"] != "ladder" or "static" not in r:
        continue
    c, d = r["static"]["content"], r["data_bytes"]
    out.append("| %s | %s | %s | %s | %s | %s |" % (r["name"], ", ".join(r["products"]), kb(d), "+" + kb(d - previous[1]) if previous else "–",
                                                    kb(c), "+" + kb(c - previous[0]) if previous else "–"))
    previous = (c, d)
out += ["", "## M1 with more locales", "",
        "M1 (a date, display names, collation, numbers and a currency) with the data of 1, 5, 20 and all locales (its code is the same; `icu-data.json` lists the locales).", "",
        "| Locales | Data | Static file | Static content |", "|---|---|---|---|"]
for r in results.values():
    if r["group"] == "locales" and "static" in r:
        out.append("| %s | %s | %s | %s |" % (r["title"].replace("M1 with ", ""), kb(r["data_bytes"]), kb(r["static"]["file"]), kb(r["static"]["content"])))
out += ["", "## Outputs", "", "What each demo prints (the static and the shared app print the same; checked by Demos/build.py).", ""]
for r in results.values():
    if r["group"] in ("scenario", "mixed") and "output" in r:
        out += ["**%s**" % r["name"], "", "```", r["output"].rstrip(), "```", ""]
open(os.path.join(ROOT, "Verification", "demos-report.md"), "w").write("\n".join(out) + "\n")
print("Verification/demos-report.md")


# The page for the private Artifact (work/demos-report.html): the same tables, and a chart of each static app's code and data.
def esc(text):
    return str(text).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


demos = [r for r in results.values() if r["group"] in ("scenario", "mixed") and "static" in r]
biggest = max(r["static"]["content"] for r in demos)
bars = []
for r in demos:
    data, total = r["data_bytes"], r["static"]["content"]
    code = total - data
    bars.append('<div class="bar-row"><span class="bar-name">%s</span><span class="bar" style="--code:%.2f%%;--data:%.2f%%">'
                '<i class="code"></i><i class="data"></i></span><span class="bar-value">%s <small>(%s data)</small></span></div>'
                % (esc(r["name"]), 100 * code / biggest, 100 * data / biggest, kb(total), kb(data)))
rows = []
for r in demos:
    kinds, locales = data_summary(r)
    sh = r.get("shared")
    rows.append("<tr><th scope=row><span class=demo>%s</span><span class=sub>%s</span></th><td class=apis>%s</td><td>%s</td>"
                "<td class=num>%s</td><td class=kinds>%s<br><span class=sub>locales: %s</span></td><td class=num>%s<br><span class=sub>%s file</span></td>"
                "<td class=num>%s<br><span class=sub>library</span></td><td class=num>%s<br><span class=sub>app</span></td><td class=num>%s</td></tr>"
                % (esc(r["name"]), esc(r["title"]), "<br>".join("<code>%s</code>" % esc(a) for a in r["apis"]), esc(", ".join(r["products"])),
                   kb(r["data_bytes"]), esc(", ".join(kinds) or "none"), esc(", ".join(locales) or "none"), kb(r["static"]["content"]),
                   kb(r["static"]["file"]), kb(sh["library_content"]) if sh else "–", kb(sh["app_content"]) if sh else "–",
                   kb(sh["library_content"] + sh["app_content"]) if sh else "–"))
ladder, previous = [], None
for r in results.values():
    if r["group"] == "ladder" and "static" in r:
        c, d = r["static"]["content"], r["data_bytes"]
        ladder.append("<tr><th scope=row>%s</th><td>%s</td><td class=num>%s</td><td class=num>%s</td><td class=num>%s</td><td class=num>%s</td></tr>"
                      % (esc(r["name"]), esc(", ".join(r["products"])), kb(d), ("+" + kb(d - previous[1])) if previous else "–", kb(c),
                         ("+" + kb(c - previous[0])) if previous else "–"))
        previous = (c, d)
scaling = ["<tr><th scope=row>%s</th><td class=num>%s</td><td class=num>%s</td><td class=num>%s</td></tr>"
           % (esc(r["title"].replace("M1 with ", "")), kb(r["data_bytes"]), kb(r["static"]["content"]), kb(r["static"]["file"]))
           for r in results.values() if r["group"] == "locales" and "static" in r]
page = open(os.path.join(ROOT, "Demos", "report-template.html")).read()
page = (page.replace("{{BARS}}", "\n".join(bars)).replace("{{ROWS}}", "\n".join(rows)).replace("{{LADDER}}", "\n".join(ladder))
        .replace("{{SCALING}}", "\n".join(scaling)).replace("{{TOOLCHAIN}}", esc(toolchain)).replace("{{COMMIT}}", esc(commit)))
os.makedirs(os.path.join(ROOT, "work"), exist_ok=True)
open(os.path.join(ROOT, "work", "demos-report.html"), "w").write(page)
print("work/demos-report.html")
