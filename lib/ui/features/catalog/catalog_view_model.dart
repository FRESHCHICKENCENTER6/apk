import 'dart:typed_data';
import 'package:flutter/foundation.dart';

import '../../../data/models/banner_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/admin_repository.dart';

enum CatalogSubTab { products, banners }

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({required AdminRepository repository})
      : _repository = repository;

  final AdminRepository _repository;

  CatalogSubTab _subTab = CatalogSubTab.products;
  CatalogSubTab get subTab => _subTab;

  List<ProductModel> _products = const [];
  List<ProductModel> get products => _products;

  List<BannerModel> _banners = const [];
  List<BannerModel> get banners => _banners;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  final Set<String> _uploadingIds = <String>{};
  bool isUploading(String id) => _uploadingIds.contains(id);

  void setSubTab(CatalogSubTab tab) {
    if (_subTab == tab) return;
    _subTab = tab;
    notifyListeners();
  }

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final prodsFuture = _repository.getProducts();
      final bansFuture = _repository.getBanners();
      _products = await prodsFuture;
      _banners = await bansFuture;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadProducts() async {
    try {
      _products = await _repository.getProducts();
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> loadBanners() async {
    try {
      _banners = await _repository.getBanners();
      _error = null;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> addProduct({
    required String name,
    required String unit,
    required double price,
  }) async {
    await _repository.addProduct(name: name, unit: unit, price: price);
    await loadProducts();
  }

  Future<void> editProduct(
    String id, {
    required String name,
    required String unit,
    required double price,
  }) async {
    await _repository.editProduct(id, name: name, unit: unit, price: price);
    await loadProducts();
  }

  Future<void> toggleProduct(ProductModel product) async {
    await _repository.toggleProductActive(product);
    await loadProducts();
  }

  Future<void> uploadProductPhoto(
    String productId,
    Uint8List bytes,
    String extension,
    String mimeType,
  ) async {
    _uploadingIds.add(productId);
    notifyListeners();
    try {
      await _repository.uploadProductPhoto(productId, bytes, extension, mimeType);
      await loadProducts();
    } finally {
      _uploadingIds.remove(productId);
      notifyListeners();
    }
  }

  Future<void> deleteProduct(String id) async {
    await _repository.deleteProduct(id);
    await loadProducts();
  }

  Future<void> addBanner({
    required String title,
    required String label,
    required int sortOrder,
  }) async {
    await _repository.addBanner(title: title, label: label, sortOrder: sortOrder);
    await loadBanners();
  }

  Future<void> toggleBanner(BannerModel banner) async {
    await _repository.toggleBannerActive(banner);
    await loadBanners();
  }

  Future<void> uploadBannerPhoto(
    String bannerId,
    Uint8List bytes,
    String extension,
    String mimeType,
  ) async {
    _uploadingIds.add(bannerId);
    notifyListeners();
    try {
      await _repository.uploadBannerPhoto(bannerId, bytes, extension, mimeType);
      await loadBanners();
    } finally {
      _uploadingIds.remove(bannerId);
      notifyListeners();
    }
  }

  Future<void> deleteBanner(String id) async {
    await _repository.deleteBanner(id);
    await loadBanners();
  }
}
