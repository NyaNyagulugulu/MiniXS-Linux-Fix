// Lossless block helpers adapted from Ethan Aldrich, storyskip.js (MIT). See licenses/.
const assert = require("node:assert/strict");
module.exports = function undo({ A, B, T, G, K, hx, texts, changes }) {
  const parse = (t) =>
    JSON.parse(t, (k, v, x) =>
      typeof v === "number" ? JSON.rawJSON(x.source) : v,
    );
  const num = (v) =>
    v !== null && typeof v === "object" && "rawJSON" in v
      ? Number(v.rawJSON)
      : v;
  const unwrap = (o) => {
    const w = Object.values(Object.values(o)[0])[0];
    return w["$0x45a134ec"] || w;
  };
  const dat = (v) => v["$data"].slice(2);
  function statRows(o) {
    // Stats_2: per value type parallel arrays (name, sub key, scope, value) -> 'name.sub@scope'
    const [A, B, S] = ["$0x50983a95", "$0x592f1d24", "$0xe93457ea"].map((k) =>
      (o[k]["$data"] || []).map((v) => hx(num(v))),
    );
    const rows = new Map();
    for (const [g, v] of Object.entries(o)) {
      if (!v || !v["$0x92f37a48"]) continue;
      const [a, b, s] = ["$0x92f37a48", "$0x4d20ff5b", "$0x46be9d78"].map(
        (k) => v[k]["$data"] || [],
      );
      const val = v["$0x450ce2f0"]["$data"] || v["$0x450ce2f0"];
      for (let i = 0; i < a.length; i++) {
        const key = `${A[num(a[i])]}.${B[num(b[i])]}@${S[num(s[i])]}`;
        if (!rows.has(key)) rows.set(key, { arr: val, i, v: num(val[i]) });
      }
    }
    return rows;
  }
  function open(texts) {
    if (typeof JSON.rawJSON !== "function")
      throw new Error(
        "this browser cannot edit the story losslessly (no JSON.rawJSON)",
      );
    const B = {};
    for (const [k, h] of Object.entries(K.BLOCK)) {
      const t = texts[h];
      if (t === undefined) throw new Error("the save has no block " + h);
      const o = parse(t);
      if (JSON.stringify(o) !== t)
        throw new Error(`block ${h} does not round-trip`);
      B[k] = { o, body: unwrap(o) };
    }
    return B;
  }
  for (const entry of [A, B, T]) entry.b = open(entry.t);
  const id = (e) => num(e["$0xe30a73b2"]) >>> 0,
    tag = (e) => parseInt(dat(e["$0x964561c1"]), 16),
    str = JSON.stringify;
  function reverse(get, key, sort) {
    let [a, b, t] = [A, B, T].map(
      (x) => new Map(get(x.b).map((e) => [key(e), e])),
    );
    for (let i of new Set([...a.keys(), ...b.keys()]))
      if (str(a.get(i)) !== str(b.get(i))) {
        assert([str(a.get(i)), str(b.get(i))].includes(str(t.get(i))));
        if (a.has(i)) t.set(i, a.get(i));
        else t.delete(i);
      }
    let arr = get(T.b);
    arr.splice(
      0,
      arr.length,
      ...[...t.values()].sort((x, y) => sort(key(x)) - sort(key(y))),
    );
  }
  for (let k of ["$0xaabfe8db", "$0xe528edb8"])
    reverse(
      (b) => b.flow.body["$0xb1c573d9"][k],
      id,
      (x) => x | 0,
    );
  reverse(
    (b) => b.tags.body["$0x87fcfc4b"],
    tag,
    (x) => x & 511,
  );
  const d = T.b.disc.body;
  d["$0xe7c7e525"] = d["$0xe7c7e525"].filter(
    (e) => dat(e["$0xacec22be"]) !== "1a05c1ab",
  );
  for (let e of d["$0xe7c7e525"])
    if (dat(e["$0xacec22be"]) === "bbbbebf6") e["$0x56df0684"] = 256;
  for (let e of d["$0x84a65919"])
    if (dat(e) === "1a05c1ab") e.$data = "0xbbbbebf6";
  const comp = T.b.comp.body;
  comp["$0x7ed0c5af"] = comp["$0x7ed0c5af"].filter(
    (e) => dat(e["$0xea0ddfb4"]) !== "bbbbebf6",
  );
  let [a, b, t] = [A, B, T].map((x) => statRows(x.b.stats.body));
  const total = "d3526971.00000000@5b5eeffe",
    story = "d3526971.ae6e9c22@5b5eeffe",
    pct = Math.fround(t.get(total).v - (b.get(total).v - a.get(total).v));
  for (let [k, r] of a)
    if (b.get(k).v !== r.v) {
      let y = t.get(k);
      if (k !== total) assert.equal(y.v, b.get(k).v);
      y.arr[y.i] = k === total ? JSON.rawJSON(pct.toFixed(6)) : r.arr[r.i];
    }
  const c = T.c;
  for (let [k, h] of Object.entries(K.BLOCK))
    c.jsav.entries.find((e) => hx(e.hash) === h).text = str(T.b[k].o);
  const out = texts(c);
  c.newTime = Math.floor(Date.now() / 1000);
  c.newCompletion = a.get(story).v;
  c.newLabel = A.c.label;
  c.newMenuWord = K.menuWord(G, Buffer.from(c.b0).readUInt32LE(340), {
    stat702: A.s.stat702,
    storyPct: c.newCompletion,
    totalPct: pct,
  }).word;
  function verify(v) {
    assert.equal(v.label, A.c.label);
    const u = texts(v);
    assert.deepEqual(u, out);
    assert.deepEqual(K.verify(G, u, T.t), []);
    let s = K.read(G, u);
    assert.deepEqual(
      s.completions,
      T.s.completions.filter((z) => z !== "bbbbebf6"),
    );
    assert(
      s.active.has(0xc86b8cd3) &&
        s.active.has(0x57992dcc) &&
        !s.active.has(0x9fd70cad) &&
        !s.tokens.has(0xf09324e6),
    );
    assert.equal(s.stat702, "420623af");
    assert(s.order.includes("bbbbebf6"));
    let ms = K.missions(G, u);
    assert(
      ms
        .filter((m) => m.title === "Tourist Trap")
        .every((m) => m.state === "on offer"),
    );
    assert.deepEqual(
      ms.filter((m) => m.state === "done").map((m) => m.node),
      K.missions(G, T.t)
        .filter((m) => m.state === "done" && m.title !== "Tourist Trap")
        .map((m) => m.node),
    );
    let replay = K.complete(G, u, "C86B8CD3");
    assert.deepEqual(replay.report.completionsAdded, ["bbbbebf6"]);
    assert(replay.report.onOffer.some((z) => z.includes("Home Sweet Home")));
    console.log(
      v.label,
      s.completions.length,
      c.newCompletion,
      pct,
      ms
        .filter((m) => m.state === "on offer" && m.kind === "storymission")
        .map((m) => m.title),
    );
  }
  for (const [h, v] of Object.entries(out)) if (v !== T.t[h]) changes[h] = v;
  return verify;
};
