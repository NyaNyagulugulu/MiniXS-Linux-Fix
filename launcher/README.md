# MiniXS Hub · Linux x86_64

[下载单文件 AppImage](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage) · [校验文件](https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/latest/download/MiniXS-Hub-x86_64.AppImage.sha256)

```bash
chmod +x MiniXS-Hub-x86_64.AppImage
./MiniXS-Hub-x86_64.AppImage --appimage-extract-and-run
```

可用 FUSE 时也可以直接双击。克隆本仓库或解压源码后，在根目录运行 `bash start.sh`。首次启动用 curl 下载并校验仓库声明的版本，之后走本地缓存。可以把同名公开发行包放在脚本旁离线使用。加 `--check` 检查图形动态库和内置 aria2；不启动游戏。

**运行环境**：现代 x86_64 Linux 桌面，GTK 3、WebKitGTK 4.1、Python 3、Bash、procps、util-linux、xdg-utils。Ubuntu 26.04 上构建；不保证旧发行版兼容。可用 `sudo apt install libwebkit2gtk-4.1-0 python3 curl xdg-utils procps util-linux` 补齐常用依赖。启动器并不内置 Wine、MiniXS、游戏、密钥或驱动，从 v0.1.2 起，公开发行包内置种子。

- **游戏库**：选择自己安装的游戏程序、MiniXS 可执行文件和 Wine。可提前设置 `GAME_EXE`、`MINIXS_EXE`、`WINE_BIN`、`WINEPREFIX`，已有配置优先。使用与游戏相同的 Wine 前缀。日志通过主页右上方的日志按钮打开。
- **下载管理**：公开发行版无需选择种子，在有权下载和分享的前提下，选择空间充足的空目录，点击「开始下载」直接开始。下载期间可能上传分片、公开 IP；完成即停止做种。先暂停再退出，重开后选择同目录续传。已有文件大小相符不是哈希校验通过。每个目录只放一个未完成任务，不要手工删除控制文件。
- **启动设置**：帧率、帧生成、管线模式与显存预算。按需模式需要另打补丁。启动器并不保证解决 NVIDIA Xid 109。
- **存档管理**：仅支持指定前缀下唯一的 `drive_c/users/*/AppData/Local/victory/data/*/saves`。先退出游戏和同步程序；恢复会替换整个存档目录，并在替换前自动备份当前目录。备份与设置保存在 `${XDG_CONFIG_HOME:-~/.config}/minixs-hub/`。不要用这项功能在线修改剧情。
- 版本按钮打开 GitHub Releases，不自动安装更新。

## 从源码构建

需要 Rust/Cargo、WebKitGTK 4.1 和 GTK 3 开发包。前端已包含在 `ui/`，无需 npm。进入 `launcher/` 执行：

```bash
cargo test --release --locked
cargo build --release --locked
./target/release/minixs-hub
```

开发版下载使用 PATH 中的 `aria2c`。默认编译不内嵌种子。需要为自有内容构建时，把 `LAUNCHER_TORRENT` 指向你的 `.torrent` 绝对路径；种子会明文嵌入本地包，切勿公开含私密信息的版本。此模式配置目录为 `minixs-hub-local`。

打包需 `squashfs-tools`、[AppImage type2-runtime](https://github.com/AppImage/type2-runtime) 和 Ubuntu x86_64 的 aria2、libaria2。为 `RUNTIME` 指定已验证的 runtime 可执行文件路径，`ARIA_SOURCE` 指向与打包版本对应的 `aria2_*.orig.tar.*` 和 `aria2_*.debian.tar.*` 所在目录，运行 `./package.sh`。输出在 `dist/`。本地通用开发构建可以不指定种子。包中 `usr/share/` 包含 aria2 源码和许可说明。

## 自动发布

在 GitHub Actions 的 **Build and release AppImage → Run workflow** 可手动试打包，只生成 `linux-x86_64` 构建产物，不创建 Release。正式版用三段式数字标签触发，示例（在仓库根目录运行，先确认版本未发布）：

```bash
# 同步修改 launcher/Cargo.toml 与 launcher/tauri.conf.json 中的版本为 0.1.1
cargo update --offline --manifest-path launcher/Cargo.toml -p minixs-hub
# 检查 Cargo.lock 中只有预期的版本变化
git add launcher/Cargo.toml launcher/Cargo.lock launcher/tauri.conf.json
git commit -m 'Release 0.1.1'
git push origin main
git tag v0.1.1
git push origin v0.1.1
```

标签必须与两个配置文件的版本一致。构建通过后发布 AppImage 和 SHA-256 文件，不覆盖已有 Release。不要把种子直接提交到仓库。CI 从 HUB_SEED_1 至 HUB_SEED_9 顺序拼接 Base64 分段（每段 44000 字符，末段可更短），验证固定摘要和元数据，并在打包后检查其中的可执行文件是否包含完整种子。缺失、摘要不符或未内嵌均阻止发布。构建变量仅防止误提交，发行包中的种子可被提取，不要使用含凭据的种子。下载页链接跟随最新正式版；克隆后 `start.sh` 按该检出版本下载并缓存校验文件。首版保留内置摘要；新版本的摘要来自同一 GitHub Release，用于检查文件完整性而非独立签名。

### 本地一体包

要将自备并有权使用的 MiniXS 运行时和种子放入同一文件，保留上述打包变量，另外设置以下四项。不要将本地包或种子提交到公开仓库。

```bash
export LAUNCHER_TORRENT=/path/to/authorized.torrent
export ENGINE_SOURCE=/path/to/matching/MiniXS-source
export ENGINE_EXE=/path/to/compiled/MiniXS.exe
export ENGINE_LIBS=/path/to/runtime-directory
./package.sh
```

`bundle-engine.sh` 只复制清单中的文件，不会打包游戏目录、个人设置或存档。运行时需使用匹配的 v2.2.1 源码与 `patches/queue-limit.patch` 构建。首次打开时自动将引擎校验并释放到用户缓存，后续启动复用；无需选择 MiniXS 或导入种子。下载页点击开始即启动 BT，可能同时上传分片。已有数据不会自动覆盖。游戏主程序、Wine 与系统 GTK/WebKit 仍需另备。`--appimage-extract-and-run --check` 检查包内运行时清单和 aria2。公开工作流发布内置种子和 aria2 的版本，不包含 MiniXS 二进制及其运行库。
