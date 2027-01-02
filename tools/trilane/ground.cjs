// Paint terrain at six art pixels per pathing cell. Distances and heights below
// are always sampled from the map. This pass never changes the walkable mask.
const { PNG } = require("pngjs");
const { N } = require("./source.cjs");
const PX = 6;
const size = PX * N;
const clamp = x => Math.min(1, Math.max(0, x));
function hash(x, y) {
  let h = Math.imul(x, 0x37384e25) ^ Math.imul(y, 0x78f742d9);
  h = Math.imul(h ^ (h >>> 16), 0x7feb352d);
  h = Math.imul(h ^ (h >>> 15), 0x846ca68b);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
function mix(a, b, amount) { return a + (b - a) * amount; }
function cloud(x, y) {
  const i = Math.floor(x), j = Math.floor(y);
  const u = x - i, v = y - j;
  return mix(mix(hash(i, j), hash(i + 1, j), u), mix(hash(i, j + 1), hash(i + 1, j + 1), u), v);
}
function vertexLayer(tiles, fn) {
  const v = Float32Array.from(tiles, fn);
  return (x, y) => {
    const u = Math.max(0, Math.min(127.9999, x / 4)), w = Math.max(0, Math.min(127.9999, y / 4));
    const i = Math.floor(u) + Math.floor(w) * 129;
    return mix(mix(v[i], v[i + 1], u % 1), mix(v[i + 129], v[i + 130], u % 1), w % 1);
  };
}

// Interpolate worn trail centres between fortifications. The W3E stone/dirt
// transition is deliberately wider than the footprint of the worn path.
function tracks() {
  const lanes = [
    [[80,448],[57,408],[59,368],[63,307],[65,207],[65,118],[74,86],[98,73],[150,70],[270,71],[340,75],[383,74],[418,104]],
    [[80,448],[109,411],[148,361],[198,319],[224,302],[242,282],[263,262],[302,233],[343,195],[378,152],[418,104]],
    [[80,448],[112,469],[203,466],[307,464],[405,466],[435,451],[452,417],[453,330],[452,250],[455,169],[452,123],[418,104]],
  ];
  const field = new Float32Array(N * N).fill(16);
  for (const lane of lanes) {
    for (let i = 1; i < lane.length; i++) {
      const [ax, ay] = lane[i-1], [bx, by] = lane[i], dx = bx - ax, dy = by - ay;
      for (let y = Math.min(ay, by)-16; y <= Math.max(ay, by)+16; ++y) {
        for (let x = Math.min(ax, bx)-16; x <= Math.max(ax, bx)+16; ++x) {
          const t = clamp(((x - ax)*dx + (y - ay)*dy) / (dx*dx + dy*dy));
          const index = y*N+x;
          field[index] = Math.min(field[index], Math.hypot(x-ax-t*dx, y-ay-t*dy));
        }
      }
    }
  }
  return field;
}

function paint(src, clearance) {
  const {tiles, blocks} = src;
  const png = new PNG({width: size, height: size});
  const pixels = png.data;
  const layer = vertexLayer(tiles, t => t.layerHeight + t.groundHeight);
  const river = vertexLayer(tiles, t => t.water ? 1 : 0);
  const blight = vertexLayer(tiles, t => t.blight ? 1 : 0);
  const road = tracks();
  const hues = [
    [145, 118, 83], [96, 91, 85], [110, 133, 73], [78, 136, 73],
    [94, 147, 78], [129, 154, 82], [165, 146, 106], [135, 118, 112], [110, 110, 106],
  ];
  const fields = [0,1,2].map(c => vertexLayer(tiles, t => hues[t.groundTexture][c]));
  const at = (x, y) => Math.max(0, Math.min(N - 1, x)) + Math.max(0, Math.min(N - 1, y)) * N;
  let index = 0;
  for (let iy = 0; iy < size; ++iy) {
    const y = iy / PX, row = Math.floor(y);
    for (let ix = 0; ix < size; ++ix) {
      const x = ix / PX, col = Math.floor(x), i = row*N+col;
      const broad = cloud(x / 18, y / 14) - .5;
      const mottled = cloud(x * .5, y * .9) - .5;
      const grain = hash(ix, iy) - .5;
      const chip = hash(Math.floor(ix/3), Math.floor(iy/2)) - .5;
      const dx = x + .7*mottled + broad + grain*.26;
      const dy = y + .45*chip + .6*mottled + .23*grain;
      const h = layer(dx, dy), water = river(dx, dy);
      const track = road[i] + mottled*1.4 + broad*2 + .4*grain;
      const dark = clamp(blight(dx, dy) + (h > 8.6 ? (x-y-8)*.012+.15 : 0));
      let r = fields[0](dx,dy), g = fields[1](dx,dy), b = fields[2](dx,dy);
      let value = 36*broad + 21*mottled + 8*grain + 10*chip + (h-9)*5;
      const distance = clearance[i];
      const paved = clamp((8.3-track)*.6) * clamp(distance*.4);
      const sand = clamp((water-.1)*4);
      if (water > .42 && h < 8.76) {
        // Ripple bands follow the two shores even where the river turns.
        const shallows = clamp((1-water)*1.5 + (h-8)*.5 + .3*mottled);
        const wave = cloud(x*.25, y*2.3) + .09*grain;
        const foam = water < .55 || wave > .89 || (shallows > .54 && wave > .71);
        r = 33 + shallows*41;
        g = 101 + shallows*59;
        b = 128 + shallows*32;
        value = 20*broad + Math.round(wave*6)*3 - 8 + (foam ? 40 : 0);
      } else if (blocks[i]) {
        // Shade steep faces in horizontal strata with seams between stones.
        const face = clamp((layer(dx,dy-1)-layer(dx,dy+1))*.9+.38);
        const lip = !blocks[at(col,row-1)] && face > .44;
        const seam = (ix+Math.floor(iy/7)*11+Math.floor(4*broad))%15 === 0 || iy%7 === 0;
        r = mix(73,78,dark);
        g = mix(89,75,dark);
        b = mix(82,93,dark);
        value = 34*broad + chip*14 + 24*(hash(Math.floor((ix+11*Math.floor(iy/7))/15),Math.floor(iy/7))-.5)
          + (lip ? 43 : 0) - face*23 - (seam ? 12 : 0);
      } else {
        r = mix(r, r*.87, dark);
        g = mix(g, g*.80, dark);
        b = mix(b, b*1.08+9, dark);
        r = mix(r, mix(184,149,dark), paved);
        g = mix(g, mix(149,119,dark), paved);
        b = mix(b, mix(97,100,dark), paved);
        if (paved > .4) {
          const k = iy + Math.floor(broad*8);
          const t = ix + 7*Math.floor(k/6) + Math.floor(mottled*1.4);
          const stone = hash(Math.floor(t/13), Math.floor(k/6));
          if (stone > .53 && track > 1.4) {
            value += stone*13 - ((k%6===0 || t%13===0) ? 21 : 0);
          }
        }
        if (sand > 0) {
          r = mix(r,165,sand); g = mix(g,149,sand); b = mix(b,112,sand);
        }
        value -= Math.max(0,4-distance)*5;
        if (distance<2 && blocks[at(col,row-1)]) value -= 9;
        if (grain > .49) value += 12;
      }
      const edge = Math.min(x-18, y-21, N-18-x, N-7-y);
      value -= 28*clamp(1-edge/9);
      value = Math.round(value/4)*4;
      pixels[index++] = Math.max(12, Math.min(245, Math.round(r/4)*4 + value));
      pixels[index++] = Math.max(16, Math.min(245, Math.round(g/4)*4 + value));
      pixels[index++] = Math.max(22, Math.min(245, Math.round(b/4)*4 + value));
      pixels[index++] = 255;
    }
  }
  return png;
}
module.exports = { paint, PX, hash };
