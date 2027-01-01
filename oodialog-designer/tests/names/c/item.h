#ifndef ITEM_H
#define ITEM_H
typedef struct item { int price; struct item *next; } Item;
int total(const Item *items, int n);
#endif
