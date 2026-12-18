import 'package:flutter/foundation.dart';

import '../../../data/models/area_model.dart';
import '../../../data/repositories/admin_repository.dart';

class AreasViewModel extends ChangeNotifier {
  AreasViewModel({required AdminRepository repository})
      : _repository = repository;

  final AdminRepository _repository;

  List<AreaModel> _regularAreas = const [];
  List<AreaModel> get regularAreas => _regularAreas;

  AreaModel? _otherArea;
  AreaModel? get otherArea => _otherArea;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> loadAreas() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final all = await _repository.getAreas();
      AreaModel? foundOther;
      final regular = <AreaModel>[];
      for (final a in all) {
        if (a.isOtherArea) {
          foundOther ??= a;
        } else {
          regular.add(a);
        }
      }
      _otherArea = foundOther;
      _regularAreas = regular;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveOtherAreaCharge({
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    await _repository.saveOtherAreaCharge(
      existing: _otherArea,
      freeDelivery: freeDelivery,
      deliveryCharge: deliveryCharge,
    );
    await loadAreas();
  }

  Future<void> addArea({
    required String name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    await _repository.addArea(
      name: name,
      freeDelivery: freeDelivery,
      deliveryCharge: deliveryCharge,
    );
    await loadAreas();
  }

  Future<void> editArea(
    String id, {
    required String name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    await _repository.editArea(
      id,
      name: name,
      freeDelivery: freeDelivery,
      deliveryCharge: deliveryCharge,
    );
    await loadAreas();
  }

  Future<void> makeAreaFree(String id) async {
    await _repository.makeAreaFree(id);
    await loadAreas();
  }

  Future<void> deleteArea(String id) async {
    await _repository.deleteArea(id);
    await loadAreas();
  }
}
