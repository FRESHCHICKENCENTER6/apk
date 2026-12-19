class RingMonitorState {
  const RingMonitorState({
    this.serviceRunning = false,
    this.monitorEnabled = true,
    this.ringEnabled = true,
    this.isRinging = false,
    this.ringingOrderIds = const [],
    this.ringingOrderSummary = '',
    this.unacceptedOrderIds = const [],
    this.hasNotifPermission = true,
    this.isBatteryIgnored = true,
    this.canUseFullScreenIntent = true,
    this.alarmVolumeZero = false,
    this.lastError,
  });

  final bool serviceRunning;
  final bool monitorEnabled;
  final bool ringEnabled;
  final bool isRinging;
  final List<String> ringingOrderIds;
  final String ringingOrderSummary;
  final List<String> unacceptedOrderIds;
  final bool hasNotifPermission;
  final bool isBatteryIgnored;
  final bool canUseFullScreenIntent;
  final bool alarmVolumeZero;
  final String? lastError;

  RingMonitorState copyWith({
    bool? serviceRunning,
    bool? monitorEnabled,
    bool? ringEnabled,
    bool? isRinging,
    List<String>? ringingOrderIds,
    String? ringingOrderSummary,
    List<String>? unacceptedOrderIds,
    bool? hasNotifPermission,
    bool? isBatteryIgnored,
    bool? canUseFullScreenIntent,
    bool? alarmVolumeZero,
    String? lastError,
  }) {
    return RingMonitorState(
      serviceRunning: serviceRunning ?? this.serviceRunning,
      monitorEnabled: monitorEnabled ?? this.monitorEnabled,
      ringEnabled: ringEnabled ?? this.ringEnabled,
      isRinging: isRinging ?? this.isRinging,
      ringingOrderIds: ringingOrderIds ?? this.ringingOrderIds,
      ringingOrderSummary: ringingOrderSummary ?? this.ringingOrderSummary,
      unacceptedOrderIds: unacceptedOrderIds ?? this.unacceptedOrderIds,
      hasNotifPermission: hasNotifPermission ?? this.hasNotifPermission,
      isBatteryIgnored: isBatteryIgnored ?? this.isBatteryIgnored,
      canUseFullScreenIntent: canUseFullScreenIntent ?? this.canUseFullScreenIntent,
      alarmVolumeZero: alarmVolumeZero ?? this.alarmVolumeZero,
      lastError: lastError ?? this.lastError,
    );
  }

  factory RingMonitorState.fromMap(Map<Object?, Object?> map) {
    List<String> toStringList(Object? raw) {
      if (raw is List) {
        return raw.map((e) => e.toString()).toList();
      }
      return const [];
    }

    return RingMonitorState(
      serviceRunning: map['serviceRunning'] == true,
      monitorEnabled: map['monitorEnabled'] != false,
      ringEnabled: map['ringEnabled'] != false,
      isRinging: map['isRinging'] == true,
      ringingOrderIds: toStringList(map['ringingOrderIds']),
      ringingOrderSummary: (map['ringingOrderSummary'] ?? '').toString(),
      unacceptedOrderIds: toStringList(map['unacceptedOrderIds']),
      hasNotifPermission: map['hasNotifPermission'] != false,
      isBatteryIgnored: map['isBatteryIgnored'] != false,
      canUseFullScreenIntent: map['canUseFullScreenIntent'] != false,
      alarmVolumeZero: map['alarmVolumeZero'] == true,
      lastError: map['lastError']?.toString(),
    );
  }
}
