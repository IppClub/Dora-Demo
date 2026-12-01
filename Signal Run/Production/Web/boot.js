(async () => {
 const button=document.getElementById('launch'), cover=document.getElementById('cover');
 function failure(message){
   document.getElementById('cover').hidden=true;
   window.doraSetState('faulted',String(message?.message||message));
 }
 try {
   const input=document.getElementById('resources'), records=JSON.parse(input.textContent), files=new Map();
   input.remove();
   const manifest=JSON.parse(document.getElementById('game-manifest').textContent);
   for (const name of Object.keys(records)) {
     const compressed=Uint8Array.from(atob(records[name]),c=>c.charCodeAt(0));
     delete records[name];
     const raw=new Uint8Array(await new Response(new Blob([compressed]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
     files.set(name,raw);
   }
   Module.wasmBinary=files.get('dora-player-runtime.wasm');
   Module.getPreloadedPackage=()=>files.get('dora-player-runtime.data').buffer;
   Module.doraSnapshot={manifest,files:manifest.files.map(f=>({path:f.path,bytes:files.get(f.url)}))};
   Module.doraStorageId='html-dora-signal-run-jazz-v2';
   const cart=manifest.files.find(f=>f.path==='Cartridge/GrooveRider.tic');
   const tic=await createSignalTIC({wasmBinary:files.get('signal-tic-core.wasm'),cart:files.get(cart.url)});
   const urls={};
   for(const [name,mime] of [['dora-audio-mixer.wasm','application/wasm']]) {
     urls[name]=URL.createObjectURL(new Blob([files.get(name)],{type:mime}));
   }
   urls['audio-worklet.js']='data:text/javascript;base64,'+btoa(String.fromCharCode(...files.get('audio-worklet.js')));
   Module.locateFile=name=>urls[name]||new URL(name,location.href).href;
   const initialized=Module.onRuntimeInitialized;
   Module.onRuntimeInitialized=()=>{installGrooveDisk(Module.FS,tic);files.clear();delete Module.wasmBinary;delete Module.doraSnapshot;delete Module.getPreloadedPackage;initialized?.()};
   window.addEventListener('dora-statechange',e=>{
     if(e.detail.state==='running'){ cover.hidden=true;Module.canvas.focus({preventScroll:true});Module.doraAudio?.resume?.()}
     if(e.detail.state==='faulted')cover.hidden=true;
   });
   const unlock=()=>{window.DoraWebPlatform?.unlockAudio?.();Module.doraAudio?.resume?.()};
   for (const ev of ['pointerdown','keydown']) window.addEventListener(ev,unlock,{passive:true});
   button.disabled=false;button.textContent='▶　开始飞行';
   function start(){
     if(button.disabled)return;button.disabled=true;button.textContent='正在启动…';
     unlock();
     const runtime=document.createElement('script');const js=new TextDecoder().decode(files.get('dora-player-runtime.js'));
     // This player revision resolves its two Worklet resources relative to its script.
     // Point those resource URLs at their embedded copies in the single-file edition.
     runtime.textContent=js.replace('new URL("dora-audio-mixer.wasm",base)','Module.locateFile("dora-audio-mixer.wasm")').replace('new URL("audio-worklet.js",base)','Module.locateFile("audio-worklet.js")');runtime.onerror=()=>failure('Dora 运行时加载失败');document.body.appendChild(runtime)
   }
   button.addEventListener('click',start);
   window.addEventListener('keydown',e=>{if(!cover.hidden&&!button.disabled&&(e.code==='Enter'||e.code==='Space')){e.preventDefault();start()}});
 } catch(e) { failure(e); }
})();
