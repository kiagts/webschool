// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class QuizSettings {
//   final Timestamp? startTime;
//   final Timestamp? dueTime;
//   final int duration; // menit
//   final int questionsToShow;
//   final bool isRandom;
//   final String timerMode; // quiz / per_question
//   final List<String> questionIds;
//
//   QuizSettings({
//     this.startTime,
//     this.dueTime,
//     this.duration = 0,
//     this.questionsToShow = 0,
//     this.isRandom = false,
//     this.timerMode = 'quiz',
//     this.questionIds = const [],
//   });
//
//   Map<String, dynamic> toFirebase() => {
//     'startTime': startTime,
//     'dueTime': dueTime,
//     'duration': duration,
//     'questionsToShow': questionsToShow,
//     'isRandom': isRandom,
//     'timerMode': timerMode,
//     'questionIds': questionIds,
//   };
//
//   factory QuizSettings.fromFirebase(Map<String, dynamic>? data) {
//     if (data == null) return QuizSettings();
//     return QuizSettings(
//       startTime: data['startTime'],
//       dueTime: data['dueTime'],
//       duration: data['duration'] ?? 0,
//       questionsToShow: data['questionsToShow'] ?? 0,
//       isRandom: data['isRandom'] ?? false,
//       timerMode: data['timerMode'] ?? 'quiz',
//       questionIds: List<String>.from(data['questionIds'] ?? []),
//     );
//   }
// }
