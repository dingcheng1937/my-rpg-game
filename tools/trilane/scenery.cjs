// Static sprite pass in ground-depth order. Reuse the project's pixel art.
const fs = require("node:fs");
const path = require("node:path");
const { PNG } = require("pngjs");
const { ROOT, tree, N } = require("./source.cjs");
const { hash, PX } = require("./ground.cjs");

function treeStyle(t) {
  const winter=t.kind[0]==="N";
  const red=winter && (t.variant%3===1 || t.kind==="NTtc");
  const style=red?3:(winter?2:(t.variant%4===0?0:1));
  return [t.x,t.y,style,Math.round(30*t.scale)+(red?3:2)];
}

function scenery(canvas, source, clearance, drawCanopy) {
  function sheet(name) {
    return PNG.sync.read(fs.readFileSync(path.join(ROOT,"Sprites/Backgrounds/Tilesets/Tileset"+name+".png")));
  }
  const nature = sheet("Nature"), towers = sheet("Towers"), houses = sheet("House");
  const {width, data} = canvas;
  function ink(x,y,r,g,b,a=1) {
    if(x<0 || y<0 || x>=width || y>=width) return;
    const j=(x+y*width)*4;
    data[j] = Math.min(255, r*a + data[j]*(1-a));
    data[j+1] = Math.min(255, g*a + data[j+1]*(1-a));
    data[j+2] = Math.min(255, b*a + data[j+2]*(1-a));
  }
  function oval(x,y,w,h,c,alpha=1,blur=false) {
    for(let v=-h;v<=h;v++) for(let u=-w;u<=w;u++) {
      const d=1-(u*u)/(w*w)-(v*v)/(h*h);
      if(d>0) ink(x+u,y+v,c[0],c[1],c[2],alpha*(blur?d:1));
    }
  }
  function sprite(sheet, sx,sy,sw,sh, x,y,w, tint=[1,1,1], flip=false) {
    const h=Math.round(sh*w/sw), left=x-(w>>1), top=y-h;
    for(let v=0;v<h;v++) {
      const row=sy+Math.floor(v*sh/h);
      for(let u=0;u<w;u++) {
        const col=sx+Math.floor((flip?w-u-1:u)*sw/w);
        const k=(row*sheet.width+col)*4;
        if(sheet.data[k+3]) ink(left+u,top+v,sheet.data[k]*tint[0],sheet.data[k+1]*tint[1],
          sheet.data[k+2]*tint[2],sheet.data[k+3]/255);
      }
    }
  }
  const shadow=[13,26,40];
  const a = source.objects.concat(source.landmarks).sort((l,r)=>l.y-r.y);
  // Scatter small blades, flowers and stones away from the steep faces.
  for (let k=0;k<74000;k++) {
    const x=Math.floor(hash(93,k)*width), y=Math.floor(hash(k,756)*width);
    if(!clearance[Math.floor(y/PX)*N+Math.floor(x/PX)])continue;
    const i=(y*width+x)*4;
    const r=data[i], g=data[i+1], b=data[i+2], seed=hash(k,561);
    if(g>r+8 && g>b+8) {
      if(seed>.964) {
        const col=[0,1,4,5,7,9][Math.floor(hash(k,147)*6)];
        sprite(nature,16*col,160,16,16,x,y,9+Math.floor(5*hash(k,46)),[.82,.87,.9]);
      } else {
        for(let j=0;j<3;j++) {
          const dx=x+3*j, dy=y+Math.floor(hash(x+j,y)*3);
          ink(dx,dy,25,63,45,.4);
          for(let m=1;m<=1+Math.round(seed*3);m++) ink(dx+(m>2?j-1:0),dy-m,r+34,g+30,b+8,.73);
        }
      }
    } else if(b<g+7 && seed>.34) {
      const span=seed>.84?2:1;
      oval(x+1,y+1,span+1,1,shadow,.29);
      oval(x,y,span,1,[193,178,141],.6);
    }
  }
  for(const t of a) {
    const x=Math.round(t.x*PX), y=Math.round(t.y*PX);
    if(tree.has(t.kind)) {
      oval(x+5,y,30,22,shadow,.62,true);
    } else if(!t.scale) {
      const big = ["tree","throne"].includes(t.kind);
      const w = big?47:23;
      oval(x+4,y,w+10,w,shadow,.68,true);
      oval(x,y,w,w-5,[67,62,60],1);
      oval(x,y-2,w-1,w-6,[180,158,115]);
      oval(x,y-2,w-3,w-8,[115,104,89]);
      oval(x+3,y-2,w-4,w-9,shadow,.55,true);
    }
  }
  for(const t of a) {
    const x=Math.round(t.x*PX), y=Math.round(t.y*PX);
    const k=t.kind, seed=hash(x,y), flip=seed>.5;
    if(tree.has(k)) {
      const [,,style,w] = treeStyle(t);
      const bright=.82+((t.x*93+t.y*17)%13)/50;
      const tint=style===2?[bright*.86,bright*.72,bright*1.39]:[bright*.76,bright*.93,bright*1.08];
      oval(x,y,11,5,shadow,.52);
      oval(x,y-2,6,4,[73,51,45]);
      oval(x,y-4,5,2,[148,106,68]);
      if(!drawCanopy) continue;
      if(style===3) sprite(nature,64,0,32,32,x,y+3,w,[1.13,.96,1.15]);
      else sprite(nature,32*Math.min(1,style),0,32,32,x,y+4,w,tint);
    } else if(k==="CRrk" || k==="ARrk" || k==="YTlb" || k==="YTpb") {
      if(k[0]==="Y" && source.blocks[Math.floor(t.y)*N+Math.floor(t.x)])continue;
      sprite(nature,288,128,32,32,x,y+5,k[0]==="Y"?22:28,[.88,.95,1.1],flip);
    } else if(k==="watch" || k==="spire") {
      const west=k==="watch";
      const glow=west?[115,247,229]:[255,112,59];
      sprite(towers,west?256:320,west?64:32,32,32,x,y+13,72,west?[.97,1,1.07]:[1,.8,.86]);
      oval(x,y-52,19,18,glow,.4,true);
      oval(x,y-52,5,6,glow);
      oval(x-1,y-54,2,3,[255,255,212]);
    } else if(k==="throne" || k==="tree") {
      if(k==="tree") {
        for(const side of [-1,1]) {
          for(let j=0;j<8;j++) {
            oval(x+j*side*4,y+12+j,11-j,7-(j>>1),[62,43,47]);
            oval(x+j*side*4,y+10+j,9-j,5-(j>>1),[138,93,59]);
          }
        }
        oval(x,y,17,22,[80,51,45]);
        oval(x-4,y,9,20,[155,101,56]);
        sprite(nature,0,32,64,48,x,y+14,158,[.85,1.12,1.3]);
        for (let i=0;i<36;i++) {
          const dx=Math.floor(hash(x,i)*112)-56, dy=-45-Math.floor(hash(y,i)*44);
          oval(x+dx,y+dy,3,3,[198,255,213],.98,true);
        }
      } else {
        for (const side of [-1,1]) sprite(towers,320,64,32,32,x+side*31,y+3,82,[.65,.93,1.8],side<0);
        sprite(towers,320,64,32,32,x,y+26,125,[.75,1.08,1.78]);
        oval(x,y-67,40,47,[70,208,255],.58,true);
      }
    } else if(k==="pool" || k==="ziggurat" || k==="spring") {
      if(k==="ziggurat") sprite(towers,224,0,32,32,x,y+6,42,[.93,.77,1.1],flip);
      else {
        oval(x,y-5,14,12,[218,205,159]);
        oval(x,y-6,12,10,[50,113,143]);
        oval(x,y-7,9,6,[76,204,200]);
        oval(x-3,y-9,4,2,[205,247,252]);
      }
    } else if(k==="crypt" || k==="hall" || k==="shop") {
      if(k==="crypt") sprite(towers,288,32,32,32,x,y+12,59,[.8,.77,1.1],flip);
      else sprite(houses,0,0,64,64,x,y+10,k==="shop"?40:58,k==="shop"?[.7,1,1.1]:[1,1,.94],flip);
    } else if(k==="ZPfw" || k==="ZPsh" || k==="D00B" || k==="APms") {
      sprite(nature,16*(k==="ZPfw"?4:9),160,16,16,x,y,Math.round(14*t.scale),[.82,.88,.97],flip);
    } else if(!k.startsWith("Y")) {
      sprite(nature,240,288,16,16,x,y,Math.round(12*t.scale),[.97,.96,1.15],flip);
    }
  }
}
module.exports = {scenery,treeStyle};
