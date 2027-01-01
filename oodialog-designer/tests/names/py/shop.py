"""total: a module"""
rate = 2
class Shop:
    def __init__(self, items=None):
        self.items = items or []
    @property
    def total(self): return total(self.items) * rate
    def add(self, thing):
        self.items.append(thing); return self
def total(items): return sum(items)
def helper(amount, by=2): return amount * by
