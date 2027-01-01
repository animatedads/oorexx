#include "item.h"
static int sum;
int total(const Item *items, int n) {
  for (const Item *i = items; i < items + n; i++) sum += i->price;
  return sum;
}
