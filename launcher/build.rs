use std::{env, fs, path::PathBuf, process::Command};
fn main() {
    let out = PathBuf::from(env::var_os("OUT_DIR").unwrap());
    println!("cargo:rerun-if-env-changed=LAUNCHER_TORRENT");
    println!("cargo:rerun-if-changed=metadata.py");
    println!("cargo:rerun-if-changed=../run.sh");
    println!("cargo:rerun-if-changed=ui");
    if let Some(file) = env::var_os("LAUNCHER_TORRENT") {
        let src = fs::canonicalize(file).expect("torrent file");
        println!("cargo:rerun-if-changed={}", src.display());
        fs::copy(src, out.join("embedded.torrent")).unwrap();
        assert!(Command::new("python3")
            .arg("metadata.py")
            .arg(&out)
            .status()
            .unwrap()
            .success());
    } else {
        fs::write(out.join("embedded.torrent"), []).unwrap();
        fs::write(out.join("meta.json"), "null").unwrap();
    }
    tauri_build::build()
}
