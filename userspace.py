"""Import digest-pinned runtime packages and generate dependency-only packages."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

TARGETS = {"ubuntu": ("apt-ubuntu-26.04", "deb"), "debian": ("apt-debian-forky", "deb"),
           "fedora": ("rpm", "rpm"), "arch": ("arch", "arch")}
META = "gaokun3-userspace"


def package_name(path, fmt):
    if fmt == "arch":
        output = subprocess.check_output(["bsdtar", "-xOf", path, ".PKGINFO"], text=True)
        return next(line.split(" = ")[1] for line in output.splitlines() if line.startswith("pkgname = "))
    cmd = ["dpkg-deb", "-f", path, "Package"] if fmt == "deb" else ["rpm", "-qp", "--qf", "%{NAME}", path]
    return subprocess.check_output(cmd, text=True).strip()


def metapackage(fmt, distro, version, deps, dest, tmp):
    desc = "Gaokun3 desktop hardware userspace for " + distro
    if fmt == "deb":
        control = tmp / "DEBIAN/control"
        control.parent.mkdir()
        control.write_text(f"""Package: {META}
Version: {version}-1+{distro}
Architecture: all
Maintainer: Gaokun3 <noreply@github.com>
Depends: {", ".join(deps)}
Description: {desc}
""")
        subprocess.run(["dpkg-deb", "--root-owner-group", "--build", tmp, dest], check=True)
    elif fmt == "rpm":
        spec = tmp / "meta.spec"
        spec.write_text(f"""Name: {META}
Version: {version}
Release: 1
BuildArch: noarch
License: MIT
Summary: {desc}
Requires: {", ".join(deps)}
%description
{desc}
%files
""")
        subprocess.run(["rpmbuild", "-bb", "--define", f"_topdir {tmp}", spec], check=True)
        shutil.copy2(tmp / f"RPMS/noarch/{META}-{version}-1.noarch.rpm", dest)
    else:
        (tmp / "PKGBUILD").write_text(f"""pkgname={META}
pkgver={version}
pkgrel=1
pkgdesc='{desc}'
arch=('any')
license=('MIT')
depends=({' '.join(deps)})
options=('!debug')
package() {{ :; }}
""")
        subprocess.run(["makepkg", "--nodeps", "--noconfirm"], cwd=tmp, env=dict(os.environ, PKGEXT=".pkg.tar.zst"), check=True)
        shutil.copy2(tmp / f"{META}-{version}-1-any.pkg.tar.zst", dest)


def stage(out, pins, download, base, formats):
    commit, digest = pins.pop("dependencies")
    if not re.fullmatch("[0-9a-f]{40}", commit):
        raise ValueError("Expected a pinned packages commit")
    data = out / "manifests/userspace.json"
    download(f"https://raw.githubusercontent.com/gaokun3/packages/{commit}/userspace.json", data, digest)
    config = json.loads(data.read_text())
    version = config["version"]
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", version):
        raise ValueError("Invalid metapackage version")
    for fmt, (subdir, _) in formats.items():
        tag, digest = pins.pop("sensors-" + fmt)
        ver = re.fullmatch(r"sensors-config-v([0-9.]+)", tag).group(1)
        name = {"deb": f"gaokun3-sensors-config_{ver}-1_all.deb",
                "rpm": f"gaokun3-sensors-config-{ver}-1.noarch.rpm",
                "arch": f"gaokun3-sensors-config-{ver}-1-any.pkg.tar.zst"}[fmt]
        path = out / subdir / name
        download(f"{base}/{tag}/{name}", path, digest)
        if package_name(path, fmt) != "gaokun3-sensors-config":
            raise ValueError(name)
    for distro, (subdir, fmt) in TARGETS.items():
        tag, digest = pins.pop("userspace-" + distro)
        if not re.fullmatch(r"v[0-9A-Za-z.-]+", tag):
            raise ValueError(tag)
        dest = out / subdir
        dest.mkdir(exist_ok=True)
        deps = config["common"] + config[distro]
        if len(set(deps)) != len(deps) or not all(re.fullmatch("[a-z0-9][a-z0-9.+-]*", d) for d in deps):
            raise ValueError(deps)
        expected = set(deps)
        expected.remove("gaokun3-sensors-config")
        with tempfile.TemporaryDirectory() as work:
            archive = Path(work) / "bundle.tgz"
            download(f"{base}/{tag}/gaokun3-packages-{distro}-arm64.tar.gz", archive, digest)
            # Never extract links, paths or scripts from the bundle.
            with tarfile.open(archive) as bundle:
                checks = bundle.extractfile("./SHA256SUMS").read().decode().splitlines()
                sums = {name.removeprefix("./"): sha for sha, name in (s.split() for s in checks)}
                for member in bundle:
                    if member.isdir() or member.name in ("./SHA256SUMS", "SHA256SUMS"):
                        continue
                    name = member.name.removeprefix("./")
                    if (not member.isfile() or not re.fullmatch(r"[A-Za-z0-9_.+~-]+", name)
                            or not name.endswith(formats[fmt][1])):
                        raise ValueError(member.name)
                    path = dest / name
                    with path.open("xb") as f:
                        shutil.copyfileobj(bundle.extractfile(member), f)
                    if hashlib.sha256(path.read_bytes()).hexdigest() != sums.pop(name):
                        raise ValueError(name)
                    pkg = package_name(path, fmt)
                    print(distro, pkg, name, flush=True)
                    expected.remove(pkg)
                if expected or sums:
                    raise ValueError((expected, sums))
            archive.unlink()
            metapackage(fmt, distro, version, deps, dest, Path(work))
    if pins:
        raise ValueError(pins)
