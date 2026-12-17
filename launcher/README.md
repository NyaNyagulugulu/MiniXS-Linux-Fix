# MiniXS Hub · Linux x86_64

MiniXS Hub 是本仓库的图形启动器：集中管理游戏路径与启动参数、BT 下载、运行日志和存档备份/恢复。正式发行版以单文件 AppImage 提供；仓库根目录的 [README](../README.md) 介绍命令行启动、诊断与存档工具。

[下载最新版 AppImage](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage) · [下载 SHA-256 校验文件](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage.sha256) · [全部发行版](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases)

## 安装与启动

下载 AppImage 和 `.sha256` 到同一目录后执行：

```bash
sha256sum -c MiniXS-Hub-x86_64.AppImage.sha256
chmod +x MiniXS-Hub-x86_64.AppImage
./MiniXS-Hub-x86_64.AppImage
```

FUSE 可用时也可以直接双击。系统没有 FUSE 时使用 AppImage 的解包运行模式：

```bash
./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run
```

`--check` 只检查运行环境，不启动图形界面或游戏：

```bash
./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run --check
```

它检查启动器的动态库依赖及内置 aria2；内置 MiniXS 运行时的一体包还会校验运行时清单。

## 运行要求

| 项目 | 要求 |
| --- | --- |
| 平台 | 现代 x86_64 Linux 桌面；官方 CI 在 Ubuntu 24.04 上打包，不保证旧发行版兼容 |
| 图形依赖 | GTK 3、WebKitGTK 4.1 |
| 引导与脚本 | Python 3、Bash、curl；使用 `start.sh` 时需要，Python 3 也用于校验本地 `.torrent` 元数据 |
| 辅助命令 | procps、util-linux、xdg-utils，用于进程检查、目录检测和打开日志目录 |
| 官方发行包 | 从 v0.1.2 起内置 aria2 与 BT 种子，无需另装 aria2 或手动导入种子 |
| 需自备 | MiniXS、游戏主程序、Wine、显卡驱动；一体包才自带 MiniXS 运行时，任何包都不含游戏主程序或 Wine |

Ubuntu 上可安装常用依赖：

```bash
sudo apt install libwebkit2gtk-4.1-0 python3 curl xdg-utils procps util-linux
```

## 通过 `start.sh` 启动

克隆本仓库或解压源码后，在仓库根目录运行：

```bash
bash start.sh
bash start.sh --check  # 仅检查运行环境
```

`start.sh` 按当前检出版本的 `launcher/tauri.conf.json` 查找对应 GitHub Release：

- 首次运行会下载该版本的 `.sha256` 与 AppImage，核对摘要后保存到 `${XDG_CACHE_HOME:-~/.cache}/minixs-hub/v<版本>/`，之后优先复用缓存；校验失败会拒绝启动。
- 摘要已缓存时，也可把同名公开发行包放在 `start.sh` 旁离线使用；成功与否同样以 SHA-256 校验为准。
- 额外参数会转交给 AppImage，例如 `./start.sh --check`。

下载页的 `latest` 链接始终跟随最新正式版。不要将本地改造包与官方校验信息混用。

## 功能

### 游戏库

选择自己安装的游戏主程序、MiniXS 可执行文件和 Wine，并设置帧率、帧生成、管线模式和显存预算后启动。日志通过主页右上方的日志按钮打开。

- `GAME_EXE`、`MINIXS_EXE`、`WINE_BIN` 可作为首次启动的路径默认值，已有的 `config.json` 会覆盖这些默认值。
- `WINEPREFIX` 始终从环境变量读取（未设置时为 `~/.wine`）；请让启动器使用与游戏及存档相同的 Wine 前缀。
- 游戏启动后使用与命令行脚本相同的 `run.sh` 参数；`patched` 按需模式需要先构建带 `patches/on-demand.patch` 的 MiniXS。
- 启动器不保证解决 NVIDIA Xid 109，首次管线预热仍可能需要数分钟。

### 下载管理

从 v0.1.2 起，官方发行包内置 BT 下载引擎与种子，无需再选择或导入种子。

1. 在有权下载和分享的前提下，选择空间充足的空目录。
2. 点击「开始下载」。下载期间可能上传分片并向节点公开 IP；完成下载后停止做种。
3. 需要中断时先点击暂停，再退出程序；重新打开后选择同一目录即可续传。

