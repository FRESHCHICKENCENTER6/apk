import 'dart:async';
import 'package:flutter/services.dart';

import '../models/ring_state.dart';

abstract class RingBridgeService {
  Stream<RingMonitorState> get stateStream;

  Future<RingMonitorState> getState();

  Future<RingMonitorState> setRingEnabled(bool enabled);

  Future<void> testRing();

  Future<void> scheduleDelayedTestCall({int delaySeconds = 5});

  Future<void> silenceCurrentRing(List<String> orderIds);

  Future<void> notifyOrderAccepted(String orderId);

  Future<void> triggerPollNow();

  Future<void> requestBatteryOptimization();

  Future<void> requestFullScreenIntentPermission();

  Future<bool> requestNotificationPermission();
}

class AndroidRingBridgeService implements RingBridgeService {
  static const MethodChannel _channel = MethodChannel('com.fcc.admin/ring');
  static const EventChannel _events = EventChannel('com.fcc.admin/ring_events');

  @override
  Stream<RingMonitorState> get stateStream {
    return _events.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return RingMonitorState.fromMap(Map<Object?, Object?>.from(event));
      }
      return const RingMonitorState();
    });
  }

  @override
  Future<RingMonitorState> getState() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getState');
      if (raw == null) return const RingMonitorState();
      return RingMonitorState.fromMap(raw);
    } catch (_) {
      return const RingMonitorState();
    }
  }

  @override
  Future<RingMonitorState> setRingEnabled(bool enabled) async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'setRingEnabled',
        {'enabled': enabled},
      );
      if (raw == null) return RingMonitorState(ringEnabled: enabled);
      return RingMonitorState.fromMap(raw);
    } catch (_) {
      return RingMonitorState(ringEnabled: enabled);
    }
  }

  @override
  Future<void> testRing() async {
    try {
      await _channel.invokeMethod<Object?>('testRing');
    } catch (_) {}
  }

  @override
  Future<void> scheduleDelayedTestCall({int delaySeconds = 5}) async {
    try {
      await _channel.invokeMethod<Object?>(
        'scheduleDelayedTestCall',
        {'delaySeconds': delaySeconds},
      );
    } catch (_) {}
  }

  @override
  Future<void> silenceCurrentRing(List<String> orderIds) async {
    try {
      await _channel.invokeMethod<Object?>('silenceCurrentRing', {'orderIds': orderIds});
    } catch (_) {}
  }

  @override
  Future<void> notifyOrderAccepted(String orderId) async {
    try {
      await _channel.invokeMethod<Object?>('notifyOrderAccepted', {'orderId': orderId});
    } catch (_) {}
  }

  @override
  Future<void> triggerPollNow() async {
    try {
      await _channel.invokeMethod<Object?>('triggerPollNow');
    } catch (_) {}
  }

  @override
  Future<void> requestBatteryOptimization() async {
    try {
      await _channel.invokeMethod<Object?>('requestBatteryOptimization');
    } catch (_) {}
  }

  @override
  Future<void> requestFullScreenIntentPermission() async {
    try {
      await _channel.invokeMethod<Object?>('requestFullScreenIntentPermission');
    } catch (_) {}
  }

  @override
  Future<bool> requestNotificationPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted == true;
    } catch (_) {
      return false;
    }
  }
}
