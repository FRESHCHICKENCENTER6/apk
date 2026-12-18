class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.price,
    required this.active,
    required this.imageUrl,
  });

  final String id;
  final String name;
  final String unit;
  final double price;
  final bool active;
  final String imageUrl;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final priceRaw = json['price'];
    final parsedPrice = priceRaw is num
        ? priceRaw.toDouble()
        : double.tryParse(priceRaw?.toString() ?? '') ?? 0.0;
    return ProductModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString().trim(),
      unit: (json['unit'] ?? 'kg').toString().trim(),
      price: parsedPrice,
      active: json['active'] != false,
      imageUrl: (json['image_url'] ?? '').toString().trim(),
    );
  }
}
