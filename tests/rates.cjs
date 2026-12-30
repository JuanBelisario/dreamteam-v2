const assert=require('node:assert/strict')
const html=require('node:fs').readFileSync(__dirname+'/../web/index.html','utf8')
const part=html.slice(html.indexOf('function consolidated'),html.indexOf('function describe'))
const sum=new Function(part+';return consolidated')()
const r={currency:'ARS',n:150000,date:'2026-12-02'}
const rows=[r,{...r,currency:'USD',n:250},{...r,settlement:true},{...r,date:'2027-01-02'}]
assert.deepEqual(sum(rows,'2026-12',1500),{cents:350,missing:0})
assert.deepEqual(sum(rows,'2026-12'),{cents:250,missing:1})
assert.equal(sum(rows,'2027-01',1000).cents,150)
assert.equal(sum([{...r,rate:1200}],'2026-12',1500).cents,125)
assert(!html.includes('article:before'))
assert(!html.includes('id="fx"'))
for(const [,id] of html.matchAll(/\$\('([\w-]+)'\)/g)) assert(html.includes('id="'+id+'"'),id)
console.log('Monthly review checks passed')