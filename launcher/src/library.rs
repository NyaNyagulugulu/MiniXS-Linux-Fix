use super::*;
fn saves() -> Result<PathBuf> {
    let prefix = env::var_os("WINEPREFIX")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(env::var_os("HOME").unwrap()).join(".wine"));
    let mut found = Vec::new();
    for user in fs::read_dir(prefix.join("drive_c/users"))
        .map_err(err)?
        .flatten()
    {
        let data = user.path().join("AppData/Local/victory/data");
        if !data.is_dir() {
            continue;
        }
        for profile in fs::read_dir(data).map_err(err)?.flatten() {
            let d = profile.path().join("saves");
            if d.is_dir() && !d.is_symlink() {
                found.push(d)
            }
        }
    }
    if found.len() != 1 {
        return Err("未找到唯一的存档目录，请检查 Wine 前缀".into());
    }
    Ok(found.remove(0))
}
fn copy(src: &Path, dst: &Path) -> Result<u64> {
    fs::DirBuilder::new().mode(0o700).create(dst).map_err(err)?;
    let mut n = 0;
    for item in fs::read_dir(src).map_err(err)? {
        let item = item.map_err(err)?;
        let source = item.path();
        let to = dst.join(item.file_name());
        let ty = item.file_type().map_err(err)?;
        if ty.is_file() {
            let data = fs::read(&source).map_err(err)?;
            fs::write(&to, &data).map_err(err)?;
            if fs::read(&to).map_err(err)? != data {
                return Err("存档副本校验失败".into());
            }
            n += 1
        } else if ty.is_dir() {
            n += copy(&source, &to)?
        } else {
            return Err("不支持链接或特殊文件".into());
        }
    }
    Ok(n)
}
fn id() -> String {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_secs()
        .to_string()
}
#[tauri::command]
pub fn snapshots(a: State<App>) -> Result<Vec<String>> {
    let dir = a.root.join("backups");
    fs::create_dir_all(&dir).map_err(err)?;
    let mut list: Vec<_> = fs::read_dir(dir)
        .map_err(err)?
        .flatten()
        .filter(|e| e.path().is_dir() && !e.path().is_symlink())
        .filter_map(|e| e.file_name().into_string().ok())
        .filter(|e| e.parse::<u64>().is_ok())
        .collect();
    list.sort_by(|a, b| b.cmp(a));
    Ok(list)
}
#[tauri::command]
pub fn backup(a: State<App>, restore: String) -> Result<String> {
    if running(&a)
        || Command::new("pgrep")
            .args(["-f", r"[g]ame_scarlett_master\.exe"])
            .status()
            .map_err(err)?
            .success()
    {
        return Err("请先正常退出游戏".into());
    }
    let live = saves()?;
    let dir = a.root.join("backups");
    fs::create_dir_all(&dir).map_err(err)?;
    let key = id();
    let tmp = dir.join(format!("{key}.partial"));
    let dst = dir.join(&key);
    if dst.exists() {
        return Err("请稍后再试".into());
    }
    let n = copy(&live, &tmp)?;
    if n == 0 {
        return Err("没有存档".into());
    }
    fs::rename(tmp, dst).map_err(err)?;
    if restore.is_empty() {
        return Ok(format!("已备份并回读 {n} 个文件"));
    }
    if restore.len() != 10
        || !restore.bytes().all(|b| b.is_ascii_digit())
        || dir.join(&restore).is_symlink()
    {
        return Err("无效备份".into());
    }
    let stage = live.with_file_name(format!(".restore-{key}"));
    let old = live.with_file_name(format!(".original-{key}"));
    if old.exists() || copy(&dir.join(restore), &stage)? == 0 {
        return Err("无法准备恢复".into());
    }
    fs::rename(&live, &old).map_err(err)?;
    if let Err(e) = fs::rename(stage, &live) {
        fs::rename(old, live).map_err(err)?;
        return Err(err(e));
    }
    Ok("已恢复，原存档已另外备份".into())
}
#[tauri::command]
pub async fn releases() -> Result<()> {
    Command::new("xdg-open")
        .arg("https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases")
        .spawn()
        .map_err(err)?;
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn nested_backup() {
        let d = env::temp_dir().join(format!("hub-test-{}", std::process::id()));
        fs::create_dir(&d).unwrap();
        fs::create_dir(d.join("in")).unwrap();
        fs::write(d.join("in/0"), b"sample").unwrap();
        assert_eq!(copy(&d.join("in"), &d.join("out")).unwrap(), 1);
        assert!(copy(&d.join("in"), &d.join("out")).is_err());
        assert_eq!(fs::read(d.join("out/0")).unwrap(), b"sample");
        fs::remove_dir_all(d).unwrap();
    }
}
