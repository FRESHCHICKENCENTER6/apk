import '../../core/config.dart';

class AreaModel {
  const AreaModel({
    required this.id,
    required this.name,
    required this.freeDelivery,
    required this.deliveryCharge,
  });

  final String id;
  final String name;
  final bool freeDelivery;
  final double? deliveryCharge;

  static final RegExp _otherRegex = RegExp(
    r'^other(\s*\(solapur\s*city\))?$',
    caseSensitive: false,
  );

  bool get isOtherArea => _otherRegex.hasMatch(name.trim());

  double get effectiveDeliveryCharge {
    if (freeDelivery) return 0.0;
    final raw = deliveryCharge;
    if (raw != null && raw.isFinite && raw >= 0) {
      return (raw * 100).roundToDouble() / 100;
    }
    return AppConfig.defaultDeliveryFee;
  }

  bool get isEffectivelyFree => effectiveDeliveryCharge <= 0;

  factory AreaModel.fromJson(Map<String, dynamic> json) {
    final rawCharge = json['delivery_charge'];
    double? parsedCharge;
    if (rawCharge != null && rawCharge.toString().trim().isNotEmpty) {
      parsedCharge = rawCharge is num
          ? rawCharge.toDouble()
          : double.tryParse(rawCharge.toString().trim());
    }
    return AreaModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString().trim(),
      freeDelivery: json['free_delivery'] == true,
      deliveryCharge: parsedCharge,
    );
  }
}
