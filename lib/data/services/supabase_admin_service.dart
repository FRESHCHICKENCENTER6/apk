import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

import '../../core/config.dart';
import '../models/area_model.dart';
import '../models/banner_model.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';

class AdminApiException implements Exception {
  const AdminApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class SupabaseAdminService {
  SupabaseAdminService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _restHeaders({bool write = false}) {
    return {
      'apikey': AppConfig.supabaseAnonKey,
      'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (write) 'Prefer': 'return=minimal',
    };
  }

  Uri _restUri(String pathAndQuery) =>
      Uri.parse('${AppConfig.supabaseUrl}/rest/v1/$pathAndQuery');

  Future<http.Response> _sendRest(
    String method,
    String pathAndQuery, {
    Object? body,
    bool write = false,
  }) async {
    final uri = _restUri(pathAndQuery);
    final headers = _restHeaders(write: write);
    final encoded = body == null ? null : jsonEncode(body);
    late final http.Response res;
    switch (method) {
      case 'GET':
        res = await _client.get(uri, headers: headers);
        break;
      case 'POST':
        res = await _client.post(uri, headers: headers, body: encoded);
        break;
      case 'PATCH':
        res = await _client.patch(uri, headers: headers, body: encoded);
        break;
      case 'DELETE':
        res = await _client.delete(uri, headers: headers);
        break;
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AdminApiException(_extractError(res), statusCode: res.statusCode);
    }
    return res;
  }

  String _extractError(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['hint'] ?? decoded['details'] ?? decoded['error'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString().trim();
        }
      }
    } catch (_) {}
    return 'HTTP ${res.statusCode}';
  }

  Future<List<OrderModel>> fetchOrders() async {
    final res = await _sendRest('GET', 'orders?order=created_at.desc');
    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const AdminApiException('Invalid orders payload from Supabase');
    }
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map((m) => OrderModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> updateOrderStatus(String orderId, String nextStatus) async {
    final encoded = Uri.encodeComponent(orderId);
    await _sendRest(
      'PATCH',
      'orders?id=eq.$encoded',
      write: true,
      body: {'order_status': nextStatus},
    );
  }

  Future<void> deleteOrder(String orderId) async {
    final encoded = Uri.encodeComponent(orderId);
    await _sendRest('DELETE', 'orders?id=eq.$encoded', write: true);
  }

  Future<void> deleteAllOrders() async {
    await _sendRest('DELETE', 'orders?id=not.is.null', write: true);
  }

  Future<List<String>> reconcilePendingPayments({int limit = 5}) async {
    final res = await _client.post(
      Uri.parse('${AppConfig.apiBaseUrl}/notify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'action': 'reconcile', 'limit': limit}),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return const [];
    }
    try {
      final json = jsonDecode(res.body);
      if (json is Map<String, dynamic> && json['newlyPaidOrderIds'] is List) {
        return (json['newlyPaidOrderIds'] as List<Object?>)
            .map((e) => e.toString())
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<List<ProductModel>> fetchProducts() async {
    final res = await _sendRest('GET', 'products?order=created_at.asc');
    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const AdminApiException('Invalid products payload from Supabase');
    }
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map((m) => ProductModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> createProduct({
    required String name,
    required String unit,
    required double price,
  }) async {
    await _sendRest(
      'POST',
      'products',
      write: true,
      body: {'name': name, 'unit': unit, 'price': price, 'active': true},
    );
  }

  Future<void> updateProduct(
    String id, {
    String? name,
    String? unit,
    double? price,
    bool? active,
    String? imageUrl,
  }) async {
    final payload = <String, Object?>{
      if (name != null) 'name': name,
      if (unit != null) 'unit': unit,
      if (price != null) 'price': price,
      if (active != null) 'active': active,
      if (imageUrl != null) 'image_url': imageUrl,
    };
    await _sendRest(
      'PATCH',
      'products?id=eq.${Uri.encodeComponent(id)}',
      write: true,
      body: payload,
    );
  }

  Future<void> deleteProduct(String id) async {
    await _sendRest('DELETE', 'products?id=eq.${Uri.encodeComponent(id)}', write: true);
  }

  Future<List<BannerModel>> fetchBanners() async {
    final res = await _sendRest('GET', 'banners?order=sort_order.asc');
    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const AdminApiException('Invalid banners payload from Supabase');
    }
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map((m) => BannerModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> createBanner({
    required String title,
    required String label,
    required int sortOrder,
  }) async {
    await _sendRest(
      'POST',
      'banners',
      write: true,
      body: {'title': title, 'label': label, 'sort_order': sortOrder, 'active': true},
    );
  }

  Future<void> updateBanner(
    String id, {
    bool? active,
    String? imageUrl,
  }) async {
    final payload = <String, Object?>{
      if (active != null) 'active': active,
      if (imageUrl != null) 'image_url': imageUrl,
    };
    await _sendRest(
      'PATCH',
      'banners?id=eq.${Uri.encodeComponent(id)}',
      write: true,
      body: payload,
    );
  }

  Future<void> deleteBanner(String id) async {
    await _sendRest('DELETE', 'banners?id=eq.${Uri.encodeComponent(id)}', write: true);
  }

  Future<List<AreaModel>> fetchAreas() async {
    final res = await _sendRest('GET', 'areas?select=*&order=name.asc');
    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const AdminApiException('Invalid areas payload from Supabase');
    }
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map((m) => AreaModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<void> createArea({
    required String name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    await _sendRest(
      'POST',
      'areas',
      write: true,
      body: {
        'name': name,
        'free_delivery': freeDelivery,
        'delivery_charge': deliveryCharge,
      },
    );
  }

  Future<void> updateArea(
    String id, {
    String? name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    await _sendRest(
      'PATCH',
      'areas?id=eq.${Uri.encodeComponent(id)}',
      write: true,
      body: {
        if (name != null) 'name': name,
        'free_delivery': freeDelivery,
        'delivery_charge': deliveryCharge,
      },
    );
  }

  Future<void> deleteArea(String id) async {
    await _sendRest('DELETE', 'areas?id=eq.${Uri.encodeComponent(id)}', write: true);
  }

  Future<String> uploadImageToStorage({
    required Uint8List bytes,
    required String folder,
    required String fileBaseName,
    required String extension,
    required String mimeType,
  }) async {
    final cleanExt = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final ext = cleanExt.isEmpty ? 'jpg' : cleanExt;
    final objectPath = '$folder/$fileBaseName.$ext';
    final uri = Uri.parse(
      '${AppConfig.supabaseUrl}/storage/v1/object/${AppConfig.storageBucket}/$objectPath',
    );
    final res = await _client.post(
      uri,
      headers: {
        'apikey': AppConfig.supabaseAnonKey,
        'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
        'Content-Type': mimeType,
        'Cache-Control': '3600',
        'x-upsert': 'true',
      },
      body: bytes,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AdminApiException('Storage error: ${_extractError(res)}', statusCode: res.statusCode);
    }
    return '${AppConfig.supabaseUrl}/storage/v1/object/public/${AppConfig.storageBucket}/$objectPath'
        '?t=${DateTime.now().millisecondsSinceEpoch}';
  }

  void dispose() {
    _client.close();
  }
}
