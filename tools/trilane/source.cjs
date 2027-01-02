// Read the supplied map offline. Nothing from the map is executed or loaded by Godot.
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { createHash } = require("node:crypto");
const War3Map = require("mdx-m3-viewer/dist/cjs/parsers/w3x/map").default;

const ROOT = path.resolve(__dirname, "../..");
const SHA = "55d87bfddc8814ad52373a52a24a3edaead4dbf10a2d67f06be664df10cb5c45";
const N = 512;
const HALF = 8192;
const STEP = 32;
const tree = new Set(["ATtr", "NTtw", "ATtc", "NTtc"]);
const buildings = {
  etol: "tree", unpl: "throne", e00S: "watch", u00M: "spire", u00D: "spire",
  u00N: "spire", u00T: "spire", eaom: "hall", eaoe: "hall", utod: "crypt",
  usep: "crypt", emow: "pool", uzig: "ziggurat", u010: "shop", u00Z: "shop",
  nfoh: "spring", ndfl: "spring",
};

function loadSource() {
  const raw = fs.readFileSync(path.join(ROOT, "docs/DotA v6.83dAI PMV 1.42 EN.w3x"));
  assert.equal(createHash("sha256").update(raw).digest("hex"), SHA, "Wrong map revision");
  const map = new War3Map();
  map.load(Uint8Array.from(raw), true);
  function entry(name) {
    const Reader = require("mdx-m3-viewer/dist/cjs/parsers/w3x/" + name + "/file").default;
    const part = new Reader();
    const bytes = map.get("war3map." + name).bytes();
    part.load(bytes, 0); // Legacy map, no Reforged skin fields.
    assert.equal(part.getByteLength(0), bytes.length, name);
    return part;
  }
  const terrain = entry("w3e");
  const grid = entry("wpm");
  const props = entry("doo").doodads;
  assert.deepEqual([...terrain.mapSize], [129, 129]);
  assert.deepEqual([...terrain.centerOffset], [-HALF, -HALF]);
  assert.deepEqual([...grid.size], [N, N]);
  assert.equal(props.length, 5198);

  // Only static, literal map placements. Do not treat a spell summon as a building.
  const landmarks = [];
  const place = /\bCreateUnit\(\s*p\s*,\s*'(\w{4})'\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,/g;
  for (const [, id, x, y] of map.getScriptFile().text().matchAll(place)) {
    if (Object.hasOwn(buildings, id)) landmarks.push({ kind: buildings[id], x: +x, y: +y });
  }
  for (const [kind, count] of Object.entries({watch: 11, spire: 11, tree: 1, throne: 1, hall: 6, crypt: 6})) {
    assert.equal(landmarks.filter(p => p.kind === kind).length, count, kind);
  }
  const point = p => ({...p, x: (p.x + HALF) / STEP, y: (HALF - p.y) / STEP});
  const objects = props.map(d => point({
    kind: d.id, x: d.location[0], y: d.location[1], scale: d.scale[0], variant: d.variation,
  }));
  const tiles = terrain.corners.reverse().flat();
  const blocks = Buffer.alloc(N * N);
  for (let y = 0; y < N; ++y) {
    for (let x = 0; x < N; ++x) {
      blocks[y * N + x] = (grid.pathing[(N - 1 - y) * N + x] & 2) ? 1 : 0;
    }
  }
  return { tiles, objects, landmarks: landmarks.map(point), blocks };
}

// Keep only the region a walking unit can reach. The WPM is static and excludes
// trees, pathing blockers and buildings. Their footprints use the same anchors
// as the painting. The value of a free cell is its clearance in pathing cells.
function clearance({objects, landmarks, blocks}) {
  const result = Buffer.alloc(N * N);
  for (let i = 0; i < result.length; ++i) result[i] = blocks[i] ? 0 : 255;
  function footprint({x, y}, radius) {
    for (let j = Math.max(0, Math.floor(y - radius)); j < Math.min(N, y + radius); ++j) {
      for (let i = Math.max(0, Math.floor(x - radius)); i < Math.min(N, x + radius); ++i) {
        if (Math.hypot(i + .5 - x, j + .5 - y) <= radius) result[j * N + i] = 0;
      }
    }
  }
  for (const item of objects) {
    if (tree.has(item.kind) || item.kind === "YTlb") footprint(item, 2.15);
    if (item.kind === "YTpb") footprint(item, .8);
    if (["CRrk", "ARrk"].includes(item.kind)) footprint(item, 1.55);
  }
  for (const item of landmarks) {
    footprint(item, ({tree: 5.6, throne: 5.6, pool: 1.8, ziggurat: 1.8, hall: 3, crypt: 3})[item.kind] || 2.3);
  }
  const queue = new Int32Array(N * N);
  let head = 0, tail = 0;
  const start = N * (N >> 1) + (N >> 1);
  assert(result[start]);
  queue[tail++] = start;
  result[start] = 254;
  for (let k = 0; k < N; ++k) {
    result[k] = result[k + N * (N - 1)] = result[k * N] = result[k * N + N - 1] = 0;
  }
  const cardinal = [-1, 1, -N, N];
  while (head < tail) {
    const at = queue[head++];
    for (const delta of cardinal) {
      const to = at + delta;
      if (result[to] === 255) {
        result[to] = 254;
        queue[tail++] = to;
      }
    }
  }
  assert(tail > N * N * .36, "Missing routes from the river");
  head = tail = 0;
  for (let i = 0; i < result.length; ++i) {
    if (result[i] !== 254) {
      result[i] = 0;
      queue[tail++] = i;
    }
  }
  const directions = [...cardinal, N + 1, N - 1, -N + 1, -N - 1];
  while (head < tail) {
    const at = queue[head++];
    for (const d of directions) {
      if (result[at + d] === 254) {
        result[at + d] = result[at] + 1;
        queue[tail++] = at + d;
      }
    }
  }
  return result;
}

// 0 = solid terrain or an already reachable cell, 1 = an enclosed pocket,
// 2+ = the pocket is also covered by one or more removable tree footprints.
function canopy(source,cells) {
  const under = clearance({...source,objects:source.objects.filter(t=>!tree.has(t.kind))});
  const cover = Buffer.alloc(N*N);
  for(let i=0;i<cover.length;i++) if(under[i] && !cells[i]) cover[i]=1;
  const trees = source.objects.filter(t=>tree.has(t.kind)).sort((a,b)=>a.y-b.y);
  assert.equal(trees.length,3676);
  for(const {x,y} of trees) {
    // The integer-centred radius 2.15 footprint covers exactly four by four.
    assert(Number.isInteger(x) && Number.isInteger(y));
    for(let j=Math.max(0,y-2);j<Math.min(y+2,N);j++) {
      for(let i=Math.max(0,x-2);i<Math.min(x+2,N);i++) {
        const k = j*N+i;
        assert(!cells[k]);
        if(cover[k]) cover[k]++;
      }
    }
  }
  return {trees,cover};
}

module.exports = { loadSource, clearance, canopy, ROOT, N, tree };
