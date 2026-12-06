import 'workspace_models.dart';

class DeviceNotificationItem {
  const DeviceNotificationItem({
    required this.id,
    required this.type,
    required this.node,
    required this.severity,
    required this.title,
    required this.message,
    required this.read,
    required this.triggeredAt,
  });

  final int id;
  final String type;
  final String node;
  final String severity;
  final String title;
  final String message;
  final bool read;
  final DateTime triggeredAt;

  DeviceNotificationItem copyWith({bool? read}) => DeviceNotificationItem(
    id: id,
    type: type,
    node: node,
    severity: severity,
    title: title,
    message: message,
    read: read ?? this.read,
    triggeredAt: triggeredAt,
  );

  factory DeviceNotificationItem.fromJson(Map<String, dynamic> json) {
    final triggered = DateTime.tryParse(jsonValue<String>(json, 'triggered_at'));
    if (triggered == null) throw const FormatException();
    return DeviceNotificationItem(
      id: jsonValue<int>(json, 'id'),
      type: jsonValue<String>(json, 'type'),
      node: jsonValue<String>(json, 'node'),
      severity: jsonValue<String>(json, 'severity'),
      title: jsonValue<String>(json, 'title'),
      message: jsonValue<String>(json, 'message'),
      read: jsonValue<bool>(json, 'read'),
      triggeredAt: triggered.toUtc(),
    );
  }
}

class NotificationFeed {
  const NotificationFeed({
    required this.items,
    required this.unreadCount,
    required this.triggers,
  });

  final List<DeviceNotificationItem> items;
  final int unreadCount;
  final Map<String, bool> triggers;

  factory NotificationFeed.fromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    if (raw is! List) throw const FormatException();
    final items = raw
        .map((row) => DeviceNotificationItem.fromJson(jsonObject(row)))
        .toList();
    final unread = jsonValue<int>(json, 'unread_count');
    final triggers = <String, bool>{};
    if (json['triggers'] is Map) {
      for (final entry in (json['triggers'] as Map).entries) {
        if (entry.key is String && entry.value is bool) {
          triggers[entry.key as String] = entry.value as bool;
        }
      }
    }
    return NotificationFeed(
      items: List.unmodifiable(items),
      unreadCount: unread < 0 ? 0 : unread,
      triggers: Map.unmodifiable(triggers),
    );
  }
}
