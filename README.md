# MiniXS Linux Fix

MiniXS v2.2.1 在 Linux / Wine 下的启动脚本、图形管线补丁、故障诊断与离线存档修复工具。非官方项目，针对 RTX 4060 8 GiB 环境整理。**目前没有证据表明 Xid 109 已根治。**可缓解方案将显卡驱动版本降级到595系列

## 图形启动器 · MiniXS Hub

**[下载 Linux x86_64 AppImage](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage)** · [运行要求与使用说明](launcher/README.md)

无需 Rust 或 npm。下载后 `chmod +x MiniXS-Hub-x86_64.AppImage`，双击启动；FUSE 不可用时运行 `./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run`。

```bash
git clone git@github.com:NyaNyagulugulu/MiniXS-Linux-Fix.git
cd MiniXS-Linux-Fix
./start.sh
```

首次启动自动下载并核对 SHA-256。从 v0.1.2 起，正式发行包内置 BT 下载引擎及种子，无需导入。仅在有权获取和分享时点击下载，传输会向节点公开 IP 并可能上传分片。需自备游戏主程序、Wine 和 MiniXS。

## 命令行启动

需要 Bash、`flock`、Wine（启用 `Z:` 到 Linux 根目录的映射）及自己准备好的 MiniXS、游戏、图形运行库。脚本不安装驱动，不覆盖 `settings.ini`。Wine 前缀请指向原来存档所在的环境。启动前退出其他实例。

```bash
export MINIXS_EXE='/path/to/MiniXS.exe'
export GAME_EXE='/path/to/title.exe'
export WINEPREFIX="$HOME/.wine"
export WINE_BIN=wine  # 也可填 Wine 的绝对路径
./run.sh --dry-run   # 仅打印命令，输出含本地路径，不要原样公开
./run.sh
```

默认 Series S、30 FPS、DLSS 超分、不启用帧生成、关闭硬件光追、等待上一帧完成、降低纹理细节、只跳过片头。`CARD_BUDGET` 默认 7800，单位 MiB；不要照搬到显存更小的设备。脚本保留运行时默认监控，不会主动结束进程。只允许一份通过该脚本启动的实例。日志在 `${XDG_STATE_HOME:-$HOME/.local/state}/minixs-linux-fix/`。

| 测试项 | 示例 | 取舍 |
| --- | --- | --- |
| 标准预热 | `./run.sh` | 启动可能等待几分钟，不能仅凭菜单帧率判断已进入游戏 |
| 异步编译 | `PIPELINES=async ./run.sh` | 8 ms 等待预算，可能短暂缺少绘制，不等于取消全部启动预热 |
| 按需编译 | `PIPELINES=patched ./run.sh` | 需要下方源码补丁，首次进入场景可能卡顿 |
| 帧生成 | `FPS=40 FG=2x GENERATOR=dlss ./run.sh` | 实际倍率看日志；本机请求 4× 时 DLSS 实际只启用了 2× |

### 可选 Rust 补丁

`patches/on-demand.patch` 从本地修改导出，仅改 `make.rs` 和 `manifest.rs`。先在干净的上游源码目录中检查。不要对正在开发的工作区强行切换提交。

```bash
patch_file="$PWD/patches/on-demand.patch"
git clone git@github.com:Androtim/MiniXS.git upstream-minixs
cd upstream-minixs
git checkout --detach 4265fff914e55765fe94ad411083e1b1c24d7990
git apply --check "$patch_file"
git apply "$patch_file"
# 按上游说明构建，将 MINIXS_EXE 指向产物。撤销：git apply -R "$patch_file"
```

`LARP_SKIP_PIPELINE_WARMUP=1` 跳过历史队列，仍加载清单；`LARP_PIPELINE_ON_DEMAND=1` 同时只预排关键管线，`all` 连关键管线也延迟。两个选项均排除在缓存标识之外。未打补丁的上游版本不要依赖这两个选项。

## 卡顿与崩溃

```bash
./tools/watch-vram.sh GAME_PID 7800  # 填实际进程号，连续两次超过阈值只告警，不杀进程
python3 tools/diagnose.py /path/to/run.log
journalctl -k -b | python3 tools/diagnose.py -
```

工具汇总日志行数与最长帧间隔，不是崩溃次数。`PipelineMake` 说明采样时有管线编译活动；`CardWait` 与同一 PID 的 `Xid 109` 同时出现时，优先排查 GPU 队列超时。不要把缺少绘制直接解释成按键丢失。原始日志可能包含用户名、路径和设备信息。

