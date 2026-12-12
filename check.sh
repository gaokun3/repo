#!/usr/bin/env bash
# Check the currently published repository, independently of new release pins.
# Run as root on a disposable Linux runner; never install any platform packages.
set -euo pipefail
export LC_ALL=C
base=https://gaokun3.github.io/repo
fingerprint=F7C52EBFB956CDAADB3F7085CAFB663D5BE520B5
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
chmod 755 "$tmp"
export GNUPGHOME="$tmp/gnupg"
install -d -m 700 "$GNUPGHOME"
curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 "$base/gaokun3.asc" -o "$tmp/key.asc"
actual="$(gpg --batch --with-colons --show-keys "$tmp/key.asc" | awk -F: '$1=="pub"{primary=1;next} $1=="fpr" && primary{print $10;primary=0}')"
[[ "$actual" = "$fingerprint" ]]
gpg --batch --dearmor -o "$tmp/key.gpg" "$tmp/key.asc"

# APT: isolated lists, cache, status and source configuration.
mkdir -p "$tmp/apt/lists/partial" "$tmp/apt/archives/partial" "$tmp/apt/packages" "$tmp/apt/empty"
touch "$tmp/apt/status"
printf 'deb [arch=arm64 signed-by=%s] %s/apt/ ./\n' "$tmp/key.gpg" "$base" > "$tmp/apt/sources.list"
cat > "$tmp/apt.conf" <<EOF
Dir::Etc::parts "$tmp/apt/empty";
Dir::Etc::main "/dev/null";
Dir::Etc::sourcelist "$tmp/apt/sources.list";
Dir::Etc::sourceparts "$tmp/apt/empty";
Dir::State::status "$tmp/apt/status";
Dir::State::lists "$tmp/apt/lists";
Dir::Cache::archives "$tmp/apt/archives";
Dir::Cache::pkgcache "";
Dir::Cache::srcpkgcache "";
APT::Architecture "arm64";
APT::Architectures { "arm64"; };
APT::Update::Error-Mode "any";
Acquire::Retries "2";
EOF
chown _apt "$tmp/apt/packages"
export APT_CONFIG="$tmp/apt.conf"
apt-get update
apt-cache policy linux-gaokun3 firmware-gaokun3 gaokun3-support
image="$(apt-cache depends linux-gaokun3 | awk '/Depends: linux-image-/{print $2}')"
[[ -n "$image" && "$image" != *$'\n'* ]]
modules="$(apt-cache depends "$image" | awk '/Depends: linux-modules-/{print $2}')"
[[ -n "$modules" && "$modules" != *$'\n'* ]]
(cd "$tmp/apt/packages"; apt-get download linux-gaokun3 "$image" "$modules" firmware-gaokun3 gaokun3-support)
for pkg in "$tmp"/apt/packages/*.deb; do dpkg-deb -f "$pkg" Package Version Architecture; done
for suite in apt-ubuntu-26.04 apt-debian-forky; do
    printf 'deb [arch=arm64 signed-by=%s] %s/%s/ ./\n' "$tmp/key.gpg" "$base" "$suite" > "$tmp/apt/overlay.list"
    cat "$tmp/apt/sources.list" "$tmp/apt/overlay.list" > "$tmp/apt/combined.list"
    opts=(-o Dir::Etc::sourcelist="$tmp/apt/combined.list")
    apt-get "${opts[@]}" update
    meta="$(apt-cache "${opts[@]}" show gaokun3-userspace)"
    grep -F "Version:" <<< "$meta"
    if [[ "$suite" == apt-ubuntu-* ]]; then
        grep -F '+ubuntu' <<< "$meta"
    else
        grep -F '+debian' <<< "$meta"
    fi
    mkdir "$tmp/apt/packages/$suite"
    (cd "$tmp/apt/packages/$suite"; apt-get "${opts[@]}" download gaokun3-userspace gaokun3-sensors-config libssc2 libfprint-2-2 libspa-0.2-libcamera)
done
unset APT_CONFIG
echo 'PASS: APT HTTPS metadata and package download'

# Pacman: use an independent trusted keyring and database, download only.
mkdir -p "$tmp/arch/root" "$tmp/arch/db" "$tmp/arch/cache"
install -d -m 700 "$tmp/arch/gpg"
pacman-key --gpgdir "$tmp/arch/gpg" --init
pacman-key --gpgdir "$tmp/arch/gpg" --add "$tmp/key.asc"
pacman-key --gpgdir "$tmp/arch/gpg" --lsign-key "$fingerprint"
cat > "$tmp/pacman.conf" <<EOF
[options]
Architecture = aarch64
SigLevel = Required TrustedOnly
[gaokun3]
Server = $base/arch/
EOF
pac=(pacman --config "$tmp/pacman.conf" --root "$tmp/arch/root" --dbpath "$tmp/arch/db" --cachedir "$tmp/arch/cache" --gpgdir "$tmp/arch/gpg" --logfile "$tmp/arch/pacman.log" --noconfirm)
"${pac[@]}" -Sy
"${pac[@]}" -Sl gaokun3
runtime="$("${pac[@]}" -Slq gaokun3 | grep '^linux-gaokun3-runtime-')"
[[ -n "$runtime" && "$runtime" != *$'\n'* ]]
"${pac[@]}" -Swdd linux-gaokun3 "$runtime" linux-firmware-gaokun3 gaokun3-support gaokun3-userspace gaokun3-sensors-config libssc libfprint pipewire-libcamera
for pkg in "$tmp"/arch/cache/*.pkg.tar.zst; do
    # repo-add can embed signatures in the database; independently check the sidecar too.
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 "$base/arch/$(basename "$pkg").sig" -o "$pkg.sig"
    gpg --batch --homedir "$tmp/arch/gpg" --verify "$pkg.sig" "$pkg"
done
echo 'PASS: Pacman HTTPS metadata and signed package download'

# DNF5: verify signed metadata, download ARM64 packages, check RPM signatures.
mkdir -p "$tmp/rpm/root" "$tmp/rpm/repos" "$tmp/rpm/packages" "$tmp/rpm/db"
# Verify the exact public bytes before asking DNF5 to refresh metadata.
for file in repomd.xml repomd.xml.asc; do
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 \
        -D "$tmp/rpm/$file.headers" "$base/rpm/repodata/$file" -o "$tmp/rpm/$file"
    grep -Ei '^(age|cache-control|date|etag|last-modified|x-cache):' "$tmp/rpm/$file.headers" || :
done
sha256sum "$tmp/rpm/repomd.xml" "$tmp/rpm/repomd.xml.asc"
gpgv --keyring "$tmp/key.gpg" "$tmp/rpm/repomd.xml.asc" "$tmp/rpm/repomd.xml"
printf '[main]\n' > "$tmp/dnf.conf"
cat > "$tmp/rpm/repos/gaokun3.repo" <<EOF
[gaokun3]
name=Gaokun3
baseurl=$base/rpm/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file://$tmp/key.asc
skip_if_unavailable=0
EOF
# Fedora is the target distro. Use its native DNF5/librepo and RPM stack.
docker run --rm -i -v "$tmp:$tmp" -e "CHECK_ROOT=$tmp" registry.fedoraproject.org/fedora:45 /bin/bash -s <<'FEDORA'
set -euo pipefail
export LC_ALL=C
tmp="$CHECK_ROOT"
dnf=(dnf5 -y --forcearch=aarch64 --releasever=45 --installroot="$tmp/rpm/root" --config="$tmp/dnf.conf" --setopt=reposdir="$tmp/rpm/repos")
if ! "${dnf[@]}" makecache --refresh; then
    find "$tmp/rpm/root/var/log" -type f -name '*.log' -exec tail -n 40 {} \;
    exit 1
fi
packages=(kernel-gaokun3 kernel-gaokun3-core kernel-gaokun3-modules gaokun3-firmware gaokun3-support
          gaokun3-userspace gaokun3-sensors-config libssc libfprint pipewire-plugin-libcamera pd-mapper)
"${dnf[@]}" repoquery "${packages[@]}"
"${dnf[@]}" download --destdir="$tmp/rpm/packages" "${packages[@]}"
rpm --dbpath "$tmp/rpm/db" --import "$tmp/key.asc"
rpmkeys --dbpath "$tmp/rpm/db" --checksig "$tmp"/rpm/packages/*.rpm
rpm --dbpath "$tmp/rpm/db" -qp --requires "$tmp"/rpm/packages/gaokun3-userspace-*.rpm | tee "$tmp/rpm/requires"
grep -Fx pd-mapper "$tmp/rpm/requires"
rpm --dbpath "$tmp/rpm/db" -qpl "$tmp"/rpm/packages/pd-mapper-*.rpm | grep -Fx /usr/bin/pd-mapper
FEDORA
echo 'PASS: DNF5 HTTPS metadata and signed package download'

echo 'PASS: all published repository clients'
