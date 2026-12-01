// academic_schedule_model.dart
import 'package:material_ui/material_ui.dart';

class TimeRange {
  final TimeOfDay startTime;
  final TimeOfDay endTime;

  TimeRange({required this.startTime, required this.endTime});

  String format(BuildContext context) {
    return '${startTime.format(context)} - ${endTime.format(context)}';
  }

  Map<String, dynamic> toJson() => {
    'startHour': startTime.hour,
    'startMinute': startTime.minute,
    'endHour': endTime.hour,
    'endMinute': endTime.minute,
  };

  factory TimeRange.fromJson(Map<String, dynamic> json) => TimeRange(
    startTime: TimeOfDay(hour: json['startHour'] as int? ?? 0, minute: json['startMinute'] as int? ?? 0),
    endTime: TimeOfDay(hour: json['endHour'] as int? ?? 0, minute: json['endMinute'] as int? ?? 0),
  );
}

class BreakConfig {
  final int afterSlot;
  final String name;
  final Color color;

  BreakConfig({required this.afterSlot, required this.name, required this.color});

  Map<String, dynamic> toJson() => {
    'afterSlot': afterSlot,
    'name': name,
    'color': color.value,
  };

  factory BreakConfig.fromJson(Map<String, dynamic> json) => BreakConfig(
    afterSlot: json['afterSlot'] as int? ?? 0,
    name: json['name'] as String? ?? '',
    color: Color(json['color'] as int? ?? 0xFF000000),
  );
}

class ScheduleSlot {
  String? teacherId;
  String? subjectId;
  String? classroomId;
  String? day;
  int? slotNumber;

  ScheduleSlot({
    this.teacherId,
    this.subjectId,
    this.classroomId,
    this.day,
    this.slotNumber,
  });

  bool get isEmpty => teacherId == null || subjectId == null || classroomId == null;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> jsonMap = {
      'teacherId': teacherId,
      'subjectId': subjectId,
      'classroomId': classroomId,
      'day': day,
      'slotNumber': slotNumber,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) {
    return ScheduleSlot(
      teacherId: json['teacherId'] as String?,
      subjectId: json['subjectId'] as String?,
      classroomId: json['classroomId'] as String?,
      day: json['day'] as String?,
      slotNumber: json['slotNumber'] as int?,
    );
  }
}

class DayConfig {
  final String day;
  bool isActive;
  int slots;
  List<TimeRange> timeRanges;
  List<BreakConfig> breaks;

  DayConfig({
    required this.day,
    this.isActive = true,
    this.slots = 10,
    List<TimeRange>? timeRanges,
    List<BreakConfig>? breaks,
  }) : timeRanges = timeRanges ?? [],
       breaks = breaks ?? [];

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> jsonMap = {
      'day': day,
      'isActive': isActive,
      'slots': slots,
      'timeRanges': timeRanges.map((range) => range.toJson()).toList(),
      'breaks': breaks.map((breakConfig) => breakConfig.toJson()).toList(),
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  factory DayConfig.fromJson(Map<String, dynamic> json) {
    final timeRangesData = json['timeRanges'] as List<dynamic>?;
    final breaksData = json['breaks'] as List<dynamic>?;
    return DayConfig(
      day: json['day'] as String? ?? '',
      isActive: json['isActive'] is bool ? json['isActive'] as bool : true,
      slots: json['slots'] as int? ?? 10,
      timeRanges: timeRangesData?.map((data) => TimeRange.fromJson(data as Map<String, dynamic>)).toList() ?? [],
      breaks: breaksData?.map((data) => BreakConfig.fromJson(data as Map<String, dynamic>)).toList() ?? [],
    );
  }

  void ensureTimeRanges() {
    if (timeRanges.length != slots) {
      timeRanges = List.generate(slots, (index) {
        if (index < timeRanges.length) return timeRanges[index];
        final startHour = 7 + (index ~/ 60);
        final startMinute = index * 40 % 60;
        final endMinute = (startMinute + 40) % 60;
        final endHour = startHour + ((startMinute + 40) ~/ 60);
        return TimeRange(
          startTime: TimeOfDay(hour: startHour, minute: startMinute),
          endTime: TimeOfDay(hour: endHour, minute: endMinute),
        );
      });
    }
  }
}
