part of 'activity.dart';

class LockSettings {
  final bool isLocked; // true = terkunci, false = terbuka
  final Timestamp? startTime;
  final Timestamp? endTime;
  final String? prerequisiteActivityId;

  LockSettings({
    this.isLocked = false,
    this.startTime,
    this.endTime,
    this.prerequisiteActivityId,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'isLocked': isLocked,
      'startTime': startTime,
      'endTime': endTime,
      'prerequisiteActivityId': prerequisiteActivityId,
    };
  }

  factory LockSettings.fromFirebase(Map<String, dynamic>? data) {
    if (data == null) return LockSettings();
    return LockSettings(
      isLocked: data['isLocked'] ?? false,
      startTime: data['startTime'],
      endTime: data['endTime'],
      prerequisiteActivityId: data['prerequisiteActivityId'],
    );
  }

  LockSettings copyWith({
    bool? isLocked,
    Timestamp? startTime,
    Timestamp? endTime,
    String? prerequisiteActivityId,
  }) {
    return LockSettings(
      isLocked: isLocked ?? this.isLocked,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      prerequisiteActivityId: prerequisiteActivityId ?? this.prerequisiteActivityId,
    );
  }
}