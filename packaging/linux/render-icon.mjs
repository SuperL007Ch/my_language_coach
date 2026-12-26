import {writeFile} from 'node:fs/promises';
import {deflateSync} from 'node:zlib';
import {join} from 'node:path';

function crc32(data){
  let crc=0xffffffff;
  for(const byte of data){crc^=byte;for(let i=0;i<8;i++)crc=(crc>>>1)^((crc&1)?0xedb88320:0);}
  return (crc^0xffffffff)>>>0;
}
function chunk(type,data){
  const name=Buffer.from(type);const body=Buffer.concat([name,data]);const out=Buffer.alloc(data.length+12);
  out.writeUInt32BE(data.length,0);body.copy(out,4);out.writeUInt32BE(crc32(body),body.length+4);return out;
}
function insideRoundRect(x,y,x0,y0,x1,y1,r){
  if(x<x0||x>=x1||y<y0||y>=y1)return false;
  const cx=x<x0+r?x0+r:x>x1-r?x1-r:x;const cy=y<y0+r?y0+r:y>y1-r?y1-r:y;
  return (x-cx)**2+(y-cy)**2<=r*r;
}
function lineDistance(x,y,x1,y1,x2,y2){
  const dx=x2-x1,dy=y2-y1;const t=Math.max(0,Math.min(1,((x-x1)*dx+(y-y1)*dy)/(dx*dx+dy*dy)));
  return Math.hypot(x-(x1+t*dx),y-(y1+t*dy));
}
function polygon(x,y,points){
  let inside=false;
  for(let i=0,j=points.length-1;i<points.length;j=i++){
    const [xi,yi]=points[i],[xj,yj]=points[j];
    if(((yi>y)!==(yj>y))&&(x<(xj-xi)*(y-yi)/(yj-yi)+xi))inside=!inside;
  }
  return inside;
}
function render(size){
  const scale=size/512;const rows=[];
  const teal=[11,109,100,255],white=[255,255,255,255];
  for(let y=0;y<size;y++){
    const row=Buffer.alloc(1+size*4);let k=1;
    for(let x=0;x<size;x++){
      const xx=x/scale,yy=y/scale;
      let color=insideRoundRect(xx,yy,0,0,512,512,112)?teal:[0,0,0,0];
      const bubble=insideRoundRect(xx,yy,94,77,418,322,34)||polygon(xx,yy,[[184,322],[184,384],[258,322]]);
      if(bubble)color=white;
      const left=[[153,153],[256,165],[256,277],[153,265]];
      const right=[[256,165],[359,153],[359,265],[256,277]];
      const stroke=(pts)=>pts.some(([ax,ay],i)=>lineDistance(xx,yy,ax,ay,...pts[(i+1)%pts.length])<7.5);
      if(stroke(left)||stroke(right)||lineDistance(xx,yy,256,166,256,279)<6||lineDistance(xx,yy,130,391,382,391)<9)color=teal;
      if(color[3]){row[k++]=color[0];row[k++]=color[1];row[k++]=color[2];row[k++]=color[3];}else{k+=4;}
    }
    rows.push(row);
  }
  const header=Buffer.alloc(13);header.writeUInt32BE(size,0);header.writeUInt32BE(size,4);header[8]=8;header[9]=6;
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',header),chunk('IDAT',deflateSync(Buffer.concat(rows),{level:9})),chunk('IEND',Buffer.alloc(0))]);
}
const out=process.argv[2];if(!out)throw new Error('Usage: render-icon.mjs OUTPUT_DIRECTORY');
for(const size of [128,256,512])await writeFile(join(out,`language-coach-${size}.png`),render(size));
