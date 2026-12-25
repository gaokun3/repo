# Gaokun3 软件源

[English](README.md) · **简体中文**

面向华为 MateBook E Go（Gaokun3）的 [ARM64 签名软件源](https://gaokun3.github.io/repo/)。软件包来自 [gaokun3/packages](https://github.com/gaokun3/packages/releases)，覆盖内核、模块、可选头文件、固件、板级支持、可选 EL2/KVM 引导（`gaokun3-el2`）、可选 Visor 图形引导器（`gaokun3-visor`）、可选 Plymouth 开关机动画（`gaokun3-plymouth-theme`）、定制用户态和传感器配置。`gaokun3-userspace` 元包会安装对应的相机、指纹（Goodix GDIX5125 与 FocalTech FTE7001）、传感器、VA-API 组件及 `gaokun3-sensors-config`。

**生产签名公钥指纹（OpenPGP）** `F7C52EBFB956CDAADB3F7085CAFB663D5BE520B5`

## 已使用原生包管理的镜像

新版 [build](https://github.com/gaokun3/build/blob/main/README.zh-CN.md) 脚本会预装软件源。先检查系统已有配置，避免重复添加。旧镜像如果直接复制了内核、模块或固件，需先验证迁移方案。

更新前挂载 `/boot/efi`，保留已知可启动的旧内核与配套模块。软件包钩子会生成带版本号的 UKI，并保留 `default @saved`。构建成功后仍需真机验证。

手动配置时，从[软件源](https://gaokun3.github.io/repo/gaokun3.asc)下载 `gaokun3.asc`，在信任该公钥前核对完整指纹。请保持签名检查开启。

```bash
gpg --show-keys --fingerprint gaokun3.asc
```

### Ubuntu / Debian

将已核验的公钥放在 `/usr/share/keyrings/gaokun3.asc`。`/etc/apt/sources.list.d/gaokun3.list` 需要两行。第一行提供共享平台包和传感器配置，第二行只启用对应发行版的用户态索引。下面以 Ubuntu 26.04 为例。Debian 14 请把第二行中的 `apt-ubuntu-26.04` 换为 `apt-debian-forky`。不要同时启用两个用户态索引。

```text
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt/ ./
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt-ubuntu-26.04/ ./
```

把下列优先级写入 `/etc/apt/preferences.d/gaokun3`，核对候选版本后安装。编译外部模块时可另装 `linux-headers-gaokun3`。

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

将核验后的 ASCII 公钥安装到 `/etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3`。创建 `/etc/yum.repos.d/gaokun3.repo`。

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

执行 `sudo dnf install --refresh kernel-gaokun3 gaokun3-userspace`。首次导入密钥时请核对指纹。

### Arch Linux ARM

预装源的镜像在首次启动时由 `gaokun3-pacman-init.service` 初始化本机密钥环。手动配置时，执行 `sudo pacman-key --add gaokun3.asc`，再用 `sudo pacman-key --lsign-key FINGERPRINT` 对已核验的指纹进行本地签名。将 `FINGERPRINT` 换成完整指纹。在 `/etc/pacman.conf` 的 `[core]` 前加入项目源，让同名包优先使用项目版本。

```ini
[gaokun3]
SigLevel = Required TrustedOnly
Server = https://gaokun3.github.io/repo/arch/
```

执行 `sudo pacman -Syu linux-gaokun3 gaokun3-userspace` 完整升级系统，避免局部升级。

### 可选 EL2 / KVM 引导（`gaokun3-el2`）

默认镜像以 EL1 启动。如需在保留原 EL1 启动项的同时启用 KVM 虚拟化，可按需安装 `gaokun3-el2`（Ubuntu / Debian 执行 `sudo apt install gaokun3-el2`，Fedora 执行 `sudo dnf install --refresh gaokun3-el2`，Arch ARM 执行 `sudo pacman -Syu gaokun3-el2`）。该包会自动拉起配套版本内核与 `gaokun3-support`，向 `/boot/efi` 部署 `slbounce`、`qebspil`、`tcblaunch.exe` 和 DSP 固件副本，并新增一个并存的 `[EL2/KVM]` UKI 启动项（`*-el2.efi`），不改动原 EL1 启动项与 `loader.conf`。EL1 UKI 原样读取 `/etc/kernel/cmdline`（保留 `arm64.nopauth`），EL2 UKI 仅自动剥离 `arm64.nopauth` 以启用硬件 PAC。卸载 `gaokun3-el2`（`apt purge` / `dnf remove` / `pacman -R`）会按 `/var/lib/gaokun3/el2/ledger.json` 账本零残留清理所有新增文件并回到纯 EL1。EL2 模式下无 QHEE，三大 DSP 由 UEFI 预启动（`qcom,broken-reset`），若运行期 DSP 崩溃需整机重启恢复。

### 可选 Visor 图形引导器（`gaokun3-visor`）

默认镜像使用 `systemd-boot`。如需带触控与华为 Logo 无缝过渡的图形引导菜单，可按需安装 `gaokun3-visor`（Ubuntu / Debian 执行 `sudo apt install gaokun3-visor`，Fedora 执行 `sudo dnf install --refresh gaokun3-visor`，Arch ARM 执行 `sudo pacman -Syu gaokun3-visor`）。该包将适配 Gaokun3 的 [Visor BootManager](https://github.com/gaokun3/Visor-BootManager) 部署到 `/boot/efi/EFI/visor`，备份原引导文件后替换 `\EFI\BOOT\BOOTAA64.EFI`，完整保留 `\EFI\systemd\systemd-bootaa64.efi` 与 `\loader\loader.conf`；若同时安装了 `gaokun3-el2`，无论先后顺序都会自动同步 `\EFI\visor\drivers\` 中的 EL2 驱动。可直接编辑 `/boot/efi/EFI/visor/boot.conf` 自定义外观与倒计时；卸载时先原子切回 `systemd-boot` 再按账本清理（`apt remove` 保留用户修改过的 `boot.conf`，`apt purge` / `dnf remove` / `pacman -R` 彻底清除受管文件并回到初始 `systemd-boot` 状态）。

### 可选 Plymouth 开关机动画（`gaokun3-plymouth-theme`）

如需横竖屏开关机动画主题，可按需安装 `gaokun3-plymouth-theme`（Ubuntu / Debian 执行 `sudo apt install gaokun3-plymouth-theme`，Fedora 执行 `sudo dnf install --refresh gaokun3-plymouth-theme`，Arch ARM 执行 `sudo pacman -Syu gaokun3-plymouth-theme`）。该包仅安装主题文件，不改动本机配置；启用时在 `/etc/plymouth/plymouthd.conf` 的 `[Daemon]` 段设置 `Theme=gaokun3`，在 `/etc/kernel/cmdline` 末尾追加 `splash`，并在挂载 `/boot/efi` 后执行 `sudo gaokun3-uki rebuild`。

## 旧版镜像

先备份，在副本上验证。对照上面的配置检查 `apt-mark showhold`、Fedora 的 `excludepkgs` 和 Arch 的 `IgnorePkg`。只移除已确认来自旧构建器的项目包锁定，保留个人限制和 Fedora 的通用内核排除项。APT 优先级 990 不会强制降级。安装前检查事务计划，若要替换所需的定制包或移除正在运行的内核，请停止操作。手工复制文件的旧系统需另行验证迁移。

## 维护和部署

[releases.env](releases.env) 固定平台包发布清单、四个用户态归档、三份传感器包的标签和 SHA256，以及 [userspace.json](https://github.com/gaokun3/packages/blob/main/userspace.json) 的提交和 SHA256。依赖有变化时要提升元包版本。构建器核对哈希与配方中的包名，为各发行版生成原生元包，仅对 RPM 暂存副本签名。旧版资产保留在 Releases，Git 中不存放软件包。

在 Linux 上安装 apt-utils、rpm、createrepo-c、pacman-package-manager、makepkg、fakeroot、zstd、libarchive-tools、Python、curl 和 GnuPG。将 `GPGKEY` 设为签名密钥指纹，使用新的输出目录运行 `./build.sh`。注意控制站点大小，Pages 已发布站点上限为 1 GB，带宽软限制为每月 100 GB。

### 初始设置

在 Settings → Pages 中选择 GitHub Actions。在 Settings → Environments → github-pages 中仅允许 `main` 分支部署，排除标签。签名密钥和指纹变量保存在该环境中。推送验证任务只使用临时密钥，不读取生产环境。

首次配置时在可信终端创建并安全备份专用密钥。以下示例会生成无口令的 CI 密钥。仅在初始部署或计划轮换时操作，使用完整指纹替换 `FINGERPRINT`。私钥不得提交到 Git 或粘贴到聊天中。

```bash
gpg --batch --pinentry-mode loopback --passphrase '' \
  --quick-generate-key 'Gaokun3 package repository' rsa3072 sign 2y
gpg --list-secret-keys --keyid-format long
gpg --armor --export-secret-keys FINGERPRINT | gh secret set REPO_SIGNING_KEY --env github-pages -R gaokun3/repo
gh variable set REPO_SIGNING_FINGERPRINT --env github-pages --body FINGERPRINT -R gaokun3/repo
```

### 验证和发布

1. `main` 上匹配工作流路径的推送使用临时密钥构建和验证三种包管理器的候选索引。`check.sh` 另行通过 HTTPS 检查线上站点。部署前，此时访问的是旧版。推送不会部署。
2. 确认需要发布时，在 `main` 手动运行 [Publish package repository](.github/workflows/publish.yml) 并开启 `publish`。只使用专用生产密钥。
3. Pages 部署完成后，关闭 `publish` 再运行一次。对照 `releases.env` 核查两组 APT 索引、Fedora DNF5 和 Pacman 日志。线上检查覆盖公钥、元数据和软件包下载。安装、升级与回退在一次性镜像中另行验证。
