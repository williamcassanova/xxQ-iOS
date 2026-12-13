const assert=require('node:assert/strict');
const M=require('./layout.js');
for(const portrait of [true,false]){
    let data=M.defaults(portrait);
    assert.equal(Object.keys(data).length,18);
    assert.equal(new Set(M.keys.filter(k=>k.startsWith('b')).map(k=>data[k].map)).size,16);
    assert.deepEqual([data.a0.map,data.a2.map],[0,2]);
    M.remap(data,'b10',9);
    assert.equal(data.b10.map,9);
    assert.equal(data.b9.map,10);
    M.remap(data,'a0',2);
    assert.equal(data.a0.map,2);assert.equal(data.a2.map,0);
    data.b10.visible=false;data.b10.scale=1.35;data.b10.alpha=.3;
    assert.deepEqual(M.clean(JSON.parse(JSON.stringify(data)),portrait),data);
    const repaired=M.clean({b10:{map:9,x:99,y:-12,scale:4,alpha:-2},b9:{map:9},a0:{map:2}},portrait);
    assert.equal(repaired.b10.x,1);assert.equal(repaired.b10.y,0);assert.equal(repaired.b10.scale,1.6);assert.equal(repaired.b10.alpha,.15);
    assert.equal(new Set(M.keys.filter(k=>k.startsWith('b')).map(k=>repaired[k].map)).size,16);
    assert.equal(new Set([repaired.a0.map,repaired.a2.map]).size,2);
    assert.deepEqual(M.point(-1,2,1000,500,100,100),{x:.05,y:.9});
}
assert.notDeepEqual(M.defaults(true),M.defaults(false));
console.log('PASS: 18 controls, separate orientations, mapping swaps, persisted layout, corrupt-data recovery, bounds');