- 每个目录只放一个未完成任务；不要手工删除 `.minixs-hub-partial` 或 aria2 控制文件。
- 目标目录已有数据时不会覆盖；文件大小相符只用于显示匹配数量，不代表哈希校验通过。
- 自动续传只在使用同一目录且控制文件匹配时进行；需要继续下载时保留控制文件。

### 启动设置

启动界面可选择帧率（30/40/60/90/120/144）、帧生成（`off`/`2x`/`3x`/`4x`）、帧生成器（`dlss`/`mvfg`/`fsr`）、管线模式（`default`/`async`/`patched`）以及 `1024–65536` MiB 的显存预算。

- 标准模式可能长时间预热，不能只凭菜单帧率判断管线已就绪。
- 异步模式使用 8 ms 等待预算，可能短暂缺少绘制。
- 按需模式需要自行构建带 `patches/on-demand.patch` 的 MiniXS；使用内置引擎的一体包会禁用该模式。
- 实际帧生成倍率以日志为准。

### 存档管理

仅支持从 `WINEPREFIX`（未设置时为 `~/.wine`）扫描出的唯一目录：

```text
drive_c/users/*/AppData/Local/victory/data/*/saves
```

如果找到多个或零个候选目录，功能会拒绝操作。使用前先退出游戏和同步程序：

