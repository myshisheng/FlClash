part of 'config.dart';

const List<DashboardWidget> defaultDashboardWidgets = [
  DashboardWidget.currentOutbound,
  DashboardWidget.networkSpeed,
  DashboardWidget.outboundMode,
  DashboardWidget.vpnButton,
  DashboardWidget.networkTakeover,
  DashboardWidget.socks5Exit,
  DashboardWidget.intranetIp,
  DashboardWidget.serviceStatus,
  DashboardWidget.profiles,
  DashboardWidget.proxyGroups,
  DashboardWidget.connectionStats,
];

/// The VPN switch and diagnostic cards stay addable on phones.
const List<DashboardWidget> androidDefaultDashboardWidgets = [
  DashboardWidget.currentOutbound,
  DashboardWidget.networkSpeed,
  DashboardWidget.outboundMode,
  DashboardWidget.socks5Exit,
  DashboardWidget.profiles,
  DashboardWidget.proxyGroups,
];

/// The field default keeps the shared list because it must be const.
final List<DashboardWidget> platformDefaultDashboardWidgets = system.isAndroid
    ? androidDefaultDashboardWidgets
    : defaultDashboardWidgets;

const _legacyDefaultDashboardWidgets = {
  'networkSpeed',
  'systemProxyButton',
  'tunButton',
  'outboundMode',
  'networkDetection',
  'trafficUsage',
  'intranetIp',
};

/// The run time has no replacement: it moved onto the current outbound card,
/// as did the outbound IP, whose card became the intranet one.
const _legacyDashboardWidgets = {
  'networkDetection': DashboardWidget.intranetIp,
  'outboundModeV2': DashboardWidget.outboundMode,
  'systemProxyButton': DashboardWidget.networkTakeover,
  'tunButton': DashboardWidget.networkTakeover,
  'connections': DashboardWidget.connectionStats,
  'requests': DashboardWidget.connectionStats,
  'dnsQueries': DashboardWidget.connectionStats,
  'trafficUsage': DashboardWidget.networkSpeed,
};

const _retiredDashboardWidgets = {
  'runTime',
  'overrideDnsButton',
  'overrideNtpButton',
};

const List<DashboardWidget> dashboardSlotWidgets = [
  DashboardWidget.intranetIp,
  DashboardWidget.profiles,
  DashboardWidget.serviceStatus,
  DashboardWidget.memoryInfo,
  DashboardWidget.usageToday,
];

const dashboardSlotCount = 4;

const List<DashboardWidget> defaultDashboardSlots = [
  DashboardWidget.intranetIp,
  DashboardWidget.profiles,
  DashboardWidget.serviceStatus,
  DashboardWidget.memoryInfo,
];

/// The four column grid has no hole to leave, so [dashboardSlotWidgets] fill it.
List<DashboardWidget> dashboardSlotsFromJson(List<dynamic>? dashboardSlots) {
  final byName = DashboardWidget.values.asNameMap();
  final slots = <DashboardWidget>{
    for (final name in dashboardSlots ?? const [])
      if (dashboardSlotWidgets.contains(byName[name])) byName[name]!,
    ...dashboardSlotWidgets,
  };
  return slots.take(dashboardSlotCount).toList();
}

/// Removing the exit from the new default produces the old default exactly.
Object? _readDashboardWidgets(Map<dynamic, dynamic> json, String key) {
  final saved = json[key];
  if (saved is! List || json.containsKey('dashboardLayoutVersion')) {
    return saved;
  }
  final slots = json['dashboardSlots'];
  if (slots is List &&
      !listEquals(slots, [
        for (final card in defaultDashboardSlots) card.name,
      ])) {
    return saved;
  }
  for (final defaults in [
    defaultDashboardWidgets,
    androidDefaultDashboardWidgets,
  ]) {
    final previous = [
      for (final card in defaults)
        if (card != DashboardWidget.socks5Exit) card.name,
    ];
    if (listEquals(saved, previous)) {
      return [for (final card in defaults) card.name];
    }
  }
  return saved;
}

/// The current outbound card cannot be removed: a list without it predates it.
List<DashboardWidget> dashboardWidgetsFromJson(
  List<dynamic>? dashboardWidgets,
) {
  if (dashboardWidgets == null) {
    return platformDefaultDashboardWidgets;
  }
  final byName = DashboardWidget.values.asNameMap();
  if (dashboardWidgets.contains(DashboardWidget.currentOutbound.name)) {
    return dashboardWidgets
        .map((e) => _legacyDashboardWidgets[e] ?? byName[e])
        .nonNulls
        .toSet()
        .toList();
  }
  final names = {
    for (final name in dashboardWidgets)
      name == 'outboundModeV2' ? DashboardWidget.outboundMode.name : name,
  };
  if (names.length == _legacyDefaultDashboardWidgets.length &&
      names.containsAll(_legacyDefaultDashboardWidgets)) {
    return platformDefaultDashboardWidgets;
  }
  final kept = dashboardWidgets
      .map((e) => _legacyDashboardWidgets[e] ?? byName[e])
      .nonNulls;
  if (kept.isEmpty &&
      !dashboardWidgets.every(_retiredDashboardWidgets.contains)) {
    return platformDefaultDashboardWidgets;
  }
  return {DashboardWidget.currentOutbound, ...kept}.toList();
}
