// Indexed PNG keeps a large, flat pixel-art atlas small without dither noise.
// Subdivide the highest-variance axis of the colour cloud at its weighted mean.
const {deflateSync,crc32} = require("node:zlib");

function indexed(image) {
  const {width,height,data} = image;
  const histogram = Array(32768);
  const key = i => (data[i]>>3)*1024 + (data[i+1]>>3)*32 + (data[i+2]>>3);
  for(let i=0;i<data.length;i+=4) {
    const id = key(i);
    const sample = histogram[id] ??= [0,0,0,0];
    for(let c=0;c<3;c++) sample[c] += data[i+c];
    sample[3]++;
  }
  function box(samples) {
    const mean = [0,0,0], variance = [0,0,0];
    let weight = 0;
    for(const p of samples) {
      weight += p[3];
      for(let c=0;c<3;c++) mean[c] += p[c];
    }
    for(let c=0;c<3;c++) mean[c] /= weight;
    for(const p of samples) {
      for(let c=0;c<3;c++) variance[c] += p[3]*(p[c]/p[3]-mean[c])**2;
    }
    const error = Math.max(...variance);
    return {samples,mean,error,axis:variance.indexOf(error)};
  }
  const boxes = [box(histogram.filter(Boolean))];
  while(boxes.length<256) {
    boxes.sort((a,b)=>a.error-b.error);
    const {samples,mean,axis} = boxes.pop();
    const left = [], right = [];
    for(const p of samples) (p[axis]/p[3]<mean[axis]?left:right).push(p);
    boxes.push(box(left),box(right));
  }
  const palette = Buffer.alloc(256*3);
  boxes.forEach(({samples,mean},index)=>{
    for(let c=0;c<3;c++) palette[index*3+c]=Math.round(mean[c]);
    for(const p of samples) p[4]=index;
  });
  const rows = Buffer.alloc(height*(width+1));
  for(let i=0,j=0;i<height;i++) {
    j++; // PNG filter type 0
    for(let x=0;x<width;x++) rows[j++]=histogram[key((i*width+x)*4)][4];
  }
  function chunk(name,bytes) {
    const result = Buffer.alloc(bytes.length+12);
    result.writeUInt32BE(bytes.length,0);
    result.write(name,4,4,"ascii");
    bytes.copy(result,8);
    result.writeUInt32BE(crc32(result.subarray(4,-4)),result.length-4);
    return result;
  }
  const header=Buffer.alloc(13);
  header.writeUInt32BE(width,0);
  header.writeUInt32BE(height,4);
  header[8]=8;
  header[9]=3;
  return Buffer.concat([Buffer.from("89504e470d0a1a0a","hex"),chunk("IHDR",header),
    chunk("PLTE",palette),chunk("IDAT",deflateSync(rows,{level:9})),chunk("IEND",Buffer.alloc(0))]);
}
module.exports = {indexed};
