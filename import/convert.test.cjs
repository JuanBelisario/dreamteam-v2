const assert = require('node:assert/strict')
const convert = require('./convert.cjs')
const example = [46000,'','Juan','Ambos','gasto','Otros','ARS',100,'Pago deuda',0.5,0.5]
const item = {line:2,date:46000,payer:'a',currency:'ARS',minor:10000,note:'Pago deuda'}
for (const [name,payer,sign] of [['Juan','a',1],['Mailu','b',-1]]) {
  const r = [...example]
  r[2] = name
  const result = convert([[],r],[{...item,payer}])
  assert.equal(result.ledger[0].amount_minor,5000)
  assert.equal(result.ledger[0].kind,'settlement')
  assert.equal(result.totals.ARS.expenses,0)
  assert.equal(result.totals.ARS.after,sign*50000000)
  assert.equal(result.totals.ARS.before,result.totals.ARS.after)
  assert.equal(convert([[],r],[]).totals.ARS.expenses,10000)
}
assert.throws(()=>convert([[],example],[{...item,minor:20000}]))
assert.throws(()=>convert([[]],[item]))
console.log('Settlement conversion passed')
