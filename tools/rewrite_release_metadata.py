"""Preview or apply concise release descriptions. Never modify tags or assets."""
import argparse
import json
import os
import re
import subprocess
import time
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
TAG_RE = re.compile(r"v(\d+\.\d+\.\d+)-alpha\.\d+")
DESKTOP = (("Windows x64", "Omnialldoc-Windows-x64.zip"),
           ("Linux x64", "Omnialldoc-Linux-x64.tar.gz"))


def gh(*args):
    return subprocess.run(["gh", *args], check=True, capture_output=True, text=True).stdout


def notes_for(tag):
    match = TAG_RE.fullmatch(tag)
    if not match:
        raise ValueError(f"Invalid preview tag {tag}")
    path = ROOT / "docs" / f"release-{tag[1:]}.md"
    if not path.is_file():
        path = path.with_name(f"release-{match[1]}-alpha.1.md")
    notes = path.read_text(encoding="utf-8").strip()
    if re.search("[\u0400-\u052f]", notes) or any(
            h not in notes for h in ("## What's New", "## Known Limitations")):
        raise ValueError(f"Check English release notes for {tag}")
    return path.name, notes


def render(repo, tag, assets, source=None, run=None):
    """Build links from the assets of that release, including Android-only previews."""
    filename, notes = notes_for(tag)
    names = set(assets)
    version = TAG_RE.fullmatch(tag)[1]
    branded = f"Omnialldoc-{version}-arm64-preview.apk"
    legacy = f"ArtOfficeCraft-Mobile-{version}-arm64-preview.apk"
    apks = {n for n in names if n.lower().endswith(".apk")}
    if not apks or not apks <= {branded, legacy} or "SHA256SUMS.txt" not in names:
        raise ValueError(f"Unexpected downloads for {tag}")
    base = f"https://github.com/{repo}"
    def asset(label, name):
        return f"[{label}]({base}/releases/download/{tag}/{quote(name)})"

    downloads = [asset("Android ARM64", branded if branded in names else legacy)]
    downloads.extend(asset(label, name) for label, name in DESKTOP if name in names)
    # Some older tags predate the English notes. Link to their canonical history.
    refs = [f"[Release notes]({base}/blob/main/docs/{filename})", asset("SHA-256", "SHA256SUMS.txt")]
    if source and re.fullmatch("[0-9a-f]{40}", source):
        refs.append(f"[Source]({base}/commit/{source})")
    if run and str(run).isdigit():
        refs.append(f"[Checks]({base}/actions/runs/{run})")
    intro, changes = notes.split("## What's New", 1)
    first = changes.strip().splitlines()[0].removeprefix("- ")
    summary = re.split(r"(?<=\.)\s+", first, maxsplit=1)[0]
    if len(paragraphs := intro.strip().split("\n\n")) == 2:
        line = paragraphs[1]
        if line[:1].isalpha() and "\n" not in line and len(line) <= 200:
            summary = line
    lines = ["**" + " · ".join(downloads) + "**"]
    if summary and len(summary) <= 200 and summary.endswith((".", "!", "?")):
        lines.append(summary)
    lines.append(" · ".join(refs))
    return "\n\n".join(lines)


def prepare(repo, releases, output):
    changes = []
    for release in releases:
        tag = release["tag_name"]
        if release["draft"] or not TAG_RE.fullmatch(tag):
            continue
        old = release["body"] or ""
        source = re.search(r"(?:Source(?: commit)?:\s*`?|/commit/)([0-9a-f]{40})", old)
        run = re.search(r"/actions/runs/(\d+)", old)
        assets = [a for a in release["assets"] if a["state"] == "uploaded"]
        base = f"https://github.com/{repo}/releases/download/{tag}/"
        for asset in assets:
            if asset["browser_download_url"] != base + quote(asset["name"]):
                raise ValueError(f"Unexpected release asset URL for {tag}")
        body = render(repo, tag, [a["name"] for a in assets],
                      source[1] if source else None, run[1] if run else None)
        if old.strip() == body:
            continue
        (output / f"{tag}.original.md").write_text(old, encoding="utf-8")
        (output / f"{tag}.md").write_text(body + "\n", encoding="utf-8")
        changes.append((tag, release["id"], body))
    return changes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--tag")
    parser.add_argument("--output", type=Path, default=ROOT / "build/release-notes-review")
    args = parser.parse_args()
    repo = os.getenv("GITHUB_REPOSITORY") or gh("repo", "view", "--json", "nameWithOwner",
                                               "--jq", ".nameWithOwner").strip()
    api = f"repos/{repo}/releases"
    if args.tag:
        if not TAG_RE.fullmatch(args.tag):
            parser.error("Use a preview tag")
        releases = [json.loads(gh("api", f"{api}/tags/{args.tag}"))]
    else:
        pages = json.loads(gh("api", "--paginate", "--slurp", f"{api}?per_page=100"))
        releases = [entry for page in pages for entry in page]
    args.output.mkdir(parents=True, exist_ok=True)
    changes = prepare(repo, releases, args.output)
    print(f"Validated {len(releases)} releases, {len(changes)} descriptions to change", flush=True)
    if args.apply:
        for tag, rid, body in changes:
            updated = json.loads(gh("api", "--method", "PATCH", f"{api}/{rid}", "-f", f"body={body}"))
            if updated["tag_name"] != tag or updated["body"].strip() != body:
                raise RuntimeError(f"Failed to verify {tag}")
            print(f"Updated {tag}", flush=True)
            time.sleep(1.2)


if __name__ == "__main__":
    main()
