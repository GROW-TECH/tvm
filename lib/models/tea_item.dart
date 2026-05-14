class TeaItem {
  final String id; // e.g. "lemon_tea" - must match Pi keys
  final String title;
  final double price;
  final String assetImage; // asset path
  TeaItem({required this.id, required this.title, required this.price, required this.assetImage});
}
