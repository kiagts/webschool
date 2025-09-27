import 'package:cloud_firestore/cloud_firestore.dart';

class Slide {
  final String? drawingJson;

  Slide({this.drawingJson});

  factory Slide.fromMap(Map<String, dynamic> map) {
    return Slide(
      drawingJson: map['drawingJson'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'drawingJson': drawingJson,
    };
  }
}

class UserAccess {
  final String userId;
  final String name;
  final Timestamp timestamp;

  UserAccess({
    required this.userId,
    required this.name,
    required this.timestamp,
  });

  factory UserAccess.fromMap(Map<String, dynamic> map) {
    return UserAccess(
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      timestamp: Timestamp.fromDate(DateTime.parse(map['timestamp'] as String? ?? DateTime.now().toIso8601String())),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'timestamp': timestamp.toDate().toIso8601String(),
    };
  }
}

class LastUpdatedBy {
  final String userId;
  final String name;

  LastUpdatedBy({
    required this.userId,
    required this.name,
  });

  factory LastUpdatedBy.fromMap(Map<String, dynamic> map) {
    return LastUpdatedBy(
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
    };
  }
}

class Whiteboard {
  final String id;
  final String title;
  final List<Slide> slides;
  final String adminUserId;
  final String? adminName;
  final int currentSlideIndex;
  final List<String> userDrawingAccess;
  final Timestamp timestamp;
  final LastUpdatedBy lastUpdatedBy;
  final List<UserAccess> accessedBy;

  Whiteboard({
    required this.id,
    required this.title,
    required this.slides,
    required this.adminUserId,
    this.adminName,
    required this.currentSlideIndex,
    required this.userDrawingAccess,
    required this.timestamp,
    required this.lastUpdatedBy,
    required this.accessedBy,
  });

  factory Whiteboard.fromMap(String id, Map<String, dynamic> map) {
    return Whiteboard(
      id: id,
      title: map['title'] as String? ?? 'Untitled',
      slides:
          (map['slides'] as List<dynamic>? ??
                  [
                    {'drawingJson': null},
                  ])
              .map((slide) => Slide.fromMap(slide as Map<String, dynamic>))
              .toList(),
      adminUserId: map['adminUserId'] as String? ?? '',
      adminName: map['adminName'] as String?,
      currentSlideIndex: map['currentSlideIndex'] as int? ?? 0,
      userDrawingAccess: List<String>.from(map['userDrawingAccess'] ?? []),
      timestamp: Timestamp.fromDate(DateTime.parse(map['timestamp'] as String? ?? DateTime.now().toIso8601String())),
      lastUpdatedBy: LastUpdatedBy.fromMap(map['lastUpdatedBy'] as Map<String, dynamic>? ?? {'userId': '', 'name': ''}),
      accessedBy: (map['accessedBy'] as List<dynamic>? ?? []).map((access) => UserAccess.fromMap(access as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'slides': slides.map((slide) => slide.toMap()).toList(),
      'adminUserId': adminUserId,
      'adminName': adminName,
      'currentSlideIndex': currentSlideIndex,
      'userDrawingAccess': userDrawingAccess,
      'timestamp': timestamp.toDate().toIso8601String(),
      'lastUpdatedBy': lastUpdatedBy.toMap(),
      'accessedBy': accessedBy.map((access) => access.toMap()).toList(),
    };
  }
}
