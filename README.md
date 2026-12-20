# MiniXS Linux Fix

**MiniXS v2.2.1 的 Linux / Wine 非官方实验性工具集**：提供图形启动器 MiniXS Hub、命令行启动脚本、图形管线补丁、GPU 故障诊断，以及离线存档备份与修复工具。

[![最新发行版](https://img.shields.io/github/v/release/NyaNyagulugulu/MiniXS-Linux-Fix?label=release&sort=semver)](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest)
[![许可证](https://img.shields.io/github/license/NyaNyagulugulu/MiniXS-Linux-Fix?label=license)](LICENSE)
![平台](https://img.shields.io/badge/platform-Linux%20x86__64-lightgrey)

> [!WARNING]
> 本项目为非官方社区工具，与 MiniXS 上游无关。**目前没有证据表明 NVIDIA Xid 109 已根治。可缓解方案：将显卡驱动版本降级到 595 系列。** 仓库源码不包含游戏主程序、Wine、存档、签名数据或游戏资源；v0.1.3 起的发行包内置 MiniXS v2.2.1（Queue 64）运行时并附其许可与源码，但不包含游戏主程序或 Wine。请自备合法来源的文件，并只操作自己有权使用的数据。

## 快速开始

| 需求 | 推荐入口 |
| --- | --- |
| 用图形界面下载、设置并启动游戏 | 下载下方 [MiniXS Hub AppImage](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage) |
| 从源码获取与当前检出版本匹配的启动器 | 克隆后运行 `./start.sh` |
| 只使用自己的 MiniXS / Wine 命令行启动 | 使用 [`run.sh`](#命令行启动) |
| 排查卡顿、Xid 109 或修复离线存档 | 查看 [`tools/`](#卡顿与崩溃诊断) 与 [存档工具](#存档工具) |

### 方式一：下载 AppImage（推荐）

- [MiniXS Hub x86_64 AppImage](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage)
- [SHA-256 校验文件](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage.sha256)
- [查看全部发行版](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases)

下载 AppImage 与 `.sha256` 到同一目录后执行：

```bash
sha256sum -c MiniXS-Hub-x86_64.AppImage.sha256
chmod +x MiniXS-Hub-x86_64.AppImage
./MiniXS-Hub-x86_64.AppImage

# FUSE 不可用时：
./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run

# 仅检查桌面库与内置 aria2，不启动图形界面或游戏：
./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run --check
```

正式发行包内置 MiniXS v2.2.1、aria2 和 BT 种子，无需另装 MiniXS 或 aria2，无需手动导入种子，也无需在界面中选择 MiniXS；使用发行包不需要 Rust 或 npm，但仍需自备游戏主程序和 Wine，并安装 GTK 3、WebKitGTK 4.1、Python 3、Bash、curl、procps、util-linux、xdg-utils。官方 CI 在 Ubuntu 24.04 x86_64 上打包，不保证旧发行版兼容。完整运行要求见 [launcher/README.md](launcher/README.md)。

> [!IMPORTANT]
> BT 下载仅限有权获取和分享的内容。传输会向节点公开 IP 并可能上传分片；下载完成后启动器会停止做种。

### 方式二：通过 `start.sh` 引导

适合已经克隆本仓库、希望自动获取与自己当前检出版本匹配的 AppImage 的用户。需要 Bash、Python 3、curl 及上述桌面依赖。

```bash
git clone git@github.com:NyaNyagulugulu/MiniXS-Linux-Fix.git
cd MiniXS-Linux-Fix
./start.sh
```

`start.sh` 会下载当前检出版本对应的发行包并核对 SHA-256，校验失败会拒绝启动；之后复用 `${XDG_CACHE_HOME:-$HOME/.cache}/minixs-hub/v<版本>/` 缓存。传入 `--check` 可只检查运行环境。该脚本启动的是图形启动器，**不会直接进入游戏**。

## 功能与仓库结构

| 模块 | 位置 | 说明 |
| --- | --- | --- |
| 图形启动器 | [`launcher/`](launcher/) | MiniXS Hub：内置 MiniXS 运行时，提供游戏库、BT 下载、启动设置、日志与存档备份/恢复 |
| 引导脚本 | [`start.sh`](start.sh) | 下载并校验当前版本 AppImage，然后启动图形启动器 |
| 命令行启动 | [`run.sh`](run.sh) | 直接调用自备的 MiniXS、游戏与 Wine，不依赖图形界面 |
| Rust 补丁 | [`patches/`](patches/) | 按需管线编译补丁与队列背压阈值补丁 |
| 诊断工具 | [`tools/watch-vram.sh`](tools/watch-vram.sh)、[`tools/diagnose.py`](tools/diagnose.py) | 显存阈值告警与日志摘要 |
| 存档工具 | [`tools/snapshot.py`](tools/snapshot.py)、[`tools/save.cjs`](tools/save.cjs)、[`tools/undo-tourist.cjs`](tools/undo-tourist.cjs) | 校验备份、离线检查与多步骤修复存档副本 |
| 测试 | [`tests/`](tests/)、[`TESTING.md`](TESTING.md) | 无需游戏的冒烟测试与实机复测记录 |

## 图形启动器 MiniXS Hub

完整的安装、缓存、目录结构、构建和发布说明见 [launcher/README.md](launcher/README.md)。主要功能：

- **游戏库**：内置 MiniXS v2.2.1（Queue 64）固定使用；只需选择游戏程序与 Wine，并使用与游戏相同的 Wine 前缀启动。
- **下载管理**：正式发行版无需导入种子，选择空间充足的空目录后即可开始；暂停后再退出，下次选择同一目录续传。
- **启动设置**：默认 60 FPS 基帧率 + DLSS 超分 + 2× 帧生成，帧生成使用 MiniXS 内置 MVFG，不走反复触发 `0x887A0005` 的 NVIDIA DLSS-G/Streamline 路径。
- **存档管理**：对唯一匹配的存档目录做整体备份与恢复，恢复前会自动备份当前目录。它不改变游戏剧情逻辑，也不能保证解决下文的医院循环。
- **日志与版本**：主页右上角日志按钮打开运行日志目录；版本按钮打开 GitHub Releases，不自动安装更新。

## 命令行启动

`run.sh` 直接启动你准备好的 MiniXS、游戏与 Wine。需要 Bash、`flock`、Wine（启用 `Z:` 到 Linux 根目录的映射）及自己的 MiniXS、游戏和图形运行库。请使用与存档一致的 `WINEPREFIX`，并在启动前退出其他实例。脚本不安装驱动，也不覆盖 `settings.ini`。

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `MINIXS_EXE` | 必填 | MiniXS 可执行文件路径 |
| `GAME_EXE` | 必填 | 游戏主程序路径 |
| `WINEPREFIX` | `~/.wine` | Wine 前缀，必须是绝对路径，并指向原存档所在环境 |
| `WINE_BIN` | `wine` | Wine 命令名或绝对路径 |
| `CARD_BUDGET` | `6000` | 显存预算，单位 MiB；不要照搬到显存更小的设备 |
| `FPS` | `30` | 帧率设置 |
| `FG` | `2x` | 帧生成开关，例如 `off`、`2x` |
| `GENERATOR` | `mvfg` | 帧生成器，例如 `mvfg`、`dlss` 或 `fsr` |
| `PIPELINES` | `default` | 管线模式：`default`、`async` 或 `patched` |
| `LARP_LANGUAGE` | `zh-CN` | 游戏语言 |

默认以 Series S、60 FPS、DLSS 超分、MVFG 2× 帧生成、关闭硬件光追、纹理细节降低 2 档、最大纹理尺寸 512 启动。该配置保留帧生成，同时绕开 NVIDIA DLSS-G 在 Wine 下触发的 `0x887A0005`；管线等待保持同步，避免过场加载新着色器时因异步编译而丢失绘制。脚本保留运行时默认监控，不会主动结束进程；通过同一状态目录只允许一份由该脚本启动的实例运行。日志写入 `${XDG_STATE_HOME:-$HOME/.local/state}/minixs-linux-fix/`。

```bash
export MINIXS_EXE='/path/to/MiniXS.exe'
export GAME_EXE='/path/to/title.exe'
export WINEPREFIX="$HOME/.wine"
export WINE_BIN=wine  # 也可填 Wine 的绝对路径
./run.sh --dry-run    # 仅打印命令，不启动；输出含本地路径，不要原样公开
./run.sh
```

| 测试项 | 示例 | 取舍 |
| --- | --- | --- |
| 标准预热 | `./run.sh` | 启动可能等待几分钟，不能仅凭菜单帧率判断已进入游戏 |
| 异步编译 | `PIPELINES=async ./run.sh` | 8 ms 等待预算，可能短暂缺少绘制，不等于取消全部启动预热 |
| 按需编译 | `PIPELINES=patched ./run.sh` | 需要下方源码补丁，首次进入场景可能卡顿 |
| 帧生成 | `FPS=40 FG=2x GENERATOR=dlss ./run.sh` | 实际倍率看日志；本机请求 4× 时 DLSS 实际只启用了 2× |

### 可选 Rust 补丁

`patches/on-demand.patch` 从本地修改导出，仅改 `crates/larp-gpu/src/pipeline/make.rs` 和 `crates/larp-gpu/src/pipeline/manifest.rs`。请只在干净且匹配的上游源码目录中操作，不要对正在开发的工作区强行切换提交。

上游公开仓库 `Androtim/MiniXS` 可能改名、设为私有或暂时不可访问；请使用你信任且提交匹配的干净源码，不要从不明镜像下载后强行套用补丁。以下是假定源码目录已就绪的操作示例：

```bash
patch_file="$PWD/patches/on-demand.patch"
cd /path/to/clean-upstream-minixs
git rev-parse HEAD  # 应为 4265fff914e55765fe94ad411083e1b1c24d7990
git apply --check "$patch_file"
git apply "$patch_file"
# 按上游说明构建，并将 MINIXS_EXE 指向产物。撤销：git apply -R "$patch_file"
```

启用补丁后：`LARP_SKIP_PIPELINE_WARMUP=1` 跳过历史队列但仍加载清单；`LARP_PIPELINE_ON_DEMAND=1` 只预排关键管线，`all` 连关键管线也延迟。这两个选项均不参与缓存标识，未打补丁的上游版本不要依赖它们。

`patches/queue-limit.patch` 修改 `crates/larp-gpu/src/host.rs`，把 late-list 背压阈值改为由 `LARP_LATE_LIST_LIMIT` 控制（有效范围 32–256 的软阈值，越界时回退为 256）。`run.sh` 的 `MINIXS_QUEUE_LIMIT` 会转写为该变量，图形启动器捆绑引擎使用 64。此补丁供内置引擎构建使用，也可用于匹配的 v2.2.1 上游源码；未打补丁的运行时不会识别该变量。

## 卡顿与崩溃诊断

```bash
# 填实际游戏进程号；连续两次达到阈值才告警，不杀进程
./tools/watch-vram.sh GAME_PID 7800

# 汇总应用日志
python3 tools/diagnose.py /path/to/run.log

# 汇总本次启动的内核日志
journalctl -k -b | python3 tools/diagnose.py -
```

诊断工具汇总日志行数与最长帧间隔，**不是崩溃次数**。`PipelineMake` 说明采样时有管线编译活动；`CardWait` 与同一 PID 的 `Xid 109` 同时出现时，优先排查 GPU 队列超时。不要把缺少绘制直接解释成按键丢失。原始日志可能包含用户名、路径和设备信息，分享前请先脱敏。

在 RTX 4060 8 GiB 参考环境中，多次出现 `Xid 109`、`Xid 13`、`MXS-202` 或长时间 `CardWait`。对比日志显示：连续运行约 12 小时 45 分钟的会话使用了内置阴影着色器替换且未强制逐帧等待；开启 2× DLSS 帧生成后数分钟内即崩溃的案例多次出现。v0.1.4 恢复官方 MiniXS v2.2.1，撤掉 `LARP_NVIDIA_SHADOW_REPLACE=0`、`LARP_PRESENT_WAIT=1` 和队列补丁参数。v0.1.5 按用户要求保留帧生成，改为 60 FPS + DLSS 2×，切换 NGX 后端、关闭 Wine mid-frame 排队并切换 VKD3D 到 `no_descriptor_heap`（同时开启 `LARP_D3D12_DRED=1`）。另确认游戏所在 `/dev/sdc1`（Colorful SL500）在 2026-12-20 出现 `ata7` `BadCRC` / 链路硬复位并从 6 Gbps 降为 3 Gbps，这是独立于 GPU 的存储故障；需更换 SATA 线/接口或迁移游戏文件。

## 存档工具

> [!CAUTION]
> **已知问题：** 实机复测中，即使「出院时光」和「包中何物」都显示完成，离开车辆后仍会出现「前往二楼」。改出生点、清空事件序列都未阻止复发。请保留未编辑的手动档，不要在唯一进度上叠加实验。

退出游戏和同步程序。以下 `SOURCE` 示例指向包含 `0`、`1`、`manifest`、`blobs` 的剧情版本目录，不是存档根目录。所有输出请放在游戏目录及本仓库之外。不要使用陌生人的存档或来源不明的脚本。

### 备份与恢复

```bash
python3 tools/snapshot.py /path/to/saves /path/to/new-backup

# 恢复前先复制到另一个空闲路径比对；不会覆盖现有文件
python3 tools/snapshot.py /path/to/new-backup /path/to/restored-copy
```

`snapshot.py` 要求目标目录不存在，并在复制后对源目录和目标目录逐文件核对 SHA-256。

### 离线编辑

另需 Node.js 22.22.1（含 `JSON.rawJSON`）和自备的 [gta6-save-editor](https://github.com/0x000NULL/gta6-save-editor) 模块，测试参考提交为 `fe2e83188332f0baa2a2cf1fd152085545ef09f6`。`EDITOR_DIR` 必须指向已构建且可信的 `savecore.js`、`storyskip.js`、`storyflow.json`、`wbsign.js` 所在目录，并非仅克隆源码即可使用。本仓库不分发这些依赖、签名数据、游戏资源或存档。

```bash
export EDITOR_DIR=/path/to/local-editor-modules
node tools/save.cjs inspect /path/to/SOURCE
node tools/save.cjs complete /path/to/SOURCE /path/to/NEW_COPY C86B8CD3
```

所有操作都写入一个不存在的新目录，并在写入前后做结构校验，不会原地修改源目录。`complete` 只接受当前可接取的节点，使用结果码 0；它不模拟任务脚本发放的奖励，也不保证清除独立事件。只选择实际分支，不要把两个同名分支都标为完成。完成写入后，使用 `inspect` 复查新副本，再通过原存档管理工具导入；始终保留未改动的原档。

**以下操作彼此独立，不要依次全部运行。** 命令格式：`node tools/save.cjs 操作 源目录 新目录 [额外参数]`。

| 操作 | 适用条件与影响 |
| --- | --- |
| `complete` | 仅完成一个当前可接取的任务节点，用法见上方示例。 |
| `undo-tourist` | `undo-tourist SOURCE NEW BEFORE_SKIP AFTER_SKIP`：另传同一存档的「游客陷阱」跳过前、刚跳过后两个目录。反向合并差异，校验没有删掉其他任务，并拒绝不匹配的版本。仅限指定剧情阶段。 |
| `coming-home` | 修正早期手工编辑产生的「回家」重复地图记录。单独改地图标志不保证解除强制剧情。 |
| `clear-orphan` | 仅在「出院时光」待接且唯一校验错误为孤立标记 `00e2df9c` 时清理。 |
| `chapter2` | 已过「出院时光」后推进至第二章入口，拒绝额外完成任务。 |
| `motel` | 仅对匹配的医院出生点，将两处位置移至汽车旅馆附近。不能清掉脚本触发。 |
| `reset-sequence` | 另传自己「出院时光」待接时的参考目录。要求「包中何物」已完成且两份事件序列一致，然后清空该对来源及目标。实测未能解除医院循环，仅供复现，默认拒绝执行；研究时需显式设置 `ALLOW_SEQUENCE_EXPERIMENT=1`。 |

## 常见问题

**这个项目能根治 Xid 109 吗？**

不能保证。可缓解方案是将显卡驱动版本降级到 595 系列；脚本与补丁仍只是启动参数和管线调度实验，参考环境仍可能出现 `MXS-202`、长时间 `CardWait` 或 GPU 超时。

**只下载 AppImage 需要克隆仓库吗？**

不需要。直接下载 AppImage 和校验文件即可运行。只有使用 `start.sh`、`run.sh`、源码补丁、诊断/存档工具或自行构建时才需要克隆仓库。

**为什么不再需要选择 MiniXS？**

官方 AppImage 已内置 MiniXS v2.2.1（Queue 64）、aria2 与 BT 种子，启动器只要求选择游戏主程序和 Wine。命令行脚本 `run.sh` 仍可配合自备的 MiniXS 使用。

**为什么 AppImage 打不开，或者缺少动态库？**

先安装 [launcher/README.md](launcher/README.md) 列出的 GTK 3 与 WebKitGTK 4.1 等桌面依赖，并运行 `--appimage-extract-and-run --check` 检查；FUSE 不可用时加 `--appimage-extract-and-run`。官方 CI 在 Ubuntu 24.04 上打包，旧发行版不保证兼容。

**配置、备份和日志在哪里？**

v0.1.2 起的官方发行包及带内置种子的本地构建使用 `${XDG_CONFIG_HOME:-$HOME/.config}/minixs-hub-local/`，无种子的构建使用 `minixs-hub/`；存档备份在其 `backups/` 子目录。运行日志在 `${XDG_STATE_HOME:-$HOME/.local/state}/minixs-linux-fix/`。

**恢复备份能解决「前往二楼」医院循环吗？**

存档管理只做目录级备份与恢复，不会改变游戏逻辑。已知循环问题尚未解决；恢复备份只能帮助回到未受损的手动档，不能保证解除循环。

## 验证与反馈

无需游戏即可运行基础检查：

```bash
bash tests/smoke.sh
```

它检查启动参数、存档备份、日志汇总和引导脚本的校验逻辑。补丁已在上述提交的原始文件上测试 `git apply --check`，应用结果与本地修改一致。存档操作仅使用私有副本完成离线写入与回读；本项目未在每次发布时重新编译整个 MiniXS，也未确认游戏内剧情或长期稳定性。详见 [TESTING.md](TESTING.md)。

反馈问题时请使用 [GitHub Issues](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/issues)，并先移除日志中的用户名、本机路径、设备信息和存档内容；不要上传私有存档、游戏文件或含凭据的种子。

## 许可与致谢

本项目按 [GPL-3.0-or-later](LICENSE) 发布。补丁基于 Androtim 的 MiniXS 项目；`tools/undo-tourist.cjs` 的无损解析与统计行辅助代码改编自 Ethan Aldrich 的 `storyskip.js`，保留 [MIT 许可](licenses/save-editor-MIT.txt)。AppImage 内还附带 MiniXS 的许可、NOTICE 与源码压缩包，以及 aria2 等第三方组件许可和源码，位置见 [launcher/README.md](launcher/README.md)。