本机多次出现 `MXS-202` 或长时间 `CardWait`，单队列、禁用帧生成及逐帧等待都未彻底避免复发。驱动实际版本为 620.73.04，运行时曾报告 999.99，因此本脚本显式设置 `LARP_NVIDIA_SHADOW_REPLACE=0`，尝试使用上游的替代路径。这是兼容性实验，不是已证实的故障原因。

## 存档：先备份，只写新副本

> **已知问题：** 实机复测中，即使「出院时光」和「包中何物」都显示完成，离开车辆后仍会出现「前往二楼」。改出生点、清空事件序列都未阻止复发。请保留未编辑的手动档，不要在唯一进度上叠加实验。

退出游戏和同步程序。以下路径是示例，`SOURCE` 要指向含 `0`、`1`、`manifest`、`blobs` 的剧情版本目录，不是存档根目录。所有输出请放在游戏目录及本仓库之外。不要使用陌生人的存档或依赖脚本。

```bash
python3 tools/snapshot.py /path/to/saves /path/to/new-backup
# 恢复前先复制到另一个空闲路径比对；不覆盖现有文件
python3 tools/snapshot.py /path/to/new-backup /path/to/restored-copy
```

存档编辑另需 Node.js 22.22.1（含 `JSON.rawJSON`）和自备的 [gta6-save-editor](https://github.com/0x000NULL/gta6-save-editor) 模块，测试参考提交 `fe2e83188332f0baa2a2cf1fd152085545ef09f6`。`EDITOR_DIR` 指向已构建且可信的 `savecore.js`、`storyskip.js`、`storyflow.json`、`wbsign.js` 所在目录，并非仅克隆源码即可使用。本仓库不分发这些依赖、签名数据、游戏资源或存档。

```bash
export EDITOR_DIR=/path/to/local-editor-modules
node tools/save.cjs inspect /path/to/SOURCE
node tools/save.cjs complete /path/to/SOURCE /path/to/NEW_COPY C86B8CD3
```

`complete` 只接受当前可接取的节点，使用结果码 0。不模拟任务脚本发放的奖励，也不保证清除独立事件。只选择实际分支，不要把两个同名分支都标为完成。使用 `inspect` 复查新副本，通过原存档管理工具导入；保留未改动的原档。**下面是各自独立的实验，不要依次全部运行。**

`node tools/save.cjs 操作 源目录 新目录 [额外参数]`：

| 操作 | 适用条件与影响 |
| --- | --- |
| `undo-tourist` | 另传同一存档的「游客陷阱」跳过前、刚跳过后两个目录。反向合并差异，校验没有删掉其他任务，拒绝不匹配的版本。仅限指定剧情阶段。 |
| `coming-home` | 修正早期手工编辑产生的「回家」重复地图记录。单独改地图标志不保证解除强制剧情。 |
| `clear-orphan` | 仅在「出院时光」待接且唯一校验错误为孤立标记 `00e2df9c` 时清理。 |
| `chapter2` | 已过「出院时光」后推进至第二章入口，拒绝额外完成任务。 |
| `motel` | 仅对匹配的医院出生点，将两处位置移至汽车旅馆附近。不能清掉脚本触发。 |
| `reset-sequence` | 另传自己「出院时光」待接时的参考目录。要求「包中何物」已完成且两份事件序列一致，清空该对来源及目标。实测未能解除医院循环，仅供复现，默认拒绝执行；研究时需显式设置 `ALLOW_SEQUENCE_EXPERIMENT=1`。 |

## 验证与许可

运行 `bash tests/smoke.sh` 检查启动参数、备份与日志汇总，无需游戏。补丁已在上述提交的两个原始文件上测试 `git apply --check`，应用结果与本地修改一致。存档操作使用私有副本完成离线写入和回读，未在本次发布中重新编译整个 MiniXS，也未确认游戏内剧情或长期稳定性。详见 [测试记录](TESTING.md)。

按 GPL-3.0-or-later 发布，见 `LICENSE`。补丁基于 Androtim/MiniXS。`tools/undo-tourist.cjs` 的无损解析与统计行辅助代码改编自 Ethan Aldrich 的 `storyskip.js`，保留 [MIT 许可](licenses/save-editor-MIT.txt)。
