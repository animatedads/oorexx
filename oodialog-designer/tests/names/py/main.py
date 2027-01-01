from shop import Shop as Store, rate, total as tt
import shop, os.path as op
from shop import helper
LIMIT = 10
count = 0
class Van(Store):
    wheels = 4
    spare = wheels + 1
    def __init__(self, items=None, *rest, colour="red", **more):
        super().__init__(items)
        self.colour, self.rest = colour, rest
        self.more = more
        self.till = Store([1])
    def add(self, item, qty=1):
        total = qty * LIMIT
        count = [total for total in range(3) if total > 1] + [total]
        print(f"added {item!r:>10} {total:{qty}} {{total}}", self.total, count, f'{self.total + qty}')
        return super().add(item)
    def both(self): return self.till.total + self.total
    @staticmethod
    def make(colour): return Van([1, 2], 9, colour=colour, size=3)
    def __repr__(self): return f"Van({self.colour}, {self.more['size']})"
def total(a, b=LIMIT, *, c=0):
    global LIMIT, count
    LIMIT = a; count += 1
    x = 1
    try:
        with open(op.join("no", "such")) as f: x = f.read()
    except OSError as e: print(type(e).__name__)
    def inner():
        nonlocal x
        x = x + 1; return a
    return inner() + x + b + c + rate
v = Van.make("blue")
v.add(5, qty=2); print(v, v.total, v.both(), v.wheels, Van.spare)
print(total(1, b=2), total(1, 2, c=3), count, LIMIT, tt([1, 2]), shop.total([3]), shop.rate)
for i, (j, k) in enumerate([(1, 2), (3, 4)]): print(i, j, k)
g = lambda q, w=1: q + w
print(g(1, w=2), helper(amount=3), {i: k for i, k in zip("ab", (1, 2))}, i, sorted([3, 1], key=lambda i: -i))
if (n := len(v.items)) > 2: print(n)
print(*[y for x in [[1], [2]] for y in x], "total", Store.make if hasattr(Store, "make") else "none")
