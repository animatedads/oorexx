import java.util.*;
import java.util.function.*;
public class Main {
  static int count, other = 2;
  interface Priced { int price(); default int twice() { return price() * 2; } }
  enum Kind { SMALL(1), LARGE(2); final int n; Kind(int n) { this.n = n; } int size2() { return n * 10; } }
  record Point(int x, int y) { int sum() { return x + y; } }
  static class Item implements Priced { private final int price; Item(int price) { this.price = price; } public int price() { return price; } }
  static <T> T first(final List<T> all, int... more) { for (int m : more) { count += m; } return all.get(0); }
  public static void main(String[] args) throws Exception {
    Shop shop = new Shop(3); Van van = new Van(4, "red");
    List<Integer> xs = new ArrayList<>(List.of(1, 2, 3));
    int sum = xs.stream().map(q -> q + other).filter((a) -> { int c = a; return c > 3; }).mapToInt(Integer::intValue).sum();
    BiFunction<Integer, Integer, Integer> plus = (a, b) -> a + b;
    System.out.println(shop.total() + " " + van.total() + " " + sum + " " + plus.apply(1, 2) + " " + van.colour);
    System.out.println(first(xs, 1, 2) + count + Kind.LARGE.size2() + new Point(1, 2).sum() + new Item(5).twice());
    for (Kind k : Kind.values()) switch (k) { case SMALL: System.out.println("small"); break; case LARGE: System.out.println(k.n); }
    try { Object o = null; o.toString(); } catch (NullPointerException | IllegalStateException e) { System.out.println("npe"); } finally { count = 0; }
    Priced p = new Priced() { public int price() { return other; } }; System.out.println(p.twice() + Shop.made);
    int[] table = { 1, 2 }; for (int i = 0; i < table.length; i++) table[i] += i; System.out.println(table[1] + (sum > 0 ? sum : other));
  }
}
