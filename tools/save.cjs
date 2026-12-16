// Offline story save tools. Never choose a live slot or replace a save automatically.
const fs = require("node:fs"),
  path = require("node:path"),
  assert = require("node:assert/strict");
process.umask(0o077);
const [action, source, destination, ...args] = process.argv.slice(2);
if (action === "reset-sequence" && process.env.ALLOW_SEQUENCE_EXPERIMENT !== "1") {
  console.error("reset-sequence: hospital loop recurred in playtesting. Disabled by default; see TESTING.md.");
  process.exit(2);
}
if (!source || !process.env.EDITOR_DIR)
  throw Error(
    "Set EDITOR_DIR; usage: node tools/save.cjs inspect SOURCE | ACTION SOURCE NEW_DIR [args]",
  );
const root = path.resolve(process.env.EDITOR_DIR);
const C = require(path.join(root, "savecore.js")),
  K = require(path.join(root, "storyskip.js")),
  G = K.load(require(path.join(root, "storyflow.json")));
global.WBSIGN = require(path.join(root, "wbsign.js"));
const hx = (n) => (n >>> 0).toString(16).padStart(8, "0");
const texts = (c) =>
  Object.fromEntries(c.jsav.entries.map((e) => [hx(e.hash), e.text]));
function load(dir) {
  const c = C.openContainer(
    ...["0", "1"].map(
      (n) => new Uint8Array(fs.readFileSync(path.join(dir, n))),
    ),
  );
  assert.equal(c.kind, "story");
  const t = texts(c);
  return { c, t, s: K.read(G, t) };
}
const T = load(source),
  { c, t: before, s } = T,
  ms = K.missions(G, before);
