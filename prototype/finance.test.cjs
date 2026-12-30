const assert=require('node:assert/strict'),fs=require('node:fs')
const js=fs.readFileSync(__dirname+'/index.html','utf8').split('<script>')[1].split('</script>')[0]
new Function(js)
const {summarize,parseAmount,consolidated}=new Function(js.slice(0,js.indexOf('function render()'))+';return {summarize,parseAmount,consolidated}')()
const row={currency:'ARS',n:10000,p:0,c:0,date:'2026-12-01'}
const sum=(...items)=>summarize(items,'2026-12','ARS')
assert.equal(sum(row).balance,4000)
assert.equal(sum({...row,p:1}).balance,-6000)
assert.equal(sum(row,{...row,p:1}).balance,-2000)
assert.equal(sum({...row,j:70}).balance,3000)
assert.equal(sum({...row,for:'Juan'}).balance,0)
assert.equal(sum({...row,for:'Mailu'}).balance,10000)
assert.equal(sum({...row,j:0}).balance,10000)
assert.equal(sum(row,{...row,currency:'USD'},{...row,date:'2026-11-30'}).total,10000)
assert.deepEqual(sum(row,row,{...row,c:2}).groups,[[0,20000],[2,10000]])
assert.equal(parseAmount('1.250,50'),125050)
assert.equal(parseAmount('12.50'),1250)
assert.equal(parseAmount('-2'),0)
assert.equal(parseAmount('0'),0)
const payment={...row,settlement:true,p:1,n:4000}
assert.equal(sum(row,payment).balance,0)
assert.equal(sum(row,payment).total,10000)
assert.deepEqual(sum(row,payment).paid,[10000,0])
assert.equal(sum(row,{...payment,n:1000}).balance,3000)
assert.equal(sum({...row,p:1},{...payment,p:0,n:6000}).balance,0)
assert.equal(summarize([row,{...payment,date:'2027-01-03'}],null,'ARS').balance,0)
const data=[{...row,rate:1000},{...row,rate:2000},payment,{...row,currency:'USD'}]
assert.deepEqual(consolidated(data,'2026-12'),{cents:10015,missing:0})
assert.equal(consolidated([row],'2026-12').missing,1)
data.push({...row,date:'2027-01-01',rate:500})
assert.equal(consolidated(data,'2026-12').cents,10015)
console.log('22 checks passed')
const els={}
const mock={getElementById:id=>els[id]??={setAttribute(){},addEventListener(){},showModal(){this.open=true},close(){this.open=false},setCustomValidity(){},reportValidity(){}}}
new Function('assert','document',js+`
const e={preventDefault(){}}
$('settle').onclick()
$('payment').value='100'
$('payForm').onsubmit(e)
assert.equal(rows.at(-1).n,10000)
$('settle').onclick()
$('payForm').onsubmit(e)
assert.equal(summarize(rows,null,'ARS').balance,0)
assert.ok($('home').innerHTML.includes('background:#fff" disabled'))
`)(assert,mock)
console.log('Payment flow passed')