// SPDX-License-Identifier: GPL-3.0-or-later
// Stored locally per browser origin, player and screen orientation.
const LayoutModel=(()=>{
    const labels=['SELECT','L3','R3','START','L2','R2','L1','R1','△','○','×','□','▲','▶','▼','◀'];
    const names=['Select','L3','R3','Start','L2','R2','L1','R1','Triangle','Circle','Cross','Square','D-pad up','D-pad right','D-pad down','D-pad left'];
    const keys=[...labels.map((_,i)=>'b'+i),'a0','a2'];
    const clamp=(v,min,max)=>Math.max(min,Math.min(max,v));
    const numeric=(v,f,min,max)=>typeof v==='number'&&Number.isFinite(v)?clamp(v,min,max):f;
    function defaults(portrait){
        const xy=portrait?
          [[.39,.92],[.25,.92],[.75,.92],[.61,.92],[.12,.56],[.88,.56],[.31,.56],[.69,.56],[.81,.64],[.92,.72],[.81,.80],[.70,.72],[.19,.64],[.30,.72],[.19,.80],[.08,.72],[.25,.85],[.75,.85]]:
          [[.43,.88],[.27,.94],[.73,.94],[.57,.88],[.11,.15],[.89,.15],[.29,.15],[.71,.15],[.87,.33],[.94,.46],[.87,.59],[.80,.46],[.13,.33],[.20,.46],[.13,.59],[.06,.46],[.27,.76],[.73,.76]];
        return Object.fromEntries(keys.map((k,i)=>[k,{x:xy[i][0],y:xy[i][1],scale:1,alpha:0.85,visible:true,map:Number(k.slice(1))}]));
    }
    function clean(raw,portrait){
        const out=defaults(portrait),seen={a:new Set(),b:new Set()};
        for(const k of keys){
            const a=raw?.[k],v=out[k];if(!a||typeof a!=='object')continue;
            v.x=numeric(a.x,v.x,0,1);v.y=numeric(a.y,v.y,0,1);v.scale=numeric(a.scale,1,.65,1.6);v.alpha=numeric(a.alpha,.85,.15,1);
            v.visible=typeof a.visible==='boolean'?a.visible:true;
            const m=a.map,group=k[0];
            if(Number.isInteger(m)&&(group==='b'?m>=0&&m<16:m===0||m===2)&&!seen[group].has(m)){v.map=m;seen[group].add(m);}
            else v.map=null;
        }
        // Repair corrupted or partial maps without creating duplicate destinations.
        for(const group of ['a','b']){
            const list=keys.filter(k=>k[0]===group),used=new Set();
            for(const k of list){if(out[k].map===null||used.has(out[k].map))out[k].map=null;else used.add(out[k].map);}
            for(const k of list)if(out[k].map===null){const n=list.map(x=>Number(x.slice(1))).find(x=>!used.has(x));out[k].map=n;used.add(n);}
        }
        return out;
    }
    function remap(layout,key,value){
        if(!keys.includes(key)||!Number.isInteger(value)||(key[0]==='a'?![0,2].includes(value):value<0||value>15))return;
        const other=keys.find(k=>k[0]===key[0]&&layout[k].map===value);
        if(other&&other!==key)layout[other].map=layout[key].map;
        layout[key].map=value;
    }
    function point(x,y,w,h,ew,eh){
        return {x:clamp(x,Math.min(.5,ew/2/w),Math.max(.5,1-ew/2/w)),y:clamp(y,Math.min(.5,eh/2/h),Math.max(.5,1-eh/2/h))};
    }
    return {keys,labels,names,defaults,clean,remap,point,clamp};
})();
if(typeof module!=='undefined'&&module.exports)module.exports=LayoutModel;
if(typeof document!=='undefined'){
// The game input handlers stay on the same DOM nodes after reparenting.
var layoutEditing=false,layoutData=null,layoutProfile='',layoutPortrait=false,layoutSelected='b10',layoutDrag=null;
const layoutElements=new Map();
const layer=$('layoutLayer'),editor=$('layoutEditor');
for(const el of document.querySelectorAll('#pad [data-bit],#pad .stick[data-axis]')){
    const key=el.dataset.bit!==undefined?'b'+el.dataset.bit:'a'+el.dataset.axis;
    layoutElements.set(key,el);el.dataset.layoutKey=key;el.classList.add('layoutControl');layer.append(el);
}
$('pad').classList.add('customLayout');
function labelOf(key,map){return key[0]==='a'?(map===0?'Analog kiri':'Analog kanan'):LayoutModel.names[map];}
function profile(){const portrait=matchMedia('(orientation: portrait)').matches;return {portrait,key:'xxq-layout-v1-p'+slot+'-'+(portrait?'portrait':'landscape')};}
function readProfile(p){let raw=null;try{raw=JSON.parse(localStorage.getItem(p.key));}catch{}return LayoutModel.clean(raw,p.portrait);}
function loadLayout(){const p=profile();layoutPortrait=p.portrait;layoutProfile=p.key;layoutData=readProfile(p);renderLayout();}
function layoutEnter(){loadLayout();}
function layoutLeave(){if(layoutEditing)closeEditor(false);layoutDrag=null;}
function renderLayout(){
    if(!layoutData||$('pad').hidden)return;
    const r=layer.getBoundingClientRect();if(!r.width||!r.height)return;
    const unit=Math.min(r.width,r.height);
    for(const [key,el] of layoutElements){
        const v=layoutData[key],analog=key[0]==='a',wide=key[0]==='b'&&[0,3,4,5,6,7].includes(Number(key.slice(1)));
        const size=LayoutModel.clamp(unit*(analog?.21:wide?.105:.115)*v.scale,analog?48:25,analog?132:78);
        const w=wide?size*1.65:size,h=wide?size*.78:size;
        const pos=LayoutModel.point(v.x,v.y,r.width,r.height,w,h);
        el.style.setProperty('--control-x',pos.x*100+'%');el.style.setProperty('--control-y',pos.y*100+'%');
        el.style.setProperty('--control-w',w+'px');el.style.setProperty('--control-h',h+'px');el.style.setProperty('--control-alpha',v.alpha);
        el.style.fontSize=(wide?Math.max(9,h*.36):Math.max(13,h*.51))+'px';
        el.classList.toggle('layoutHidden',!v.visible);el.classList.toggle('layoutSelected',layoutEditing&&key===layoutSelected);
        if(analog){el.dataset.axis=String(v.map);el.setAttribute('aria-label',labelOf(key,v.map));}
        else{el.dataset.bit=String(v.map);el.textContent=LayoutModel.labels[v.map];el.setAttribute('aria-label',labelOf(key,v.map));}
    }
}
function refreshEditor(){
    $('layoutSelect').replaceChildren(...LayoutModel.keys.map(k=>new Option(labelOf(k,layoutData[k].map),k,k===layoutSelected,k===layoutSelected)));
    const v=layoutData[layoutSelected],analog=layoutSelected[0]==='a';
    $('layoutMapping').replaceChildren(...(analog?[0,2]:Array.from({length:16},(_,i)=>i)).map(m=>new Option(labelOf(layoutSelected,m),String(m),m===v.map,m===v.map)));
    $('layoutSize').value=Math.round(v.scale*100);$('layoutAlpha').value=Math.round(v.alpha*100);
    $('layoutSizeValue').value=$('layoutSize').value+'%';$('layoutAlphaValue').value=$('layoutAlpha').value+'%';$('layoutVisible').checked=v.visible;
    renderLayout();
}
function openEditor(){
    if(!token||layoutEditing)return;
    clear();loadLayout();layoutEditing=true;layoutDrag=null;
    $('pad').classList.add('layoutEditing');editor.hidden=false;$('editLayout').textContent='Editing';
    $('layoutMessage').textContent='Geser tombol, lalu Simpan';refreshEditor();
}
function closeEditor(save){
    if(!layoutEditing)return;
    layoutDrag=null;let saved=true;
    if(save){try{localStorage.setItem(layoutProfile,JSON.stringify(layoutData));}catch{saved=false;}}
    layoutEditing=false;editor.hidden=true;$('pad').classList.remove('layoutEditing');$('editLayout').textContent='Edit layout';
    if(!save)loadLayout();else if(profile().key!==layoutProfile)loadLayout();else renderLayout();
    clear();
    if(save&&!saved)alert('Layout aktif untuk sesi ini, tetapi browser tidak mengizinkan penyimpanan lokal.');
}
$('editLayout').onclick=()=>{if(layoutEditing)closeEditor(false);else openEditor();};
$('layoutSave').onclick=()=>closeEditor(true);
$('layoutCancel').onclick=()=>closeEditor(false);
$('layoutReset').onclick=()=>{layoutData=LayoutModel.defaults(layoutPortrait);refreshEditor();};
$('layoutSelect').onchange=e=>{layoutSelected=e.target.value;refreshEditor();};
$('layoutSize').oninput=e=>{layoutData[layoutSelected].scale=Number(e.target.value)/100;$('layoutSizeValue').value=e.target.value+'%';renderLayout();};
$('layoutAlpha').oninput=e=>{layoutData[layoutSelected].alpha=Number(e.target.value)/100;$('layoutAlphaValue').value=e.target.value+'%';renderLayout();};
$('layoutVisible').onchange=e=>{layoutData[layoutSelected].visible=e.target.checked;renderLayout();};
$('layoutMapping').onchange=e=>{LayoutModel.remap(layoutData,layoutSelected,Number(e.target.value));refreshEditor();};
layer.addEventListener('pointerdown',e=>{
    if(!layoutEditing)return;
    const el=e.target.closest('[data-layout-key]');if(!el)return;
    e.preventDefault();e.stopImmediatePropagation();
    if(layoutDrag)return;
    layoutSelected=el.dataset.layoutKey;
    const r=el.getBoundingClientRect();
    layoutDrag={id:e.pointerId,key:layoutSelected,dx:e.clientX-r.left-r.width/2,dy:e.clientY-r.top-r.height/2};
    el.setPointerCapture(e.pointerId);refreshEditor();
},true);
layer.addEventListener('pointermove',e=>{
    if(!layoutEditing||layoutDrag?.id!==e.pointerId)return;
    e.preventDefault();e.stopImmediatePropagation();
    const r=layer.getBoundingClientRect(),el=layoutElements.get(layoutDrag.key),b=el.getBoundingClientRect();
    Object.assign(layoutData[layoutDrag.key],LayoutModel.point((e.clientX-r.left-layoutDrag.dx)/r.width,(e.clientY-r.top-layoutDrag.dy)/r.height,r.width,r.height,b.width,b.height));
    renderLayout();
},true);
for(const type of ['pointerup','pointercancel','lostpointercapture'])layer.addEventListener(type,e=>{
    if(!layoutEditing)return;e.stopImmediatePropagation();if(layoutDrag?.id===e.pointerId)layoutDrag=null;
},true);
function layoutResize(){if($('pad').hidden||!layoutData)return;if(!layoutEditing&&profile().key!==layoutProfile){clear();loadLayout();}else renderLayout();}
window.addEventListener('resize',layoutResize);
if(typeof ResizeObserver!=='undefined')new ResizeObserver(layoutResize).observe(layer);
// Expose only the lifecycle hooks to the earlier gamepad script.
window.layoutEnter=layoutEnter;window.layoutLeave=layoutLeave;
}
