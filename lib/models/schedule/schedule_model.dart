// // schedule_model.dart
// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class ScheduleModel {
//   final String? id;
//   String? classroomId;
//   String? runningYear;
//   Map<String, dynamic>? schedule;
//
//   ScheduleModel({
//     this.id,
//     this.classroomId,
//     this.runningYear,
//     this.schedule,
//   });
//
//   factory ScheduleModel.fromFirestore(DocumentSnapshot document) {
//     Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
//     return ScheduleModel(
//       id: data['id'] as String? ?? '',
//       classroomId: data['classroom_id'] as String? ?? '',
//       runningYear: data['running_year'] as String? ?? '',
//       schedule: data['schedule'] is Map ? Map<String, dynamic>.from(data['schedule']) : null,
//     );
//   }
//
//   Map<String, dynamic> toFirestore({
//     bool exceptNull = false,
//   }) {
//     final Map<String, dynamic> jsonMap = {
//       'id': id,
//       'classroom_id': classroomId,
//       'running_year': runningYear,
//       'schedule': schedule,
//     };
//     if (exceptNull) {
//       jsonMap.removeWhere((key, value) => value == null);
//     }
//     return jsonMap;
//   }
// }
