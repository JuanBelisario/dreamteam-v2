// Input: unformatted Sheets rows including headers, and a private list of
// confirmed rows from that snapshot. Never infer payments from the split alone.
// Balances use 1/10000 of a minor unit; spending and transfers use minor units.
function convert(rows, confirmed) {
  const pending = new Set(confirmed.map(item=>item.line))
  const totals = {}
  const ledger = rows.slice(1).map((row, index) => {
    const line = index + 2
    const [date, , name, target, type, category, currency, amount, note, a, b] = row
    const payer = {Juan:'a', Mailu:'b'}[name]
    const minor = Math.round(amount * 100)
    const share = Math.round(a * 10000)
    if (!payer || target !== 'Ambos' || type !== 'gasto' ||
        !['ARS','USD'].includes(currency) || !Number.isInteger(date) ||
        !Number.isSafeInteger(minor) || minor <= 0 || Math.abs(minor-amount*100)>1e-6 ||
        !Number.isFinite(a) || !Number.isFinite(b) || a<0 || b<0 ||
        Math.abs(a+b-1)>1e-8 || Math.abs(share-a*10000)>1e-6)
      throw Error('Invalid row '+line)
    const payment = pending.delete(line)
    if (payment && !confirmed.some(x=>x.line===line && x.date===date && x.payer===payer && x.currency===currency && x.minor===minor && x.note===note))
      throw Error('Snapshot changed at row '+line)
    if (payment && (share !== 5000 || minor % 2 !== 0 || !/deuda/i.test(note)))
      throw Error('Review settlement at row '+line)
    const t = totals[currency] ??= {before:0, after:0, expenses:0, excluded:0, aPaid:0, bPaid:0}
    const old = minor*((payer==='a'?10000:0)-share)
    const next = payment ? minor/2*(payer==='a'?10000:-10000) : old
    if (old !== next) throw Error('Balance changed at row '+line)
    t.before += old
    t.after += next
    if (payment) {
      t.excluded += minor
      t[payer+'Paid'] += minor/2
    } else t.expenses += minor
    return {source_key:'transactions:'+line, occurred_on:new Date((date-25569)*86400000).toISOString().slice(0,10),
      kind:payment?'settlement':'expense', payer, currency, amount_minor:payment?minor/2:minor,
      category:payment?null:category, share_a_bps:payment?null:share, note:note||null, quote_id:null}
  })
  if (pending.size) throw Error('Missing confirmed rows')
  return {ledger, totals}
}
module.exports = convert
