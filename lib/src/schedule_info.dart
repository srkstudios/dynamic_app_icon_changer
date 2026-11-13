import 'package:flutter/foundation.dart';

/// Information about an active scheduled icon change.
@immutable
class ScheduleInfo {
  const ScheduleInfo({
    required this.iconName,
    this.startAt,
    required this.endAt,
    required this.isActive,
  });

  /// Builds a [ScheduleInfo] from the map returned by the platform channel.
  factory ScheduleInfo.fromMap(Map<String, dynamic> map) {
    final startAtMillis = map['startAtMillis'] as int?;
    return ScheduleInfo(
      iconName: map['iconName'] as String,
      startAt: startAtMillis != null
          ? DateTime.fromMillisecondsSinceEpoch(startAtMillis)
          : null,
      endAt: DateTime.fromMillisecondsSinceEpoch(map['endAtMillis'] as int),
      isActive: map['isActive'] as bool,
    );
  }

  /// The icon name that is (or will be) active during the scheduled window.
  final String iconName;

  /// When the scheduled icon becomes active. `null` if it started immediately.
  final DateTime? startAt;

  /// When the icon automatically resets to default.
  final DateTime endAt;

  /// Whether the scheduled icon is currently active (within the time window).
  final bool isActive;

  /// Serialises this schedule using the same keys as [ScheduleInfo.fromMap].
  Map<String, Object?> toMap() => {
        'iconName': iconName,
        'startAtMillis': startAt?.millisecondsSinceEpoch,
        'endAtMillis': endAt.millisecondsSinceEpoch,
        'isActive': isActive,
      };

  @override
  bool operator ==(Object other) =>
      other is ScheduleInfo &&
      other.iconName == iconName &&
      other.startAt == startAt &&
      other.endAt == endAt &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(iconName, startAt, endAt, isActive);

  @override
  String toString() =>
      'ScheduleInfo(icon=$iconName, start=$startAt, end=$endAt, active=$isActive)';
}