- 备份会复制全部文件并回读校验。
- 恢复会先备份当前存档，再替换整个存档目录。
- 恢复备份只解决目录级回退，不修复游戏剧情逻辑，也不能解除已知的医院循环。
- 不要用这项功能在线修改剧情；离线编辑见仓库根目录 [README](../README.md#存档工具)。

### 配置与日志位置

| 内容 | 路径 |
| --- | --- |
| 配置、存档备份、`launch.log` | `${XDG_CONFIG_HOME:-~/.config}/minixs-hub-local/`（v0.1.2 起的官方发行包及带内置种子的本地构建） |
| 配置、存档备份、`launch.log`（无种子开发构建） | `${XDG_CONFIG_HOME:-~/.config}/minixs-hub/` |
| 游戏运行日志 | `${XDG_STATE_HOME:-~/.local/state}/minixs-linux-fix/` |
| AppImage 缓存（由 `start.sh` 使用） | `${XDG_CACHE_HOME:-~/.cache}/minixs-hub/v<版本>/` |

备份位于配置目录下的 `backups/`。版本按钮打开 GitHub Releases，不会自动安装更新。

## 从源码构建

需要 Rust/Cargo、WebKitGTK 4.1 和 GTK 3 开发包。前端文件已包含在 `ui/`，无需 npm。进入 `launcher/` 执行：

```bash
cargo test --release --locked
cargo build --release --locked
./target/release/minixs-hub
```

开发版下载使用 `PATH` 中的 `aria2c`，默认编译不内嵌种子；此时配置目录为 `minixs-hub/`，需要用户自行导入非私有 v1 `.torrent` 文件。

要为自有内容构建带种子的本地版本，把 `LAUNCHER_TORRENT` 指向 `.torrent` 的绝对路径。构建脚本会用 `metadata.py` 校验种子格式与文件清单，再把种子嵌入可执行文件；该模式配置目录为 `minixs-hub-local/`。种子会明文嵌入本地包，可被提取，切勿公开含私密信息或凭据的版本。

## 打包 AppImage

打包需要：

- `squashfs-tools`、`mksquashfs`；
- `RUNTIME`：已验证的 [AppImage type2-runtime](https://github.com/AppImage/type2-runtime) x86_64 可执行文件路径；
- `ARIA_SOURCE`：与打包 aria2 版本对应的 `aria2_*.orig.tar.*` 和 `aria2_*.debian.tar.*` 所在目录；
- aria2 可执行文件与共享库（默认 `/usr/bin/aria2c`、`/usr/lib/x86_64-linux-gnu/libaria2.so.0`，可用 `ARIA_BIN`、`ARIA_LIB` 覆盖）。

运行 `./package.sh`，产物输出到 `launcher/dist/`。脚本会：

- 打包 `minixs-hub` 与 aria2，并把 libaria2 依赖的 libxml2/ICU 一并放入包内 `usr/lib`，不覆盖系统 WebKit 的依赖；
- 在 `usr/share/src/` 和 `usr/share/licenses/` 附带 aria2 源码、许可与第三方版权说明；
- 生成 AppImage 与同名 `.sha256` 校验文件。

不指定 `LAUNCHER_TORRENT` 时得到不内嵌种子的本地开发包，文件名仍为 `MiniXS-Hub-x86_64.AppImage`；它不应当作正式发行包发布。

### 本地一体包

要将自备并有权使用的 MiniXS 运行时和种子放入同一文件，除上述 `RUNTIME`、`ARIA_SOURCE` 外，再设置以下四项。不要将本地包或种子提交到公开仓库。

```bash
export LAUNCHER_TORRENT=/path/to/authorized.torrent
export ENGINE_SOURCE=/path/to/matching/MiniXS-source
export ENGINE_EXE=/path/to/compiled/MiniXS.exe
export ENGINE_LIBS=/path/to/runtime-directory
./package.sh
```

产物名为 `MiniXS-Hub-All-in-One-x86_64.AppImage`。

- `bundle-engine.sh` 只按允许清单复制 MiniXS 可执行文件、指定图形运行库、许可与源码压缩包，不会打包游戏目录、个人设置或存档；随后为这些文件生成 `engine.sha256` 清单。
- 运行时需使用匹配的 v2.2.1 源码、应用 `patches/queue-limit.patch` 并自备编译产物。
- 首次打开时，`engine-cache.sh` 会把运行时复制到 `${XDG_CACHE_HOME:-~/.cache}/minixs-hub/engines/<清单摘要>/` 并校验，后续启动复用同一缓存。
- 下载页点击开始即启动 BT，可能同时上传分片；已有游戏文件不会自动覆盖。
- 游戏主程序、Wine 与系统 GTK/WebKit 仍需另备。
- `./MiniXS-Hub-All-in-One-x86_64.AppImage --appimage-extract-and-run --check` 会检查包内运行时清单和 aria2。

## 自动发布

在 GitHub Actions 的 **Build and release AppImage → Run workflow** 可手动试打包：只生成 `linux-x86_64` 构建产物，不创建 Release。

正式版用三段式数字标签触发。发布前先同步修改 `launcher/Cargo.toml` 与 `launcher/tauri.conf.json` 中的版本，再提交并推送标签。示例：

```bash
# 示例版本；请替换为本次实际版本，并先确认该版本尚未发布
VERSION=0.1.3

# 修改 launcher/Cargo.toml 与 launcher/tauri.conf.json 中的 version 为 $VERSION
cargo update --offline --manifest-path launcher/Cargo.toml -p minixs-hub
git diff -- launcher/Cargo.lock  # 应只有预期的版本变化

git add launcher/Cargo.toml launcher/Cargo.lock launcher/tauri.conf.json
git commit -m "Release $VERSION"
git push origin main
git tag "v$VERSION"
git push origin "v$VERSION"
```

发布规则：

- 标签必须与两个配置文件中的版本一致；不一致或构建失败不会发布 Release。
- 构建通过后发布 AppImage 和 `.sha256` 文件，不覆盖已有 Release。
- 不要把种子直接提交到仓库；公开工作流仅接受由仓库 Secrets 提供的种子。

### 内置种子的保护

CI 从 `HUB_SEED_1` 至 `HUB_SEED_9` 顺序拼接 Base64 分段（每段 44000 字符，末段可更短），由 `launcher/release_seed.py` 验证固定 SHA-256 和种子元数据；打包后再检查发行包内的 `usr/bin/minixs-hub` 是否包含完整种子。缺失、摘要不符或未内嵌都会阻止发布。

这些检查用于防止误发布，不是保密手段：发行包中的种子和 aria2 都可被提取。不要使用含凭据或私密追踪信息的种子。下载页跟随最新正式版；`start.sh` 校验当前检出版本对应的 Release `.sha256`。首版 v0.1.0 在脚本内保留固定摘要；后续版本的摘要来自同一 GitHub Release，用于检查文件完整性，而非独立签名。

## 已知限制

- Xid 109、`MXS-202` 或长时间 `CardWait` 仍可能发生，启动器不保证根治。
- 存档管理只做目录备份/恢复，不修复任务状态或已知医院循环。
- 不自动安装更新；需要手动下载新版本。
- 仅在 Ubuntu 24.04 x86_64 CI 上打包，旧发行版或非 x86_64 平台未验证。

## 许可

MiniXS Hub 按 [GPL-3.0-or-later](../LICENSE) 发布。AppImage 内 aria2 的源码、版权与 GPL 许可文件，以及 libxml2/ICU 的版权说明位于包的 `usr/share/src/` 和 `usr/share/licenses/`。一体包还会附带 MiniXS 的 `LICENSE`、`NOTICE` 与源码压缩包。
