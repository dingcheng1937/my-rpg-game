// Rebuild (or byte-check) the standalone Godot scene's runtime assets.
const fs = require("node:fs");
const path = require("node:path");
const zlib = require("node:zlib");
const assert = require("node:assert/strict");
const {PNG} = require("pngjs");
const {ROOT,N,loadSource,clearance,canopy} = require("./source.cjs");
const {paint,PX} = require("./ground.cjs");
const {scenery,treeStyle} = require("./scenery.cjs");
const {indexed} = require("./palette.cjs");
const verify = process.argv.includes("--check");
const source = loadSource();
const cells = clearance(source);
const {trees,cover} = canopy(source,cells);
const anchors = source.landmarks.filter(v=>["watch","spire","tree","throne"].includes(v.kind));
const towers = anchors.filter(a=>a.kind==="watch" || a.kind==="spire");
const bases = ["tree","throne"].map(k=>anchors.find(a=>a.kind===k));
const list = pts => pts.flatMap(v=>[v.x, v.y]).join(", ");
const atlas = [
  '[gd_resource type="Resource" format=3]',
  '', '[resource]',
  'metadata/clearance = "' + zlib.deflateSync(cells,{level:9}).toString("base64") + '"',
  'metadata/cover = "' + zlib.deflateSync(cover,{level:9}).toString("base64") + '"',
  'metadata/trees = PackedVector4Array(' + trees.flatMap(treeStyle).join(", ") + ')',
  'metadata/bases = PackedVector2Array(' + list(bases) + ')',
  'metadata/towers = PackedVector2Array(' + list(towers) + ')',
  '',
].join("\n");

const floor = paint(source,cells);
const ground = {width:floor.width,height:floor.height,data:Buffer.from(floor.data)};
scenery(ground,source,cells,false);
scenery(floor,source,cells,true);
const small = new PNG({width:N,height:N});
for(let y=0;y<N;++y) {
  for(let x=0;x<N;++x) {
    const at=(y*N+x)*4;
    for(let c=0;c<3;c++) {
      let sum=0;
      for(let i=0;i<PX;i++) for(let j=0;j<PX;j++) sum+=floor.data[((y*PX+i)*floor.width+x*PX+j)*4+c];
      small.data[at+c]=Math.round(sum/(PX*PX));
    }
    small.data[at+3]=255;
  }
}
function asset(filename,bytes) {
  const output=path.join(ROOT,filename);
  if(verify) {
    assert(fs.readFileSync(output).equals(bytes), "Different bake: "+filename);
  } else {
    fs.mkdirSync(path.dirname(output),{recursive:true});
    fs.writeFileSync(output,bytes);
  }
  console.log(verify?"Verified":"Baked",filename,bytes.length);
}
asset("scenes/trilane/valley.tres",Buffer.from(atlas));
asset("Sprites/Trilane/Valley.png",indexed(ground));
asset("Sprites/Trilane/Map.png",indexed(small));
console.log("Reachable cells:",cells.filter(x=>x>0).length,"Landmarks:",towers.length,"towers and",bases.length,"bases");
