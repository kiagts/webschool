// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class TaskSettings {
//   final Timestamp? startTime;
//   final Timestamp? dueTime;
//   final bool isGroupTask;
//   final String? submissionType;
//   final int? maxFileSizeMB;
//   final List<String>? allowedFileTypes;
//   final List<GroupAssignment> groups;
//
//   TaskSettings({
//     this.startTime,
//     this.dueTime,
//     this.isGroupTask = false,
//     this.submissionType,
//     this.maxFileSizeMB,
//     this.allowedFileTypes,
//     this.groups = const [],
//   });
//
//   Map<String, dynamic> toFirebase() {
//     return {
//       'startTime': startTime,
//       'dueTime': dueTime,
//       'isGroupTask': isGroupTask,
//       'submissionType': submissionType,
//       'maxFileSizeMB': maxFileSizeMB,
//       'allowedFileTypes': allowedFileTypes,
//       'groups': groups.map((g) => g.toFirebase()).toList(),
//     };
//   }
//
//   factory TaskSettings.fromFirebase(Map<String, dynamic>? data) {
//     if (data == null) return TaskSettings();
//     return TaskSettings(
//       startTime: data['startTime'],
//       dueTime: data['dueTime'],
//       isGroupTask: data['isGroupTask'] ?? false,
//       submissionType: data['submissionType'],
//       maxFileSizeMB: data['maxFileSizeMB'],
//       allowedFileTypes: (data['allowedFileTypes'] as List<dynamic>?)?.cast<String>(),
//       groups: (data['groups'] as List<dynamic>? ?? []).map((g) => GroupAssignment.fromFirebase(g)).toList(),
//     );
//   }
//
//   TaskSettings copyWith({
//     Timestamp? startTime,
//     Timestamp? dueTime,
//     bool? isGroupTask,
//     String? submissionType,
//     int? maxFileSizeMB,
//     List<String>? allowedFileTypes,
//     List<GroupAssignment>? groups,
//   }) {
//     return TaskSettings(
//       startTime: startTime ?? this.startTime,
//       dueTime: dueTime ?? this.dueTime,
//       isGroupTask: isGroupTask ?? this.isGroupTask,
//       submissionType: submissionType ?? this.submissionType,
//       maxFileSizeMB: maxFileSizeMB ?? this.maxFileSizeMB,
//       allowedFileTypes: allowedFileTypes ?? this.allowedFileTypes,
//       groups: groups ?? this.groups,
//     );
//   }
// }
//
// class GroupAssignment {
//   final String id;
//   final String classId;
//   final String activityId;
//   final String leaderId;
//   final List<String> memberIds;
//
//   GroupAssignment({
//     required this.id,
//     required this.classId,
//     required this.activityId,
//     required this.leaderId,
//     required this.memberIds,
//   });
//
//   Map<String, dynamic> toFirebase() {
//     return {
//       'id': id,
//       'classId': classId,
//       'activityId': activityId,
//       'leaderId': leaderId,
//       'memberIds': memberIds,
//     };
//   }
//
//   factory GroupAssignment.fromFirebase(Map<String, dynamic> data) {
//     return GroupAssignment(
//       id: data['id'] ?? '',
//       classId: data['classId'] ?? '',
//       activityId: data['activityId'] ?? '',
//       leaderId: data['leaderId'] ?? '',
//       memberIds: List<String>.from(data['memberIds'] ?? []),
//     );
//   }
//
//   GroupAssignment copyWith({
//     String? id,
//     String? classId,
//     String? activityId,
//     String? leaderId,
//     List<String>? memberIds,
//   }) {
//     return GroupAssignment(
//       id: id ?? this.id,
//       classId: classId ?? this.classId,
//       activityId: activityId ?? this.activityId,
//       leaderId: leaderId ?? this.leaderId,
//       memberIds: memberIds ?? this.memberIds,
//     );
//   }
// }
