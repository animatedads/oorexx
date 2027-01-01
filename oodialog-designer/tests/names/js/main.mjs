import { rate as r, tax, Base } from './tax.mjs';
import * as taxes from "./tax.mjs";
import show, { lines } from './out.mjs';
class Shop extends Base {
  #secret = 1; static count = 0;
  items = []
  constructor(items) { super(); this.items = items; this.sum2 = 0; Shop.count++; }
  get total() { return this.items.reduce((n, item) => n + item.price * tax, this.#secret); }
  add(item, { qty = 1, note: n } = {}) {
    for (const x of [item]) { let total = x.price; total += qty; this.items.push({ price: total, n }); }
    const f = function total(k) { return k ? total(k - 1) : this?.sum2 ?? 7; };
    return `sum ${this.total} and ${f(2) + qty} ${n}`;
  }
  twice() { const { total, items: list } = { total: this.total, items: this.items }; return total * 2 + list.length; }
}
function total(a, b) {
  var c = a + b
  let d = c, e = [c, d]
  return { total, c, d: e }
}
const s = new Shop([{ price: 2 }]), api = { total() { return 1 }, rate: total(1, 2).c, both(z) { return this.total() + z; } };
show(s.total, api.total(), api.both(3), Shop.count, api.rate);
show(s.add({ price: 5 }, { qty: 3, note: 'x' }), s.twice());
try { total(1)(2) } catch (e) { show(e instanceof TypeError) }
const g = a => a + r, h = (q, [w, v]) => { return q + w - v; };
switch (s.items.length) { case 1: { let z = 1; show(z); break; } default: show(total(2, 3).d.length, g(1), h(1, [2, 3])) }
outer: for (let i = 0; i < 3; i++) { for (let j of [1, 2]) { if (i == j) continue outer; show(i, j); } }
show(taxes.rate + taxes.tax, new taxes.Base().name2, s.hello('m'), lines.length);
const res = [1, 2, 3].map((i) => ({ i, d: i * 2 })).filter(({ i, d: dd }) => i > 1 && dd > 4);
show(JSON.stringify(res.length), typeof total, s instanceof Base ? 'base' : "total");
if (r > 1) var late = r; else late = 2;
show(late, (function () { return late2; var late2 = 1; })());
