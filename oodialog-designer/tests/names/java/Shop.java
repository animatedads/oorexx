public class Shop {
  protected int count; static int made = 0;
  public Shop(int count) { this.count = count; made++; }
  public int total() { int sum = count; return sum + bonus(1); }
  protected int bonus(int by) { return by; }
}
class Van extends Shop {
  final String colour;
  Van(int count, String colour) { super(count); this.colour = colour; }
  @Override public int total() { return super.total() * 2 + count; }
  @Override protected int bonus(int by) { return by + 1; }
}
