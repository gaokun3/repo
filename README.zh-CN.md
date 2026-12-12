# Gaokun3 软件源

[English](README.md) · **简体中文**

面向华为 MateBook E Go（Gaokun3）的 [ARM64 平台软件源](https://gaokun3.github.io/repo/)。软件包来自固定版本的 [gaokun3/packages Releases](https://github.com/gaokun3/packages/releases)。Ubuntu 和 Debian 共享平台 DEB，Fedora 使用 RPM，Arch Linux ARM 使用 Pacman。

当前提供内核、模块、可选头文件、固件和板级支持包。各发行版专用的用户态包及传感器配置仍通过独立 Release 提供。

**生产签名公钥指纹（OpenPGP）** `F7C52EBFB956CDAADB3F7085CAFB663D5BE520B5`

## 已使用原生包管理的镜像

新版 [build](https://github.com/gaokun3/build/blob/main/README.zh-CN.md) 脚本会预装软件源。先检查系统已有配置，避免重复添加。旧镜像如果直接复制了内核、模块或固件，需先验证迁移方案。

更新前挂载 `/boot/efi`，保留已知可启动的旧内核与配套模块。软件包钩子会生成带版本号的 UKI，并保留 `default @saved`。构建成功后仍需真机验证。

手动配置时，从[软件源](https://gaokun3.github.io/repo/gaokun3.asc)下载 `gaokun3.asc`，在信任该公钥前核对完整指纹。请保持签名检查开启。

```bash
gpg --show-keys --fingerprint gaokun3.asc
```

### Ubuntu / Debian

将核验后的 ASCII 公钥安装到 `/usr/share/keyrings/gaokun3.asc`。在 `/etc/apt/sources.list.d/gaokun3.list` 中写入以下内容。

```text
deb [arch=arm64 signed-by=/usr/share/keyrings/gaokun3.asc] https://gaokun3.github.io/repo/apt/ ./
```

执行 `sudo apt update` 和 `sudo apt install linux-gaokun3`。如需编译外部模块，可另装 `linux-headers-gaokun3`。

### Fedora

将核验后的 ASCII 公钥安装到 `/etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3`。创建 `/etc/yum.repos.d/gaokun3.repo`。

```ini
[gaokun3]
name=Gaokun3 platform packages
baseurl=https://gaokun3.github.io/repo/rpm/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-gaokun3
```

执行 `sudo dnf upgrade --refresh kernel-gaokun3`。首次导入密钥时请核对指纹。

### Arch Linux ARM

预装源的镜像在首次启动时由 `gaokun3-pacman-init.service` 初始化本机密钥环。手动配置时，执行 `sudo pacman-key --add gaokun3.asc`，再用 `sudo pacman-key --lsign-key FINGERPRINT` 对已核验的指纹进行本地签名。将 `FINGERPRINT` 换成完整指纹。在 `/etc/pacman.conf` 中加入以下内容。

```ini
[gaokun3]
SigLevel = Required TrustedOnly
Server = https://gaokun3.github.io/repo/arch/
```

执行 `sudo pacman -Syu` 完整升级系统，避免局部升级。

## 维护和部署

修改 [releases.env](releases.env) 选择各组件的发布标签并固定其 `manifest.json` 的 SHA256。构建器复用已发布的二进制文件，仅为 RPM 暂存副本签名。旧版本仍保留在 Releases，Git 中不存放这些软件包。

在 Linux 上安装 apt-utils、rpm、createrepo-c、pacman-package-manager、makepkg、libarchive-tools、Python、curl 和 GnuPG。将 `GPGKEY` 设为签名密钥指纹，使用新的输出目录运行 `./build.sh`。注意控制站点大小，Pages 已发布站点上限为 1 GB，带宽软限制为每月 100 GB。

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

1. `main` 上匹配工作流路径的推送使用临时密钥构建和验证三个候选软件源。`check.sh` 另行通过 HTTPS 检查线上站点。部署前，此时访问的是旧版。推送不会部署。
2. 确认需要发布时，在 `main` 手动运行 [Publish package repository](.github/workflows/publish.yml) 并开启 `publish`。只使用专用生产密钥。
3. Pages 部署完成后，关闭 `publish` 再运行一次。对照 `releases.env` 核查 APT、Fedora DNF5 和 Pacman 日志。线上检查覆盖公钥、元数据和软件包下载。安装、升级与回退在一次性镜像中另行验证。
