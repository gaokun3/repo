# Gaokun3 package repository

**English** · [简体中文](README.zh-CN.md)

[Signed ARM64 packages](https://gaokun3.github.io/repo/) for Huawei MateBook E Go (Gaokun3). This site distributes the kernel, modules, optional headers, firmware, board support, optional EL2/KVM boot (`gaokun3-el2`), optional Visor graphical boot manager (`gaokun3-visor`), optional Plymouth splash theme (`gaokun3-plymouth-theme`), patched userspace and sensor configuration from [gaokun3/packages](https://github.com/gaokun3/packages/releases). `gaokun3-userspace` pulls in the matching camera, fingerprint (Goodix GDIX5125 and FocalTech FTE7001), sensor and VA-API packages, including `gaokun3-sensors-config`.

**Production signing key fingerprint (OpenPGP):** `F7C52EBFB956CDAADB3F7085CAFB663D5BE520B5`

## Use after deployment and validation

Images from the current [build scripts](https://github.com/gaokun3/build) already configure this source. Check existing settings before adding it manually.

Mount /boot/efi before updating. Keep a known-good previous kernel and its modules. Package hooks generate versioned UKIs and preserve `default @saved`. This repository is not an automatic migration tool for older unmanaged images. A successful build is not proof of physical hardware functionality.

For manual setup, download [gaokun3.asc](https://gaokun3.github.io/repo/gaokun3.asc) and verify its full fingerprint against the maintainer's published fingerprint. Do not bypass signature verification. Confirm that the installed kernel, modules, firmware and support files are package-managed before enabling updates. Older images with manually copied files require separate migration testing.

```bash
gpg --show-keys --fingerprint gaokun3.asc
```

### Ubuntu / Debian

Install the verified key at `/usr/share/keyrings/gaokun3.asc`. Use two entries in `/etc/apt/sources.list.d/gaokun3.list`. The first serves shared platform packages and sensor configuration. The second selects userspace for Ubuntu 26.04 in this example. For Debian 14 replace `apt-ubuntu-26.04` with `apt-debian-forky`. Never enable both userspace indexes.

```text
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt/ ./
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt-ubuntu-26.04/ ./
```

Use the following priorities in `/etc/apt/preferences.d/gaokun3`. Review the selected candidates before installing. Add `linux-headers-gaokun3` only for external modules.

```text
Package: hexagonrpcd libssc2 libfprint-2-2 libspa-0.2-libcamera iio-sensor-proxy libcamera-gaokun qcom-va-driver
Pin: release o=Gaokun3
Pin-Priority: 990
```

```bash
sudo apt update
apt-cache policy gaokun3-userspace libfprint-2-2
sudo apt install linux-gaokun3 gaokun3-userspace
```

### Fedora

Install the verified ASCII public key in `/etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3`. Add `/etc/yum.repos.d/gaokun3.repo`:

```ini
[gaokun3]
name=Gaokun3
baseurl=https://gaokun3.github.io/repo/rpm/
enabled=1
priority=5
skip_if_unavailable=False
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3
```

Run `sudo dnf install --refresh kernel-gaokun3 gaokun3-userspace` on a package-managed Gaokun3 image.

### Arch Linux ARM

On preconfigured images, `gaokun3-pacman-init.service` initializes the device keyring at first boot. For manual setup, import the verified public key with `sudo pacman-key --add gaokun3.asc` and locally sign its verified fingerprint with `sudo pacman-key --lsign-key FINGERPRINT`. Place the following section before `[core]` in `/etc/pacman.conf` so that project packages take priority.

```ini
[gaokun3]
SigLevel = Required TrustedOnly
Server = https://gaokun3.github.io/repo/arch/
```

Run `sudo pacman -Syu linux-gaokun3 gaokun3-userspace` on a package-managed image. Avoid partial upgrades.

### Optional EL2 / KVM boot (`gaokun3-el2`)

Default images boot in EL1. To enable KVM virtualization alongside the existing EL1 boot entry, install the optional `gaokun3-el2` package (`sudo apt install gaokun3-el2` on Ubuntu/Debian, `sudo dnf install --refresh gaokun3-el2` on Fedora, or `sudo pacman -Syu gaokun3-el2` on Arch ARM). It pulls in the matching kernel and `gaokun3-support`, deploys `slbounce`, `qebspil`, `tcblaunch.exe` and DSP firmware copies into `/boot/efi`, and adds a side-by-side `[EL2/KVM]` UKI entry (`*-el2.efi`) while leaving the original EL1 entry and `loader.conf` untouched. The EL1 UKI reads `/etc/kernel/cmdline` verbatim (keeping `arm64.nopauth`), while the EL2 UKI strips only `arm64.nopauth` so hardware PAC stays enabled in EL2. Removing `gaokun3-el2` (`apt purge` / `dnf remove` / `pacman -R`) cleans up every file recorded in `/var/lib/gaokun3/el2/ledger.json` and returns to pure EL1. In EL2 mode without QHEE, DSP subsystems are pre-started by UEFI (`qcom,broken-reset`) and require a reboot if a DSP crashes.

### Optional Visor graphical boot manager (`gaokun3-visor`)

Default images use `systemd-boot`. For a touch-enabled graphical menu with Huawei logo handoff, install the optional `gaokun3-visor` package (`sudo apt install gaokun3-visor` on Ubuntu/Debian, `sudo dnf install --refresh gaokun3-visor` on Fedora, or `sudo pacman -Syu gaokun3-visor` on Arch ARM). It deploys the Gaokun3-adapted [Visor BootManager](https://github.com/gaokun3/Visor-BootManager) into `/boot/efi/EFI/visor`, backs up and activates `\EFI\BOOT\BOOTAA64.EFI` while leaving `\EFI\systemd\systemd-bootaa64.efi` and `\loader\loader.conf` intact, and automatically syncs EL2 UEFI drivers in `\EFI\visor\drivers\` whenever `gaokun3-el2` is also installed (in any order). Customize `/boot/efi/EFI/visor/boot.conf` directly; upgrades and `apt remove` preserve a modified config while restoring `systemd-boot`, and `apt purge` / `dnf remove` / `pacman -R` cleanly removes managed files and returns to `systemd-boot`.

### Optional Plymouth splash theme (`gaokun3-plymouth-theme`)

To install the Gaokun3 boot and shutdown animation assets, install the optional `gaokun3-plymouth-theme` package (`sudo apt install gaokun3-plymouth-theme` on Ubuntu/Debian, `sudo dnf install --refresh gaokun3-plymouth-theme` on Fedora, or `sudo pacman -Syu gaokun3-plymouth-theme` on Arch ARM). The package only installs theme files and leaves local boot configuration untouched; set `Theme=gaokun3` in `/etc/plymouth/plymouthd.conf`, append `splash` to `/etc/kernel/cmdline`, and run `sudo gaokun3-uki rebuild` with `/boot/efi` mounted to activate it.

## Earlier images

Back up first and test on a copy. Compare your settings with the examples above. Check `apt-mark showhold`, Fedora `excludepkgs` and Arch `IgnorePkg` for entries added by the old builder. Remove only confirmed project locks. Keep personal restrictions and the Fedora generic kernel exclusions. Review the package manager transaction before applying it. APT priority 990 does not force downgrades. Stop if a required patched package would be replaced or the running kernel would be removed. Unmanaged installations require separate migration work.

## Maintain

[releases.env](releases.env) pins the platform release manifests, four userspace archives, three sensor packages and the commit and SHA256 of [userspace.json](https://github.com/gaokun3/packages/blob/main/userspace.json). Increment the metapackage version when changing dependencies. The builder verifies the selected inputs, checks package names against the recipe and generates a native metapackage per distribution. The existing Release binaries are reused; staged RPM copies receive a repository signature. Old versions remain available in Releases. No binaries are stored in Git. On Linux, install apt-utils, rpm, createrepo-c, pacman-package-manager, makepkg, fakeroot, zstd, libarchive-tools, Python, curl and GnuPG; set `GPGKEY` to the signing key fingerprint and run `./build.sh` with a fresh output directory.

Changes to the listed inputs on main build and verify candidate indexes for all three package managers with a disposable test key. The separate check.sh step tests the live site over HTTPS with both APT index pairs, Fedora DNF5 and Pacman. A pre-deploy check sees the previous site. Pushes never deploy. To publish, configure a dedicated persistent signing key and run **Publish package repository** from Actions with **publish** enabled. Do not publish a test key.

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
