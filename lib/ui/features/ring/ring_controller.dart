import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../data/models/ring_state.dart';
import '../../../data/services/ring_bridge_service.dart';

class RingController extends ChangeNotifier {
  RingController({
    required RingBridgeService bridge,
    VoidCallback? onMonitorTick,
  })  : _bridge = bridge,
        _onMonitorTick = onMonitorTick;

  final RingBridgeService _bridge;
  final VoidCallback? _onMonitorTick;
  StreamSubscription<RingMonitorState>? _sub;

  RingMonitorState _state = const RingMonitorState();
  RingMonitorState get state => _state;

  List<String> _lastUnaccepted = const [];

  Future<void> init() async {
    _state = await _bridge.getState();
    _lastUnaccepted = _state.unacceptedOrderIds;
    notifyListeners();

    _sub = _bridge.stateStream.listen((next) {
      final changedOrders = !listEquals(next.unacceptedOrderIds, _lastUnaccepted);
      _lastUnaccepted = next.unacceptedOrderIds;
      _state = next;
      notifyListeners();
      if (changedOrders) {
        _onMonitorTick?.call();
      }
    });
  }

  Future<void> setRingEnabled(bool enabled) async {
    _state = _state.copyWith(ringEnabled: enabled);
    notifyListeners();
    _state = await _bridge.setRingEnabled(enabled);
    notifyListeners();
  }

  Future<void> testRing() => _bridge.testRing();

  Future<void> scheduleDelayedTestCall({int delaySeconds = 5}) =>
      _bridge.scheduleDelayedTestCall(delaySeconds: delaySeconds);

  Future<void> silenceCurrentRing() async {
    final ids = _state.ringingOrderIds.isNotEmpty
        ? _state.ringingOrderIds
        : _state.unacceptedOrderIds;
    await _bridge.silenceCurrentRing(ids);
    _state = _state.copyWith(
      isRinging: false,
      ringingOrderIds: const [],
      ringingOrderSummary: '',
    );
    notifyListeners();
  }

  Future<void> notifyOrderAccepted(String orderId) async {
    final nextRinging = _state.ringingOrderIds.where((id) => id != orderId).toList();
    final nextUnaccepted = _state.unacceptedOrderIds.where((id) => id != orderId).toList();
    _state = _state.copyWith(
      isRinging: nextRinging.isNotEmpty && _state.ringEnabled,
      ringingOrderIds: nextRinging,
      ringingOrderSummary: nextRinging.isEmpty ? '' : _state.ringingOrderSummary,
      unacceptedOrderIds: nextUnaccepted,
    );
    notifyListeners();
    await _bridge.notifyOrderAccepted(orderId);
  }

  Future<void> triggerPollNow() => _bridge.triggerPollNow();

  Future<void> requestBatteryOptimization() => _bridge.requestBatteryOptimization();

  Future<void> requestFullScreenIntentPermission() =>
      _bridge.requestFullScreenIntentPermission();

  Future<void> requestNotificationPermission() async {
    final granted = await _bridge.requestNotificationPermission();
    _state = _state.copyWith(hasNotifPermission: granted);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
