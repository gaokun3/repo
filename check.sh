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
mkdir -p "$tmp/apt/lists/partial" "$tmp/apt/archives/partial" "$tmp/apt/packages"
touch "$tmp/apt/status"
printf 'deb [arch=arm64 signed-by=%s] %s/apt/ ./\n' "$tmp/key.gpg" "$base" > "$tmp/apt/sources.list"
cat > "$tmp/apt.conf" <<EOF
Dir::Etc::parts "-";
Dir::Etc::main "/dev/null";
Dir::Etc::sourcelist "$tmp/apt/sources.list";
Dir::Etc::sourceparts "-";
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
(cd "$tmp/apt/packages"; apt-get download linux-gaokun3 "$image" firmware-gaokun3 gaokun3-support)
for pkg in "$tmp"/apt/packages/*.deb; do dpkg-deb -f "$pkg" Package Version Architecture; done
unset APT_CONFIG
echo 'PASS: APT HTTPS metadata and package download'

# DNF5: verify signed metadata, download ARM64 packages, check RPM signatures.
mkdir -p "$tmp/rpm/root" "$tmp/rpm/repos" "$tmp/rpm/packages" "$tmp/rpm/db"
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
dnf=(dnf5 -y --forcearch=aarch64 --releasever=45 --installroot="$tmp/rpm/root" --config="$tmp/dnf.conf" --setopt=reposdir="$tmp/rpm/repos")
"${dnf[@]}" makecache --refresh
"${dnf[@]}" repoquery kernel-gaokun3 kernel-gaokun3-core gaokun3-firmware gaokun3-support
"${dnf[@]}" download --destdir="$tmp/rpm/packages" kernel-gaokun3 kernel-gaokun3-core gaokun3-firmware gaokun3-support
rpm --dbpath "$tmp/rpm/db" --import "$tmp/key.asc"
rpmkeys --dbpath "$tmp/rpm/db" --checksig "$tmp"/rpm/packages/*.rpm
echo 'PASS: DNF5 HTTPS metadata and signed package download'

# Pacman: use an independent trusted keyring and database, download only.
mkdir -p "$tmp/arch/root" "$tmp/arch/db" "$tmp/arch/cache"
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
"${pac[@]}" -Swdd linux-gaokun3 "$runtime" linux-firmware-gaokun3 gaokun3-support
for pkg in "$tmp"/arch/cache/*.pkg.tar.zst; do
    test -s "$pkg.sig"
    gpg --batch --homedir "$tmp/arch/gpg" --verify "$pkg.sig" "$pkg"
done
echo 'PASS: Pacman HTTPS metadata and signed package download'
echo 'PASS: all published repository clients'
