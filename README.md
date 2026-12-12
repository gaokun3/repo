# Gaokun3 package repository

**English** · [简体中文](README.zh-CN.md)

[Static ARM64 platform package repositories](https://gaokun3.github.io/repo/) for Huawei MateBook E Go (Gaokun3), built from pinned [gaokun3/packages releases](https://github.com/gaokun3/packages/releases). Ubuntu and Debian share the platform DEBs; Fedora uses RPM; Arch Linux ARM uses Pacman. The platform repository supplies kernel, modules, optional headers, firmware and support. Distro-specific userspace and sensor configuration remain in their original releases until validated separately.

**Production signing key fingerprint (OpenPGP):** `F7C52EBFB956CDAADB3F7085CAFB663D5BE520B5`

## Use on package-managed images

Images from the current [build scripts](https://github.com/gaokun3/build) already configure this source. Check existing settings before adding it manually.

Mount /boot/efi before updating. Keep a known-good previous kernel and its modules. Package hooks generate versioned UKIs and preserve `default @saved`. This repository is not an automatic migration tool for older unmanaged images. A successful build is not proof of physical hardware functionality.

For manual setup, download [gaokun3.asc](https://gaokun3.github.io/repo/gaokun3.asc) and verify its full fingerprint against the maintainer's published fingerprint. Do not bypass signature verification. Confirm that the installed kernel, modules, firmware and support files are package-managed before enabling updates. Older images with manually copied files require separate migration testing.

```bash
gpg --show-keys --fingerprint gaokun3.asc
```

### Ubuntu / Debian

Install the verified ASCII public key in `/usr/share/keyrings/gaokun3.asc`. Add this line to `/etc/apt/sources.list.d/gaokun3.list`:

```
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt/ ./
```

Run `sudo apt update` and `sudo apt install linux-gaokun3`. Headers remain optional (`linux-headers-gaokun3`).

### Fedora

Install the verified ASCII public key in `/etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3`. Add `/etc/yum.repos.d/gaokun3.repo`:

```ini
[gaokun3]
name=Gaokun3 platform packages
baseurl=https://gaokun3.github.io/repo/rpm/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3
```

Run `sudo dnf upgrade --refresh kernel-gaokun3` on a package-managed Gaokun3 image.

### Arch Linux ARM

On preconfigured images, `gaokun3-pacman-init.service` initializes the device keyring at first boot. For manual setup, import the verified public key with `sudo pacman-key --add gaokun3.asc` and locally sign its verified fingerprint with `sudo pacman-key --lsign-key FINGERPRINT`. Add to `/etc/pacman.conf`:

```ini
[gaokun3]
SigLevel = Required TrustedOnly
Server = https://gaokun3.github.io/repo/arch/
```

Run `sudo pacman -Syu` on a package-managed image. Avoid partial upgrades.

## Maintain

Edit `releases.env` to select the component release and its manifest SHA256. The existing Release binaries are reused; staged RPM copies receive a repository signature. Old versions remain available in Releases. No binaries are stored in Git. On Linux, install apt-utils, rpm, createrepo-c, pacman-package-manager, makepkg, libarchive-tools, Python, curl and GnuPG; set `GPGKEY` to the signing key fingerprint and run `./build.sh` with a fresh output directory.

Changes to the listed inputs on main build and verify all three candidate repositories with a disposable test key. The separate check.sh step tests the live site over HTTPS with APT, Fedora DNF5 and Pacman. A pre-deploy check sees the previous site. Pushes never deploy. To publish, configure a dedicated persistent signing key and run **Publish package repository** from Actions with **publish** enabled. Do not publish a test key.

### One-time setup

Enable Settings → Pages → GitHub Actions. Under Settings → Environments → github-pages, allow deployments only from the `main` branch (no tags). Store the signing secret and fingerprint variable in that environment, not at repository scope. The push verification job uses a disposable key and cannot read the production environment. For initial setup or planned rotation only, use a trusted local terminal and securely back up the dedicated CI key. The example generates an unprotected key. Never commit or paste the private key into chat.

```bash
gpg --batch --pinentry-mode loopback --passphrase '' \
  --quick-generate-key 'Gaokun3 package repository' rsa3072 sign 2y
gpg --list-secret-keys --keyid-format long
# Replace FINGERPRINT with the full fingerprint displayed by GnuPG.
gpg --armor --export-secret-keys FINGERPRINT | gh secret set REPO_SIGNING_KEY --env github-pages -R gaokun3/repo
gh variable set REPO_SIGNING_FINGERPRINT --env github-pages --body FINGERPRINT -R gaokun3/repo
```

Keep the active package set small (Pages published-site limit 1 GB, soft bandwidth limit 100 GB/month).

## Verify a deployment

After Pages deployment, run **Publish package repository** on main with **publish** disabled. Check the client logs against releases.env. The live check verifies the public key, metadata and package downloads. Test installation, upgrades and rollback separately on disposable package-managed images.
