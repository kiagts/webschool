import 'public_course_lesson_model.dart';

class PublicCourseSectionModel {
  final String id;
  final int sectionNumber;
  final String title;
  final String? description;
  final List<PublicCourseLessonModel> lessons;

  PublicCourseSectionModel({
    required this.id,
    required this.sectionNumber,
    required this.title,
    this.description,
    this.lessons = const [],
  });

  factory PublicCourseSectionModel.fromMap(Map<String, dynamic> map) {
    List<PublicCourseLessonModel> parsedLessons = [];
    if (map['lessons'] != null) {
      parsedLessons = (map['lessons'] as List).map((item) => PublicCourseLessonModel.fromMap(item as Map<String, dynamic>)).toList();
      // Urutkan lesson berdasarkan nomor
      parsedLessons.sort((a, b) => a.lessonNumber.compareTo(b.lessonNumber));
    }

    return PublicCourseSectionModel(
      id: map['id'] ?? '',
      sectionNumber: map['section_number'] ?? 0,
      title: map['title'] ?? '',
      description: map['description'],
      lessons: parsedLessons,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'section_number': sectionNumber,
      'title': title,
      'description': description,
      'lessons': lessons.map((e) => e.toMap()).toList(),
    };
  }

  // --- Helper: Menghitung total durasi section ini ---
  int get totalDurationInSeconds {
    return lessons.fold(0, (sum, lesson) => sum + (lesson.durationInSeconds ?? 0));
  }
}
