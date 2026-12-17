const $ = (id) => document.getElementById(id),
  { invoke } = window.__TAURI__.core,
  openFile = window.__TAURI__.dialog.open;
let cfg,
  meta,
  last = {},
  timer,
  fields = {},
  inputs = {},
  polling = false;
function toast(m) {
  $("toast").textContent = String(m);
  $("toast").hidden = false;
  clearTimeout(timer);
  timer = setTimeout(() => ($("toast").hidden = true), 5500);
}
window.addEventListener("unhandledrejection", (e) => toast(e.reason));
window.__TAURI__.event.listen("busy-close", () =>
  toast("下载进行中，请先暂停再关闭启动器"),
);
const tabs = [...document.querySelectorAll("nav button")];
function tab(i) {
  tabs.forEach((t, k) => {
    t.classList.toggle("active", i === k);
    document.querySelectorAll("section")[k].hidden = i !== k;
  });
}
tabs.forEach((t, i) => (t.onclick = () => tab(i)));
const gib = (n) => (n / 1073741824).toFixed(1) + " GiB";
const options = {
  fps: ["帧率上限", "30", "40", "60", "90", "120", "144"],
  fg: ["帧生成倍率", "off", "2x", "3x", "4x"],
  generator: ["帧生成器", "dlss", "mvfg", "fsr"],
  mode: ["渲染模式", "safe", "default", "async"],
  budget: ["显存预算 (MiB)"],
};
function row(text, parent) {
  const d = document.createElement("div");
  d.className = "item";
  const title = document.createElement("span");
  title.textContent = text;
  d.append(title);
  $(parent).append(d);
  return d;
}
async function select(key) {
  const selected = await openFile({
    directory: key === "folder",
    multiple: false,
  });
  if (!selected) return;
  let next = { ...cfg, [key]: selected };
  await invoke("store", { cfg: next });
  cfg = next;
  await refresh();
}
async function refresh() {
  if (polling || !cfg) return;
  polling = true;
  try {
    const s = (last = await invoke("status", { cfg }));
    Object.entries(fields).forEach(([key, v], i) => {
      v.path.textContent = cfg[key] || "尚未选择";
      v.path.title = cfg[key];
      v.mark.className = s.ready[i] ? "ok" : "bad";
      v.mark.textContent = s.ready[i] ? "✓" : "!";
      v.btn.disabled = s.busy || s.running;
    });
    let ok = s.ready.every(Boolean);
    $("condition").textContent = s.running
      ? "游戏运行中"
      : s.busy
        ? "正在下载"
        : ok
          ? "已就绪"
          : "需要配置";
    $("profile").textContent =
      cfg.mode === "safe" ? "兼容模式　·　DLSS　·　30 FPS　·　帧生成关闭" : `Series S　·　DLSS　·　${cfg.fps} FPS　·　帧生成 ${cfg.fg === "off" ? "关闭" : cfg.fg}`;
    $("play").disabled = s.running || s.busy;
    $("play").textContent = s.running
      ? "运行中"
      : ok
        ? "▶　启动游戏"
        : meta.embedded && !s.ready[0] && s.matches !== meta.count
          ? "前往下载"
          : "配置运行环境";
    $("dest").textContent = cfg.folder;
    $("dest").title = s.target;
    const full = meta.total && s.matches === meta.count && !s.resume;
    const own = s.folder === cfg.folder;
    const state = own ? s.status : "";
    const stat = own ? s.stats : "";
    const pct = stat.match(/\(([0-9.]+)%\)/);
    const done = full || state === "完成";
    $("fill").style.width = (done ? 100 : pct ? Number(pct[1]) : 0) + "%";
    $("state").textContent = !meta.total
      ? "未导入"
      : full
        ? "文件已存在"
        : state || (s.resume ? "可续传" : "等待下载");
    $("detail").textContent = full
      ? `${s.matches} / ${meta.count} 文件大小匹配（未校验哈希）`
      : done
        ? "下载完成"
        : stat
            .replace(/^\[#\w+ /, "")
            .replace(/\]$/, "")
            .replace(/DL:/, "下载 ")
            .replace(/CN:/, "连接 ")
            .replace(/ETA:/, "剩余 ") ||
          (s.busy
            ? "正在连接节点或校验数据…"
            : meta.total
              ? "未传输"
              : "请先选择 .torrent 文件");
    $("space").textContent = s.space ? "可用 " + gib(s.space) : "请选择目录";
    $("pick").disabled = s.busy;
    $("import").disabled = s.busy;
    $("snapshot").disabled = s.running;
    $("go").disabled =
      !meta.total || s.busy || s.running || done || s.space === null;
    $("go").textContent = done
      ? "已有数据"
      : s.resume
        ? "继续下载"
        : "开始下载";
    $("pause").disabled = !s.busy || state === "正在暂停";
    $("note").textContent = full
      ? "检测到已有数据，不会覆盖或重复下载。"
      : s.running
        ? "游戏运行中，退出游戏后可下载。"
        : "暂停会保存下载进度，再次选择同一目录即可续传。";
  } finally {
    polling = false;
  }
}
async function boot() {
  meta = await invoke("init");
  cfg = meta.cfg;
  $("version").textContent = "LINUX   /   v" + meta.version;
  showMeta();
  for (const [key, name] of Object.entries({
    game: "游戏程序",
    wine: "Wine",
  })) {
    let d = row(name, "paths");
    const path = document.createElement("small"),
      btn = document.createElement("button"),
      mark = document.createElement("b");
    btn.textContent = "选择";
    btn.onclick = () => select(key);
    d.append(path, mark, btn);
    fields[key] = { path, mark, btn };
  }
  for (const [key, [label, ...opts]] of Object.entries(options)) {
    let d = row(label, "settings");
    let node = (inputs[key] = document.createElement(
      opts.length ? "select" : "input",
    ));
    if (opts.length) {
      for (const value of opts)
        node.add(
          new Option(
            {
              off: "关闭",
              safe: "兼容模式 · 30 FPS",
              default: "标准预热",
              async: "异步（实验）",
              patched: "按需（补丁版）",
            }[value] || value.toUpperCase(),
            value,
          ),
        );
    } else node.type = "number";
    node.value = cfg[key];
    d.append(node);
  }
  function syncMode() {
    const safe = inputs.mode.value === "safe";
    for (const key of ["fps", "fg", "generator"]) inputs[key].disabled = safe;
    inputs.fps.value = safe ? "30" : cfg.fps;
    inputs.fg.value = safe ? "off" : cfg.fg;
  }
  inputs.mode.onchange = syncMode;
  syncMode();
  $("save").onclick = async () => {
    let next = { ...cfg };
    for (const [k, v] of Object.entries(inputs))
      if (!v.disabled) next[k] = k === "budget" ? Number(v.value) : v.value;
    await invoke("store", { cfg: next });
    cfg = next;
    toast("已保存，下次启动生效");
    await refresh();
    tab(0);
  };
  $("tune").onclick = () => tab(2);
  $("logs").onclick = () => invoke("logs");
  $("play").onclick = async () => {
    if (!last.ready.every(Boolean)) {
      if (meta.embedded && !last.ready[0] && last.matches !== meta.count) {
        tab(1);
        return;
      }
      const index = last.ready.indexOf(false);
      if (index >= 0) await select(Object.keys(fields)[index]);
      return;
    }
    $("play").disabled = true;
    try {
      await invoke("launch", { cfg });
      toast("已提交启动请求，首次预热可能需要几分钟");
    } finally {
      await refresh();
    }
  };
  $("pick").onclick = () => select("folder");
  const dlg = $("download");
  $("go").onclick = async () => {
    if (meta.embedded) {
      $("go").disabled = true;
      try {
        await invoke("start", { cfg });
      } finally {
        await refresh();
      }
      return;
    }
    $("confirm").textContent = `总计 ${gib(meta.total)}，目标：${last.target}`;
    dlg.showModal();
  };
  $("cancel").onclick = () => dlg.close();
  $("yes").onclick = async () => {
    dlg.close();
    await invoke("start", { cfg });
    await refresh();
  };
  $("pause").onclick = async () => {
    await invoke("pause");
    await refresh();
  };
  await refresh();
  setInterval(refresh, 2000);
  await historyList();
}
boot();

function showMeta() {
  $("title").textContent = meta.name || "选择下载任务";
  $("title").title = meta.name || "";
  $("size").textContent = meta.total
    ? `${meta.embedded ? "内置" : "已导入"}种子　·　${meta.count} 个文件　·　${gib(meta.total)}`
    : "支持单文件和多文件的 BitTorrent v1 种子";
  $("import").hidden = meta.embedded;
  $("hint").textContent = meta.embedded
    ? "已内置下载源。游戏数据不含游戏主程序，需自备。点击下载即开始 BT 传输。"
    : "请只导入可信且获授权的种子。";
}
$("import").onclick = async () => {
  const file = await openFile({
    multiple: false,
    filters: [{ name: "BitTorrent", extensions: ["torrent"] }],
  });
  if (!file) return;
  await invoke("import_seed", { file });
  meta = await invoke("init");
  showMeta();
  await refresh();
};
$("version").onclick = () => invoke("releases");
let restoring = "";
async function historyList() {
  const list = await invoke("snapshots");
  const h = $("history");
  h.replaceChildren();
  if (!list.length) row("暂无备份", "history");
  for (const id of list) {
    let text = new Date(Number(id) * 1000).toLocaleString("zh-CN", {
      hour12: false,
    });
    const d = row(text, "history"),
      btn = document.createElement("button");
    btn.textContent = "恢复备份";
    btn.onclick = () => {
      restoring = id;
      $("restoreText").textContent =
        "将全部存档恢复到 " + text + "，当前存档会另存为新备份。";
      $("restore").showModal();
    };
    d.append(btn);
  }
}
async function snapshot(restore) {
  $("snapshot").disabled = true;
  try {
    toast(await invoke("backup", { restore }));
  } finally {
    await historyList();
    await refresh();
  }
}
$("snapshot").onclick = () => snapshot("");
$("noRestore").onclick = () => $("restore").close();
$("doRestore").onclick = () => {
  $("restore").close();
  return snapshot(restoring);
};
