mod library;
use fs2::FileExt;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::os::unix::fs::DirBuilderExt;
use std::{
    env, fs,
    io::{BufReader, Read, Write},
    path::{Path, PathBuf},
    process::{Child, Command, Stdio},
    sync::{Arc, Mutex},
    thread,
};
use tauri::State;
const SEED: &[u8] = include_bytes!(concat!(env!("OUT_DIR"), "/embedded.torrent"));
const META: &str = include_str!(concat!(env!("OUT_DIR"), "/meta.json"));
const SH: &str = include_str!("../../run.sh");
type Result<T> = std::result::Result<T, String>;
fn err(e: std::io::Error) -> String {
    e.to_string()
}
#[derive(Serialize, Deserialize, Clone)]
struct Config {
    game: String,
    runner: String,
    wine: String,
    folder: String,
    fps: String,
    fg: String,
    generator: String,
    mode: String,
    budget: u32,
}
#[derive(Default)]
struct Transfer {
    child: Option<Child>,
    paused: bool,
    status: String,
    info: Arc<Mutex<String>>,
    folder: String,
}
struct App {
    root: PathBuf,
    source: Mutex<(Value, Vec<u8>)>,
    bt: Mutex<Transfer>,
    game: Mutex<Option<Child>>,
}
fn pathstr(p: &Path) -> String {
    p.to_string_lossy().to_string()
}
fn valid(c: &Config) -> Result<()> {
    if !["30", "40", "60", "90", "120", "144"].contains(&c.fps.as_str())
        || !["off", "2x", "3x", "4x"].contains(&c.fg.as_str())
        || !["dlss", "mvfg", "fsr"].contains(&c.generator.as_str())
        || !["default", "patched", "async"].contains(&c.mode.as_str())
        || !(1024..=65536).contains(&c.budget)
    {
        return Err("请检查帧率、渲染模式及显存预算".into());
    }
    Ok(())
}
fn save(a: &App, c: &Config) -> Result<()> {
    valid(c)?;
    let tmp = a.root.join("config.tmp");
    fs::write(&tmp, serde_json::to_vec_pretty(c).unwrap()).map_err(err)?;
    fs::rename(tmp, a.root.join("config.json")).map_err(err)
}
fn find_wine() -> String {
    env::split_paths(&env::var_os("PATH").unwrap_or_default())
        .map(|p| p.join("wine"))
        .find(|p| p.is_file())
        .map(|p| pathstr(&p))
        .unwrap_or_default()
}
#[tauri::command]
fn init(a: State<App>) -> Value {
    let home = PathBuf::from(env::var_os("HOME").unwrap_or_default());
    let downloads = Command::new("xdg-user-dir")
        .arg("DOWNLOAD")
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_else(|| pathstr(&home.join("Downloads")));
    let mut c = Config {
        game: String::new(),
        runner: String::new(),
        wine: find_wine(),
        folder: downloads,
        fps: "30".into(),
        fg: "off".into(),
        generator: "dlss".into(),
        mode: "default".into(),
        budget: 7800,
    };
    // Never auto-run detected executables. Users can change the paths before launching.
    if !SEED.is_empty() {
        let proton = home.join(
            ".steam/debian-installation/compatibilitytools.d/DW-Proton Latest/files/bin/wine",
        );
        if proton.is_file() {
            c.wine = pathstr(&proton);
        }
        let name = a.source.lock().unwrap().0["name"]
            .as_str()
            .unwrap_or_default()
            .to_owned();
        for root in [Path::new("/media"), Path::new("/mnt")] {
            if let Ok(list) = fs::read_dir(root) {
                for e in list.flatten() {
                    let file = e.path().join(&name).join("game_scarlett_master.exe");
                    if file.is_file() {
                        c.game = pathstr(&file);
                        c.folder = pathstr(&e.path());
                        break;
                    }
                }
            }
        }
    }
    if !SEED.is_empty() && c.runner.is_empty() {
        let doc = Command::new("xdg-user-dir")
            .arg("DOCUMENTS")
            .output()
            .ok()
            .filter(|o| o.status.success())
            .map(|o| PathBuf::from(String::from_utf8_lossy(&o.stdout).trim().to_owned()))
            .unwrap_or_else(|| home.join("Documents"));
        let mut hits = Vec::new();
        for parent in [doc.join("Codex"), home.join("文档/Codex")] {
            if let Ok(items) = fs::read_dir(parent) {
                for item in items.flatten() {
                    let path = item.path().join("minixs-run/MiniXS-v2.2.1.exe");
                    if path.is_file() && !path.is_symlink() {
                        hits.push(path)
                    }
                }
            }
        }
        hits.sort();
        hits.dedup();
        if hits.len() == 1 {
            c.runner = pathstr(&hits[0]);
        }
    }
    for var in ["APPIMAGE", "MINIXS_EXE"] {
        if let Some(path) = env::var_os(var) {
            let f = Path::new(&path);
            if var == "MINIXS_EXE" && f.is_file() {
                c.runner = pathstr(f)
            } else if let Some(dir) = f.parent() {
                for n in ["MiniXS.exe", "MiniXS-v2.2.1.exe"] {
                    if dir.join(n).is_file() {
                        c.runner = pathstr(&dir.join(n));
                        break;
                    }
                }
            }
        }
    }
    if let Some(p) = env::var_os("GAME_EXE") {
        c.game = pathstr(Path::new(&p))
    }
    if let Some(p) = env::var_os("WINE_BIN") {
        c.wine = pathstr(Path::new(&p))
    }
    if let Ok(data) = fs::read(a.root.join("config.json")) {
        if let Ok(old) = serde_json::from_slice(&data) {
            c = old;
        }
    }
    if !Path::new(&c.folder).is_dir() {
        c.folder = pathstr(&home);
    }
    let src = a.source.lock().unwrap();
    let meta = &src.0;
    let name = meta["name"].as_str().unwrap_or("");
    if !name.is_empty() && c.game.is_empty() {
        let game = Path::new(&c.folder)
            .join(name)
            .join("game_scarlett_master.exe");
        if game.is_file() {
            c.game = pathstr(&game)
        }
    }
    json!({"cfg":c,"name":meta["name"],"embedded":!SEED.is_empty(),"total":meta["total"],"count":meta["files"].as_object().map(|o|o.len()),"version":env!("CARGO_PKG_VERSION")})
}
#[tauri::command]
fn store(a: State<App>, cfg: Config) -> Result<()> {
    save(&a, &cfg)
}
fn sized(meta: &Value, dir: &Path) -> u64 {
    let Some(files) = meta["files"].as_object() else {
        return 0;
    };
    files
        .iter()
        .filter(|(k, n)| {
            fs::metadata(if k.is_empty() {
                dir.to_path_buf()
            } else {
                dir.join(k)
            })
            .is_ok_and(|m| m.is_file() && Some(m.len()) == n.as_u64())
        })
        .count() as u64
}
fn running(a: &App) -> bool {
    let mut g = a.game.lock().unwrap();
    if let Some(child) = g.as_mut() {
        if matches!(child.try_wait(), Ok(None)) {
            return true;
        }
        *g = None;
    }
    false
}
#[tauri::command]
fn status(a: State<App>, cfg: Config) -> Value {
    let mut bt = a.bt.lock().unwrap();
    if let Some(Ok(Some(code))) = bt.child.as_mut().map(Child::try_wait) {
        bt.child = None;
        bt.status = if code.success() && !bt.paused {
            let _ = fs::remove_file(Path::new(&bt.folder).join(".minixs-hub-partial"));
            "完成".into()
        } else if bt.paused {
            "已暂停".into()
        } else {
            format!("下载失败 · {}", code.code().unwrap_or(-1))
        };
    }
    let base = Path::new(&cfg.folder);
    let src = a.source.lock().unwrap();
    let meta = &src.0;
    let dir = base.join(meta["name"].as_str().unwrap_or(""));
    let active = bt.child.is_some();
    let stats = bt.info.lock().unwrap().clone();
    let hits = if !active && dir.exists() && !base.join(".minixs-hub-partial").exists() {
        sized(meta, &dir)
    } else {
        0
    };
    json!({"ready":([&cfg.game,&cfg.runner,&cfg.wine].map(|v|Path::new(v).is_file())),"running":running(&a),"matches":hits,"status":bt.status,"stats":stats,"busy":active,"space":fs2::available_space(base).ok(),"folder":bt.folder,"resume":fs::read_to_string(base.join(".minixs-hub-partial")).ok().as_deref().is_some_and(|k| Some(k)==meta["key"].as_str()),"target":pathstr(&dir)})
}
#[tauri::command]
fn launch(a: State<App>, cfg: Config) -> Result<()> {
    if running(&a) || a.bt.lock().unwrap().child.is_some() {
        return Err("请先结束当前任务".into());
    }
    save(&a, &cfg)?;
    for p in [&cfg.game, &cfg.runner, &cfg.wine] {
        if !Path::new(p).is_absolute() || !Path::new(p).is_file() {
            return Err("请先选择游戏、MiniXS 和 Wine 文件".into());
        }
    }
    let log = fs::File::create(a.root.join("launch.log")).map_err(err)?;
    let desktop_lock = fs::OpenOptions::new()
        .read(true)
        .open("/tmp/victory-game-single.lock")
        .ok();
    if let Some(l) = &desktop_lock {
        if FileExt::try_lock_exclusive(l).is_err() {
            return Err("桌面脚本已启动游戏".into());
        }
    }
    let mut launch = Command::new("bash");
    let prefix = env::var_os("WINEPREFIX")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(env::var_os("HOME").unwrap()).join(".wine"));
    if prefix
        .join("drive_c/users/steamuser/AppData/Local/victory/data")
        .is_dir()
    {
        launch
            .env(
                "LARP_DATA_DIR",
                r"C:\users\steamuser\AppData\Local\victory\data",
            )
            .env(
                "VICTORY_DATA_DIR",
                r"C:\users\steamuser\AppData\Local\victory\data",
            )
            .env(
                "VICTORY_HOME",
                r"C:\users\steamuser\AppData\Local\victory-minixs",
            )
            .env(
                "LARP_CACHE_DIR",
                r"C:\users\steamuser\AppData\Local\victory-minixs\cache",
            );
    }
    let child = launch
        .args(["-c", SH])
        .env("MINIXS_EXE", cfg.runner)
        .env("GAME_EXE", cfg.game)
        .env("WINE_BIN", cfg.wine)
        .env("FPS", cfg.fps)
        .env("FG", cfg.fg)
        .env("GENERATOR", cfg.generator)
        .env("PIPELINES", cfg.mode)
        .env("CARD_BUDGET", cfg.budget.to_string())
        .stdout(log.try_clone().map_err(err)?)
        .stderr(log)
        .spawn()
        .map_err(err)?;
    *a.game.lock().unwrap() = Some(child);
    Ok(())
}
fn read_source(file: &Path) -> Result<(Value, Vec<u8>)> {
    let attr = fs::metadata(file).map_err(err)?;
    if !attr.is_file()
        || attr.len() > 16 * 1024 * 1024
        || file
            .extension()
            .is_none_or(|x| !x.eq_ignore_ascii_case("torrent"))
    {
        return Err("请选择 16 MiB 以内的 .torrent 文件".into());
    }
    let data = fs::read(file).map_err(err)?;
    let mut p = Command::new("python3")
        .args(["-I", "-c", include_str!("../metadata.py"), "--stdin"])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| format!("需要 Python 3: {e}"))?;
    p.stdin.take().unwrap().write_all(&data).map_err(err)?;
    let out = p.wait_with_output().map_err(err)?;
    if !out.status.success() {
        return Err("种子格式不支持，请使用非私有的 v1 种子".into());
    }
    Ok((
        serde_json::from_slice(&out.stdout).map_err(|_| "元数据无效")?,
        data,
    ))
}
#[tauri::command]
fn import_seed(a: State<App>, file: String) -> Result<()> {
    let mut bt = a.bt.lock().unwrap();
    if bt.child.is_some() || !SEED.is_empty() {
        return Err("当前无法更换种子".into());
    }
    let src = read_source(Path::new(&file))?;
    let temp = a.root.join("import.tmp");
    fs::write(&temp, &src.1).map_err(err)?;
    fs::rename(temp, a.root.join("import.torrent")).map_err(err)?;
    *a.source.lock().unwrap() = src;
    *bt = Transfer::default();
    Ok(())
}
fn agent() -> Command {
    let mut cmd = Command::new(env::var_os("HUB_ARIA").unwrap_or_else(|| "aria2c".into()));
    if let Some(lib) = env::var_os("HUB_ARIA_LIB") {
        cmd.env("LD_LIBRARY_PATH", lib);
    }
    cmd
}
#[tauri::command]
fn start(a: State<App>, cfg: Config) -> Result<()> {
    let mut bt = a.bt.lock().unwrap();
    if bt.child.is_some() || running(&a) {
        return Err("已有任务运行".into());
    }
    let base = Path::new(&cfg.folder);
    if !base.is_dir() || !base.is_absolute() {
        return Err("请选择已存在的下载目录".into());
    }
    let src = a.source.lock().unwrap();
    let meta = &src.0;
    let name = meta["name"].as_str().ok_or("请先导入 .torrent 文件")?;
    let dir = base.join(name);
    let marker = base.join(".minixs-hub-partial");
    let key = meta["key"].as_str().unwrap();
    let resume = fs::read_to_string(&marker).is_ok_and(|x| x == key);
    if base.join(format!("{name}.aria2")).is_symlink() {
        return Err("不支持链接文件".into());
    }
    if resume {
        for file in meta["files"].as_object().unwrap().keys() {
            let mut target = dir.clone();
            for part in Path::new(file).components() {
                target.push(part);
                if target.is_symlink() {
                    return Err("下载路径包含链接".into());
                }
            }
        }
    }
    if dir.is_symlink()
        || marker.is_symlink()
        || ((dir.exists() || marker.exists() || base.join(format!("{name}.aria2")).exists())
            && !resume)
    {
        return Err("目标已有文件，已阻止覆盖。请选择新的目录。".into());
    }
    if !resume && fs2::available_space(base).map_err(err)? < meta["total"].as_u64().unwrap() {
        return Err("磁盘空间不足".into());
    }
    save(&a, &cfg)?;
    let file = a.root.join("source.torrent");
    fs::write(&file, &src.1).map_err(err)?;
    if !resume {
        fs::write(&marker, key).map_err(err)?
    }
    let mut child = agent()
        .arg(format!("--stop-with-process={}", std::process::id()))
        .args([
            "--no-conf=true",
            "--seed-time=0",
            "--continue=true",
            "--check-integrity=true",
            "--file-allocation=none",
            "--allow-overwrite=false",
            "--auto-file-renaming=false",
            "--enable-color=false",
            "--summary-interval=1",
            "--human-readable=true",
            "--auto-save-interval=10",
            "--console-log-level=warn",
            "--dir",
        ])
        .arg(base)
        .arg(file)
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| format!("aria2c 无法启动：{e}"))?;
    let pipe = child.stdout.take().unwrap();
    let info = Arc::new(Mutex::new(String::new()));
    *bt = Transfer {
        child: Some(child),
        paused: false,
        status: "下载中".into(),
        info: info.clone(),
        folder: cfg.folder,
    };
    thread::spawn(move || {
        let mut buf = Vec::new();
        for b in BufReader::new(pipe).bytes().map_while(|x| x.ok()) {
            if b == 10 || b == 13 {
                let line = String::from_utf8_lossy(&buf);
                if line.contains("[#") || line.contains("Checksum:") {
                    *info.lock().unwrap() = line.trim().chars().take(240).collect()
                }
                buf.clear()
            } else if buf.len() < 512 {
                buf.push(b)
            }
        }
    });
    Ok(())
}
#[tauri::command]
fn pause(a: State<App>) -> Result<()> {
    let mut b = a.bt.lock().unwrap();
    if b.paused {
        return Ok(());
    }
    if let Some(c) = b.child.as_mut() {
        if c.try_wait().map_err(err)?.is_none() {
            if !Command::new("/bin/kill")
                .args(["-INT", &c.id().to_string()])
                .status()
                .map_err(err)?
                .success()
            {
                return Err("无法暂停".into());
            }
            b.paused = true;
            b.status = "正在暂停".into()
        }
    }
    Ok(())
}
#[tauri::command]
fn logs() -> Result<()> {
    let root = env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(env::var_os("HOME").unwrap()).join(".local/state"))
        .join("minixs-linux-fix");
    fs::create_dir_all(&root).map_err(err)?;
    Command::new("xdg-open").arg(root).spawn().map_err(err)?;
    Ok(())
}
fn main() {
    use tauri::Manager;
    let mut root = env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(env::var_os("HOME").unwrap()).join(".config"))
        .join("minixs-hub");
    if !SEED.is_empty() {
        root = root.with_file_name("minixs-hub-local")
    }
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(&root)
        .unwrap();
    let lock = fs::File::create(root.join("app.lock")).unwrap();
    if lock.try_lock_exclusive().is_err() {
        eprintln!("MiniXS Hub already running");
        return;
    }
    let manifest = if SEED.is_empty() {
        read_source(&root.join("import.torrent")).unwrap_or_default()
    } else {
        (serde_json::from_str(META).unwrap(), SEED.to_vec())
    };
    let app = App {
        root,
        source: Mutex::new(manifest),
        bt: Mutex::default(),
        game: Mutex::new(None),
    };
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .manage(app)
        .invoke_handler(tauri::generate_handler![
            init,
            import_seed,
            store,
            status,
            launch,
            start,
            pause,
            logs,
            library::snapshots,
            library::backup,
            library::releases
        ])
        .on_window_event(|w, e| {
            if let tauri::WindowEvent::CloseRequested { api, .. } = e {
                if w.state::<App>().bt.lock().unwrap().child.is_some() {
                    api.prevent_close();
                    use tauri::Emitter;
                    let _ = w.emit("busy-close", ());
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("MiniXS Hub");
}
