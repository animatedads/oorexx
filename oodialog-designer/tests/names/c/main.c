#include <stdio.h>
#include "item.h"
#define RATE 2
#define TWICE(x) ((x) * RATE + bump(1))
enum kind { SMALL, LARGE = RATE };
static int count;
static int dbl(int n) { return n * 2; }
struct shop { int count; Item *items; enum kind kind; };
struct pair { int x, y; } origin = { 1, 2 };
static int helper(Item *i, const struct shop *s, int (*cb)(int));
int bump(int by) { static int count = 5; count += by; return count; }
static int helper(Item *i, const struct shop *s, int (*cb)(int)) {
  int price = i->price, other[3] = { 0 }, *p = &price;
  for (int i = 0; i < 3; i++) other[i] = i + s->count;
  if (price > 2) { int sum = 1; price = sum + other[2]; } else price = cb(3);
again:
  if (*p < 10) { ++*p; goto again; }
  do { int by = 1; price += by; } while (price < 12);
  switch (s->kind) { case SMALL: price++; break; case LARGE: { int z = 4; price += z; } default: break; }
  return price + TWICE(other[1]) + s->items[1].price + (int)sizeof(struct shop) * 0;
}
int main(void) {
  Item items[2] = { { 1, 0 }, { .price = 7 } };
  struct shop shop = { .count = 3, .items = items, .kind = LARGE };
  struct shop *ps = &shop;
  count = total(items, 2);
  printf("%d %d %d\n", helper(&items[0], ps, dbl), count, origin.x + origin.y);
  printf("%d %s\n", (*ps).count + ps->items->price, "total");
#if defined(RATE) && RATE > 1
  printf("rate\n");
#endif
  return 0;
}
