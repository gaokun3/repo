#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname -- "$0")"
: "${GPGKEY:?Set GPGKEY to the repository signing key fingerprint}"
OUT="$(realpath -m "${1:-out}")"
# Build a fresh site; never modify packages in the source Release.
python3 fetch.py "$OUT"

gpg --batch --export "$GPGKEY" > "$OUT/gaokun3.gpg"
gpg --batch --armor --export "$GPGKEY" > "$OUT/gaokun3.asc"
test -s "$OUT/gaokun3.gpg"
(
    cd "$OUT/apt"
    apt-ftparchive packages . > Packages
    gzip -n -k Packages
    apt-ftparchive -o APT::FTPArchive::Release::Origin=Gaokun3 \
        -o APT::FTPArchive::Release::Label=Gaokun3 release . > Release
    gpg --batch --yes --local-user "$GPGKEY" --clearsign --output InRelease Release
    gpg --batch --yes --local-user "$GPGKEY" --armor --detach-sign --output Release.gpg Release
    gpgv --keyring "$OUT/gaokun3.gpg" InRelease
)
(
    cd "$OUT/rpm"
    # Sign staged RPM copies, preserving the original Release assets.
    rpmsign --define "__gpg /usr/bin/gpg" --define "_gpg_name $GPGKEY" --addsign ./*.rpm
    db="$(mktemp -d)"
    trap 'rm -rf "$db"' EXIT
    rpm --dbpath "$db" --import "$OUT/gaokun3.asc"
    rpmkeys --dbpath "$db" --checksig ./*.rpm
    createrepo_c .
    gpg --batch --yes --local-user "$GPGKEY" --armor --detach-sign repodata/repomd.xml
    gpgv --keyring "$OUT/gaokun3.gpg" repodata/repomd.xml.asc repodata/repomd.xml
)
(
    cd "$OUT/arch"
    for pkg in ./*.pkg.tar.zst; do
        gpg --batch --yes --local-user "$GPGKEY" --detach-sign "$pkg"
        gpgv --keyring "$OUT/gaokun3.gpg" "$pkg.sig" "$pkg"
    done
    repo-add -s -k "$GPGKEY" gaokun3.db.tar.gz ./*.pkg.tar.zst
    # Pages artifacts cannot contain symlinks.
    for alias in gaokun3.db gaokun3.db.sig gaokun3.files gaokun3.files.sig; do
        if [[ -L "$alias" ]]; then cp -L "$alias" "$alias.tmp"; mv -f "$alias.tmp" "$alias"; fi
    done
    [[ -f gaokun3.db.sig ]] || cp gaokun3.db.tar.gz.sig gaokun3.db.sig
    gpgv --keyring "$OUT/gaokun3.gpg" gaokun3.db.sig gaokun3.db
)
cat > "$OUT/index.html" <<'HTML'
<!doctype html><html lang="en"><meta charset="utf-8"><title>Gaokun3 packages</title><h1>Gaokun3 package repository</h1><p>Native ARM64 platform packages. <a href="https://github.com/gaokun3/repo">Installation and source</a>.</p><p><a href="gaokun3.asc">Repository public key</a> · <a href="https://github.com/gaokun3/packages/releases">Package releases</a></p></html>
HTML
[[ -z "$(find "$OUT" -type l -print -quit)" ]]
# Leave headroom below the Pages 1 GB limit.
[[ "$(du -sb "$OUT" | cut -f1)" -lt 950000000 ]]
du -sh "$OUT"
