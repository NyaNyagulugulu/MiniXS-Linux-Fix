# 测试记录

本文件记录 MiniXS Linux Fix 的验证范围、已有测试结果与复测方法。仓库不包含游戏、存档、日志或其他输入数据。

## 验证范围

- 环境：Linux x86_64，Node.js 22.22.1，本地存档私有副本，样例应用/内核日志。
- 自动化基础检查：`bash tests/smoke.sh`，不需要游戏、Wine 或真实网络。
- 存档编辑测试仅针对离线副本进行写入和回读；未在真实在线存档上执行。
- 未验证：长时间游戏稳定性、Xid 109 根治、完整 MiniXS 重编译与跨发行版兼容性。

## 已有结果

| 检查 | 结果 |
| --- | --- |
| 备份及拒绝覆盖、模拟启动、样例日志汇总 | `bash tests/smoke.sh` 通过 |
| Rust 补丁 | 在固定提交上应用后，`make.rs` 与 `manifest.rs` 和本地开发版逐字节相同 |
| Tourist Trap 三方回退 | 仅移除目标记录；模拟再次完成后 Home Sweet Home 可用 |
| Coming Home 地图修正 | 仅 Discovery 块有变化 |
| 清理孤立标记、完成 Discharge Time、第二章衔接 | 分步写入与回读通过；衔接只改流程和标签 |
| What's in the Bag? 及出生位置 | 完成后再单独改位置，仅两处坐标块变化；实机曾仍出现医院目标 |
| 世界事件重置 | 82 个数据块只变动 `ScriptWorldEventSequence`；47 条完成记录未变。实机复测：再次完成医院追车、下车后仍提示「前往二楼」。不能据此证明触发原因 |

> [!NOTE]
> 上表是已有离线与实机复测记录，不代表每次发布都重新执行了完整实机测试。特别是存档诊断类操作只能证明对应副本的写入和结构校验结果，不能证明游戏内剧情一定按预期推进。

## 复跑基础检查

在仓库根目录执行：

```bash
bash tests/smoke.sh
```

需要 Bash、Python 3、Node.js、coreutils（如 `sha256sum`、`mktemp`）以及常见的 `grep`、`awk`、`sed` 等命令，不需要游戏。该检查覆盖：

- `run.sh` 与 `tools/watch-vram.sh` 的 shell 语法，`tools/save.cjs` 与 `tools/undo-tourist.cjs` 的 Node 语法；
- `reset-sequence` 默认拒绝执行的保护开关；
- `snapshot.py` 复制校验与拒绝覆盖已有目标；
- `diagnose.py` 对样例日志的 Xid、最长帧间隔和事件计数；
- `run.sh --dry-run` 的默认参数与 `PIPELINES=patched` 参数；
- `tests/bootstrap.sh` 模拟的 AppImage 下载、摘要校验、缓存复用与损坏包拒绝。

发布流程还会在 GitHub Actions 中运行 `bash tests/smoke.sh`、`node --check launcher/ui/app.js`、Rust 测试、引擎包与种子校验、AppImage 打包、`--check`，以及打包后的 MiniXS 运行时清单和 aria2 校验。

## 实机复测方法

固定同一存档、路线、画质和驱动，每次只改一项。记录启动至可操作的时间、最长单帧间隔以及是否发生 GPU 超时。核对内核本地时间、应用 UTC 时区及 PID 是否对应。

若新档依旧进入医院循环，停止叠加修改，恢复备份并记录实际任务提示。不要把缺少绘制直接解释为按键丢失，也不要把单次未复现当成已修复。

## 结论边界

当前记录只能说明指定环境、指定提交和指定测试样本下的结果。涉及 GPU 驱动、Wine、MiniXS 或游戏版本变化时，应重新运行基础检查并按上述方法复测。Xid 109、长时间 `CardWait` 与医院循环问题仍属于未解决的已知现象。
