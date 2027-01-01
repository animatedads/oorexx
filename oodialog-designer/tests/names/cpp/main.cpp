#include <iostream>
#include <vector>
#include <string>
#include "shop.hpp"
using Ints = std::vector<int>;
namespace till { struct Point { int x = 1, y = 2; int sum() const { return x + y; } }; }
template <typename T> T largest(const std::vector<T> &all) { T best = all[0]; for (const T &one : all) if (one > best) best = one; return best; }
class Van : public Shop {
public:
  explicit Van(int wheels) : Shop(wheels), wheels(wheels), colour{"red"} { extra = total(); }
  int total() const override { return Shop::total() + wheels; }
  std::string colour;
  int extra = 0;
private:
  int wheels;
};
int Shop::total() const {
  int sum = count;
  for (const auto &item : items) { sum += item.price; }
  auto f = [&](int a) { int sum = 1; return a + sum + this->count; };
  return f(sum) + made;
}
Shop::Shop(int n) : count(n), items{} { made++; items.push_back(Item{n}); add(2); }
void Shop::add(int price) { items.push_back({price}); }
int Shop::made = 0;
static int show(const Shop &s, Shop *p, int count = 1) { std::cout << s.total() << ' ' << p->total() << ' ' << count << '\n'; return count; }
int main() {
  Van v(4); Shop s(1); Shop *u = new Shop(2);
  show(v, u); show(s, &v, 3);
  till::Point p; Ints list = {1, 5, 3};
  std::cout << p.sum() + p.x << largest(list) << largest<int>(list) << v.colour << v.extra << Shop::made << std::endl;
  for (int i = 0, j = 3; i < j; i++, j--) std::cout << i * j;
  delete u; return 0;
}