const errors = K.verify(G, before, before);
if (action === "inspect") {
  console.log(
    JSON.stringify(
      {
        label: c.label,
        completed: s.completions.length,
        offers: ms
          .filter((m) => m.state === "on offer")
          .map((m) => [m.node, m.title]),
        errors,
      },
      null,
      2,
    ),
  );
  process.exit(0);
}
assert(
  destination && !fs.existsSync(destination),
  "Provide an unused output directory",
);
const dst = path.resolve(destination);
assert(!dst.startsWith(fs.realpathSync(source) + path.sep));
const changes = {};
let extra = () => {};
if (action === "clear-orphan") {
  assert.deepEqual(errors, [
    "token 00e2df9c present, its holder A6C22273 not in progress",
  ]);
  assert(s.active.has(0x553aed00));
  const h = K.BLOCK.tags;
  const o = JSON.parse(before[h]);
  assert.equal(JSON.stringify(o), before[h]);
  const tags = Object.values(Object.values(o)[0])[0]["$0x87fcfc4b"];
  const i = tags.findIndex((e) => e["$0x964561c1"].$data === "0x00e2df9c");
  assert(i >= 0);
  tags.splice(i, 1);
  changes[h] = JSON.stringify(o);
} else assert.deepEqual(errors, []);
function replace(h, old, value) {
  const t = changes[h] ?? before[h];
  assert.equal(t.split(old).length, 2, "Unexpected layout: " + h);
  changes[h] = t.replace(old, () => value);
}
function done(id) {
  return ms.some((m) => m.id === id && m.state === "done");
}
switch (action) {
  case "clear-orphan":
    break;
  case "chapter2":
  case "complete": {
    const chapter = action === "chapter2";
    if (chapter) assert(done("bil_wheel") && !done("mtl_wake"));
    else
      assert(
        ms.some((m) => m.node === args[0] && m.state === "on offer"),
        "Expected one active node ID",
      );
    const r = chapter
      ? K.skip(G, before, "chapter 2")
      : K.complete(G, before, args[0], 0, { dropAhead: false });
    const R = r.report;
    assert.deepEqual(
      R.passes.map((p) => p.node),
      chapter ? [] : [args[0]],
    );
    assert.deepEqual(R.completionsRemoved, []);
    Object.assign(changes, r.texts);
    if (R.completionsAdded.length) {
      c.newLabel = R.label;
      c.newCompletion = R.headerPct;
      c.newMenuWord = K.menuWord(
        G,
        Buffer.from(c.b0).readUInt32LE(340),
        R,
      ).word;
    }
    extra = (v) =>
      assert(
        K.missions(G, texts(v)).some((m) =>
          chapter
            ? m.id === "mtl_wake" && m.state === "on offer"
            : m.node === args[0] && m.state === "done",
        ),
      );
    break;
  }
  case "reset-sequence": {
    assert(
      done("bil_wheel") &&
        done("mtl_wake") &&
        !s.active.has(0x553aed00) &&
        s.stat702 === "3c9b93b4",
    );
    const h = "c99f0815",
      zero = "00000000-0000-0000-0000-000000000000";
    // Take the pair from the user's own pre-hospital save. Never zero arbitrary sequences.
    const ref = load(args[0]);
    assert(ref.s.active.has(0x553aed00) && ref.t[h] === before[h]);
    for (const key of ["$0xaa203bc7", "$0x3e00c071"]) {
      const guid = JSON.parse(before[h])["$0x24d043f2"]["$0xc99f0815"][
        "$0x45a134ec"
      ]["$0xd1537274"][key].$data;
      assert(guid !== zero && /^[a-f0-9-]{36}$/.test(guid));
      replace(h, guid, zero);
    }
    break;
  }
  case "motel": {
    assert(done("bil_wheel") && done("mtl_wake") && s.stat702 === "3c9b93b4");
    const xyz = '{"$x":-5332.000000,"$y":3548.000000,"$z":65.900000}';
    for (const h of ["ec2a7ce9", "e528fe31"]) {
      let old = before[h].match(
        /\{"\$x":-1097\.\d+,"\$y":938\.\d+,"\$z":6\.\d+\}/g,
      );
      assert(old?.length === 1, "Not the expected hospital spawn");
      replace(h, old[0], xyz);
    }
    break;
  }
  case "coming-home": {
    const h = K.BLOCK.disc;
    assert(
      s.completions.includes("e5a812fe") &&
        !s.completions.includes("7e930962") &&
        s.tokens.has(0x89f544f8),
    );
    replace(h, ',{"$data":"0x7e930962"}', "");
    replace(
      h,
      '"0xe5a812fe"},"$0x56df0684":896',
      '"0xe5a812fe"},"$0x56df0684":448',
    );
    break;
  }
  case "undo-tourist": {
    const A = load(args[0]),
      B = load(args[1]);
    assert.equal(A.s.stat702, "420623af");
    assert.equal(B.s.stat702, "bbbbebf6");
    assert.equal(s.stat702, B.s.stat702);
    assert.equal(A.c.slot, c.slot);
    assert.equal(B.c.slot, c.slot);
    const replay = K.complete(G, A.t, "C86B8CD3");
    assert.deepEqual(
      { ...A.t, ...replay.texts },
      B.t,
      "Not a matching before/after pair",
    );
    extra = require("./undo-tourist.cjs")({
      A,
      B,
      T,
      G,
      K,
      hx,
      texts,
      changes,
    });
    break;
  }
  default:
    throw Error("Unknown operation");
}
assert(Object.keys(changes).length);
for (const e of c.jsav.entries) e.text = changes[hx(e.hash)] ?? e.text;
c.newTime = Math.floor(Date.now() / 1000);
const { b0, b1 } = C.buildContainer(c);
function verify(v) {
  const t = texts(v);
  assert.deepEqual(t, { ...before, ...changes });
  assert.equal(v.slot, c.slot);
  assert.equal(v.label, c.newLabel ?? c.label);
  assert.deepEqual(K.verify(G, t, before), []);
  extra(v);
}
verify(C.openContainer(b0, b1));
const stage = fs.mkdtempSync(path.join(path.dirname(dst), ".minixs-"));
for (const name of ["manifest", "blobs"])
  fs.copyFileSync(path.join(source, name), path.join(stage, name));
fs.writeFileSync(path.join(stage, "0"), b0);
fs.writeFileSync(path.join(stage, "1"), b1);
verify(load(stage).c);
assert(!fs.existsSync(dst));
fs.renameSync(stage, dst);
console.log(
  "Verified copy:",
  load(dst).c.label,
  "changed blocks:",
  Object.keys(changes),
);
