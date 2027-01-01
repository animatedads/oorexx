#pragma once
#include <vector>
struct Item { int price; };
class Shop {
public:
  Shop(int n);
  virtual ~Shop() = default;
  virtual int total() const;
  void add(int price);
protected:
  int count = 0;
  std::vector<Item> items;
  static int made;
  friend int main();
};
