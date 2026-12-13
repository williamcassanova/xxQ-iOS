'use strict';
const $=id=>document.getElementById(id);
let slot=1,token='',buttons=0,axes=[0,0,0,0],busy=false,epoch=0,queue=[];
const pressed=new Map(),sticks=new Map();
async function post(path,obj){const r=await fetch(path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(obj),cache:'no-store'});const data=await r.json();if(!r.ok)throw Error(data.error||'Connection error');return data;}
function show(which){if(which!=='pad')layoutLeave();for(const id of ['join','pad','monitor'])$(id).hidden=id!==which;if(which==='pad')layoutEnter();else{clearVideo();stopAudio();}}
function reset(){pressed.clear();sticks.clear();buttons=0;axes=[0,0,0,0];queue=[];document.querySelectorAll('.active').forEach(e=>e.classList.remove('active'));document.querySelectorAll('.stick i').forEach(e=>e.style.transform='');}
function fail(message){epoch++;token='';busy=false;reset();$('status').textContent='Offline';$('receiver').textContent='iPhone: offline';$('error').textContent=message;show('join');}
function enqueue(){if(!token)return;if(queue.length>=20)queue.shift();queue.push({buttons,axes:axes.slice()});flush();}
async function flush(){if(!token||busy)return;busy=true;const e=epoch,t=token;const data=queue.shift()||{buttons,axes:axes.slice()};try{const start=performance.now();await post('/input',{slot,token:t,...data});if(e===epoch)$('status').textContent='P'+slot+' · '+Math.round(performance.now()-start)+' ms';}catch(err){if(e===epoch)fail(err.message||'Connection lost');}finally{if(e===epoch){busy=false;if(queue.length)flush();}}}
document.querySelectorAll('[data-join]').forEach(el=>{if(el.dataset.join==='monitor'){el.remove();return;}el.addEventListener('click',async()=>{if(busy||token)return;const pin=$('pin').value.trim();if(!/^\d{6}$/.test(pin)){$('error').textContent='Masukkan PIN 6 digit.';return;}busy=true;slot=Number(el.dataset.join);try{const m=await post('/join',{pin,slot});token=m.token;epoch++;reset();$('player').textContent='P'+slot;$('receiver').textContent='iPhone: online';$('error').textContent='';show('pad');}catch(e){$('error').textContent=e.message;}finally{busy=false;flush();}});});
function clear(){reset();enqueue();}
function recompute(){buttons=0;for(const bit of pressed.values())buttons|=1<<bit;enqueue();}
function leave(){const t=token;token='';epoch++;busy=false;reset();if(t)post('/leave',{slot,token:t}).catch(()=>{});show('join');$('status').textContent='Offline';}
$('disconnect').onclick=leave;$('back').onclick=leave;
document.querySelectorAll('[data-bit]').forEach(el=>{const end=e=>{if(!pressed.has(e.pointerId))return;pressed.delete(e.pointerId);if(![...pressed.values()].includes(Number(el.dataset.bit)))el.classList.remove('active');recompute();};el.addEventListener('pointerdown',e=>{if(layoutEditing)return;e.preventDefault();el.setPointerCapture(e.pointerId);pressed.set(e.pointerId,Number(el.dataset.bit));el.classList.add('active');recompute();});for(const t of ['pointerup','pointercancel','lostpointercapture'])el.addEventListener(t,end);});
document.querySelectorAll('.stick').forEach(el=>{function move(e){const i=Number(el.dataset.axis);if(sticks.get(i)!==e.pointerId)return;const r=el.getBoundingClientRect(),radius=r.width*.35;let x=(e.clientX-r.left-r.width/2)/radius,y=(e.clientY-r.top-r.height/2)/radius;const n=Math.hypot(x,y);if(n>1){x/=n;y/=n;}if(n<.09)x=y=0;axes[i]=x;axes[i+1]=y;el.firstElementChild.style.transform='translate('+x*radius+'px,'+y*radius+'px)';}
el.addEventListener('pointerdown',e=>{const i=Number(el.dataset.axis);if(layoutEditing||sticks.has(i))return;e.preventDefault();sticks.set(i,e.pointerId);el.setPointerCapture(e.pointerId);move(e);enqueue();});el.addEventListener('pointermove',move);for(const t of ['pointerup','pointercancel','lostpointercapture'])el.addEventListener(t,e=>{const i=Number(el.dataset.axis);if(sticks.get(i)!==e.pointerId)return;sticks.delete(i);axes[i]=axes[i+1]=0;el.firstElementChild.style.transform='';enqueue();});});
window.addEventListener('blur',clear);document.addEventListener('visibilitychange',()=>{if(document.hidden)clear();});window.addEventListener('pagehide',()=>{if(token)navigator.sendBeacon('/leave',new Blob([JSON.stringify({slot,token})],{type:'application/json'}));});document.addEventListener('contextmenu',e=>e.preventDefault());
$('full').onclick=async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else{await document.documentElement.requestFullscreen?.();await screen.orientation?.lock?.('landscape');}}catch{}};
// Independent video request loop; frame tokens share the controller session.
let frameURL='',videoBusy=false,videoOn=true,crop=0;
const crops=['full','top','bottom','left','right'];
function clearVideo(){if(frameURL)URL.revokeObjectURL(frameURL);frameURL='';$('video').removeAttribute('src');$('video').classList.remove('ready');$('videoStatus').hidden=false;}
$('videoToggle').onclick=()=>{videoOn=!videoOn;$('videoToggle').textContent=videoOn?'Video':'Video off';if(!videoOn){clearVideo();$('videoStatus').textContent='Controller only';}};
$('cropToggle').onclick=()=>{crop=(crop+1)%crops.length;$('screen').dataset.crop=crops[crop];$('cropToggle').textContent=crops[crop];};
$('opacityToggle').onclick=()=>{$('pad').classList.toggle('faint');};
async function videoTick(){
    if(!token||!videoOn||videoBusy||document.hidden)return;
    videoBusy=true;const e=epoch;
    try{
        const r=await fetch('/frame',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({slot,token}),cache:'no-store'});
        if(e!==epoch||!videoOn)return;
        if(r.status===409){clearVideo();$('videoStatus').textContent='Enable Share screen on iPhone';return;}
        if(!r.ok)throw Error('Video unavailable');
        const blob=await r.blob();if(e!==epoch||!videoOn)return;
        const next=URL.createObjectURL(blob),old=frameURL;frameURL=next;
        $('video').src=next;$('video').classList.add('ready');$('videoStatus').hidden=true;
        if(old)URL.revokeObjectURL(old);
    }catch{if(e===epoch){clearVideo();$('videoStatus').textContent='Video reconnecting';}}
    finally{videoBusy=false;}
}
let audio=null,audioOn=false,audioBusy=false,audioCursor=0,audioNext=0,audioGeneration=0;
const audioNodes=new Set();
function stopAudio(){
    audioOn=false;audioGeneration++;audioCursor=0;audioNext=0;
    for(const node of audioNodes){try{node.stop();}catch{}}
    audioNodes.clear();$('audioToggle').textContent='Sound off';
    if(audio)audio.suspend().catch(()=>{});
}
$('audioToggle').onclick=async()=>{
    if(audioOn){stopAudio();return;}
    try{const C=window.AudioContext||window.webkitAudioContext;if(!C)throw Error('No audio support');audio ||= new C();await audio.resume();audioOn=true;audioCursor=0;audioNext=0;$('audioToggle').textContent='Sound on';}
    catch{$('audioToggle').textContent='Sound unavailable';}
};
async function audioTick(){
    if(!token||!audioOn||audioBusy||document.hidden||!audio)return;
    audioBusy=true;const e=epoch,g=audioGeneration;
    try{
        const r=await fetch('/audio',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({slot,token,cursor:audioCursor}),cache:'no-store'});
        if(e!==epoch||g!==audioGeneration||!audioOn)return;
        if(r.status===409){$('audioToggle').textContent='Sound waiting';return;}
        if(!r.ok)throw Error('Audio unavailable');
        const cursor=Number(r.headers.get('X-XXQ-Audio-Cursor')),data=await r.arrayBuffer();
        if(e!==epoch||g!==audioGeneration||!audioOn)return;
        audioCursor=cursor;$('audioToggle').textContent='Sound on';
        if(!data.byteLength)return;
        const view=new DataView(data),buf=audio.createBuffer(1,data.byteLength/2,24000),out=buf.getChannelData(0);
        for(let i=0;i<out.length;i++)out[i]=view.getInt16(i*2,true)/32768;
        if(audioNext<audio.currentTime || audioNext>audio.currentTime+.35)audioNext=audio.currentTime+.06;
        const node=audio.createBufferSource();node.buffer=buf;node.connect(audio.destination);
        audioNodes.add(node);node.onended=()=>audioNodes.delete(node);node.start(audioNext);audioNext+=buf.duration;
    }catch{if(e===epoch&&g===audioGeneration){audioCursor=0;$('audioToggle').textContent='Sound reconnecting';}}
    finally{audioBusy=false;}
}
document.addEventListener('visibilitychange',()=>{if(document.hidden)stopAudio();});
setInterval(audioTick,60);
setInterval(videoTick,83);
setInterval(flush,33);
