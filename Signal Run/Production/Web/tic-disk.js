// Install a private in-memory framebuffer in the Dora player's Emscripten filesystem.
// A four-byte input command steps the cartridge synchronously before Lua reads the DDS.
function installGrooveDisk(fs, core) {
  const width=240, height=136, stride=width*4, headerBytes=128;
  const directory='/tmp/signal-run-tic', control=directory+'/controls', frame=directory+'/screen.dds';
  fs.mkdirTree(directory);
  const dds=new Uint8Array(headerBytes+stride*height);
  const header=new DataView(dds.buffer);
  const fields=[[0,0x20534444],[4,124],[8,0x100f],[12,height],[16,width],[20,stride],
    [76,32],[80,0x41],[88,32],[92,0xff],[96,0xff00],[100,0xff0000],[104,0xff000000],[108,0x1000]];
  for(const [offset,value] of fields) header.setUint32(offset,value,true);
  const signature=[17,101,213,255,73,49,201,255,211,7,83,255];
  dds.set(signature,headerBytes);
  let current=core.draw(0,0), gl,screenTexture,watched=false;
  function upload() {
    if(!screenTexture)return;
    const old=gl.getParameter(gl.TEXTURE_BINDING_2D);
    const pbo=gl.getParameter(gl.PIXEL_UNPACK_BUFFER_BINDING);
    if(pbo)gl.bindBuffer(gl.PIXEL_UNPACK_BUFFER,null);
    gl.bindTexture(gl.TEXTURE_2D,screenTexture);
    gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,width,height,gl.RGBA,gl.UNSIGNED_BYTE,current);
    gl.bindTexture(gl.TEXTURE_2D,old);
    if(pbo)gl.bindBuffer(gl.PIXEL_UNPACK_BUFFER,pbo);
    Module.doraGroove.uploads++;
  }
  function watch() {
    if(watched)return;
    gl=Module.canvas.getContext('webgl2');
    if(!gl)return;
    watched=true;
    // The seed DDS carries a unique pixel signature. Capture only that upload
    // and immediately restore the context methods. No draw/shader is intercepted.
    const originals={texImage2D:gl.texImage2D,texSubImage2D:gl.texSubImage2D};
    for(const [method,fn] of Object.entries(originals)){
      gl[method]=function(...args){
        const result=fn.apply(this,args);
        const sub=method==='texSubImage2D';
        const w=args[sub?4:3],h=args[sub?5:4],rgba=args[8],start=args[9]||0;
        if(w===width && h===height && rgba && ArrayBuffer.isView(rgba) &&
           signature.every((value,k)=>rgba[start+k]===value)){
          screenTexture=gl.getParameter(gl.TEXTURE_BINDING_2D);
          for(const name of Object.keys(originals)) gl[name]=originals[name];
          upload();
        }
        return result;
      }
    }
  }
  fs.writeFile(frame,dds);
  fs.writeFile(control,new Uint8Array(4));
  const command=fs.lookupPath(control).node;
  const original=command.stream_ops;
  command.stream_ops={...original,write(stream,buffer,offset,length,position,canOwn){
    const count=original.write(stream,buffer,offset,length,position,canOwn);
    if(position+count>=4){
      const b=command.contents;
      const frameIndex=(b[0]-48)*100+(b[1]-48)*10+b[2]-48;
      const mask=(b[3]-48)&12;
      const video=core.draw(frameIndex,mask);
      if(video.length!==stride*height)throw new Error('Invalid cartridge video frame');
      current=video;watch();upload();
      Module.doraGroove.frame=frameIndex;
      Module.doraGroove.mask=mask;
      Module.doraGroove.updates++;
    }
    return count;
  }};
  Module.doraGroove={backend:'tic80-wasm',frame:0,mask:0,updates:0,uploads:0};
}
