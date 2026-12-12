#!/usr/bin/env python3
"""Generate browsable static directory indexes for the signed repository."""
from html import escape
from pathlib import Path
import sys
from urllib.parse import quote

DESCRIPTIONS = {
    "apt": "Shared platform and sensor DEBs",
    "apt-ubuntu-26.04": "Ubuntu 26.04 userspace",
    "apt-debian-forky": "Debian forky userspace",
    "arch": "Arch Linux ARM · Pacman packages",
    "rpm": "Fedora · RPM packages",
    "manifests": "Pinned release manifests and checksums",
    "rpm/repodata": "RPM repository metadata",
    "gaokun3.asc": "OpenPGP public key (ASCII)",
    "gaokun3.gpg": "OpenPGP public key (binary)",
}


def file_size(size):
    if size < 1024:
        return f"{size:,} B"
    for unit in ("KiB", "MiB", "GiB"):
        size /= 1024
        if size < 1024 or unit == "GiB":
            return f"{size:,.1f} {unit}"


def index(root, directory):
    relative = directory.relative_to(root)
    location = "/repo/" + (relative.as_posix() + "/" if relative.parts else "")
    home = "../" * len(relative.parts) or "./"
    title = f"Index of {location}" if relative.parts else "Gaokun3 Package Repository"
    rows = ['<tr><td><a href="../">../</a></td><td>—</td></tr>'] if relative.parts else []
    entries = sorted(directory.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower(), p.name))
    for path in entries:
        if path.name == "index.html":
            continue
        name = path.name + ("/" if path.is_dir() else "")
        description = DESCRIPTIONS.get(path.relative_to(root).as_posix(), "")
        detail = f'<small>{escape(description)}</small>' if description else ""
        size = "—" if path.is_dir() else file_size(path.stat().st_size)
        exact = "" if path.is_dir() else f' title="{path.stat().st_size:,} bytes"'
        rows.append(f'<tr><td><a href="{quote(name)}">{escape(name)}</a>{detail}</td><td{exact}>{size}</td></tr>')
    (directory / "index.html").write_text(f"""<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{escape(title)}</title>
<style>
:root {{ color-scheme: light dark; --muted: #586069; --line: #d8dee4; --link: #0969da; }}
@media (prefers-color-scheme: dark) {{ :root {{ --muted: #a0a8b3; --line: #30363d; --link: #58a6ff; }} }}
body {{ font: 15px/1.6 system-ui, sans-serif; background: Canvas; color: CanvasText; max-width: 76rem; margin: 0 auto; padding: 2rem 1rem; }}
h1 {{ font-size: 1.6rem; line-height: 1.3; margin: 1.5rem 0 .4rem; overflow-wrap: anywhere; }}
a {{ color: var(--link); text-decoration: none; }} a:hover {{ text-decoration: underline; }}
p, small, footer {{ color: var(--muted); }} small {{ display: block; font-size: .8rem; }}
nav, footer {{ font-size: .9rem; }} nav {{ border-bottom: 1px solid var(--line); padding-bottom: 1rem; }}
table {{ border-collapse: collapse; width: 100%; table-layout: fixed; margin: 1.5rem 0; }}
th, td {{ text-align: left; border-bottom: 1px solid var(--line); padding: .65rem .4rem; }}
td:first-child a {{ font-family: ui-monospace, monospace; overflow-wrap: anywhere; }}
th:last-child, td:last-child {{ width: 6rem; text-align: right; white-space: nowrap; font-variant-numeric: tabular-nums; }}
footer {{ margin-top: 2rem; }}
</style>
<body>
<nav><a href="{home}">Gaokun3</a> / <a href="https://github.com/gaokun3/repo#use-after-deployment-and-validation">Installation</a> · <a href="https://github.com/gaokun3/packages/releases">Releases</a></nav>
<h1>{escape(title)}</h1>
<p>Native ARM64 platform and userspace packages for Huawei MateBook E Go (Gaokun3).</p>
<table><thead><tr><th scope="col">Name</th><th scope="col">Size</th></tr></thead><tbody>
{chr(10).join(rows)}
</tbody></table>
<footer><a href="https://github.com/gaokun3/repo">Repository source</a> · <a href="{home}gaokun3.asc">Signing key</a></footer>
</body>
</html>
""", encoding="utf-8")


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve(strict=True)
    for directory in [root, *sorted(p for p in root.rglob("*") if p.is_dir())]:
        index(root, directory)
