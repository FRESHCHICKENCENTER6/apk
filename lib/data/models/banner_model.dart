class BannerModel {
  const BannerModel({
    required this.id,
    required this.title,
    required this.label,
    required this.sortOrder,
    required this.active,
    required this.imageUrl,
  });

  final String id;
  final String title;
  final String label;
  final int sortOrder;
  final bool active;
  final String imageUrl;

  factory BannerModel.fromJson(Map<String, dynamic> json) {
    final sortRaw = json['sort_order'];
    final sort = sortRaw is int
        ? sortRaw
        : int.tryParse(sortRaw?.toString() ?? '') ?? 0;
    return BannerModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString().trim(),
      label: (json['label'] ?? '').toString().trim(),
      sortOrder: sort,
      active: json['active'] == true,
      imageUrl: (json['image_url'] ?? '').toString().trim(),
    );
  }
}
