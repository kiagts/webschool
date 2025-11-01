import 'package:cloud_firestore/cloud_firestore.dart';

class Slide {
  final List<Map<String, dynamic>>? drawingData;
  final String? backgroundUrl;

  Slide({this.drawingData, this.backgroundUrl});

  factory Slide.fromMap(Map<String, dynamic> map) {
    final raw = map['drawingData'] ?? [];
    final List<Map<String, dynamic>> drawingData = (raw is List) ? raw.cast<Map<String, dynamic>>() : [];

    return Slide(
      drawingData: drawingData,
      backgroundUrl: map['backgroundUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'drawingData': drawingData ?? [],
    'backgroundUrl': backgroundUrl ?? '',
  };

  Slide copyWith({
    List<Map<String, dynamic>>? drawingData,
    String? backgroundUrl,
  }) => Slide(
    drawingData: drawingData ?? this.drawingData,
    backgroundUrl: backgroundUrl ?? this.backgroundUrl,
  );
}

class UserAccess {
  final String userId;
  final String name;
  final Timestamp timestamp; // <-- Firestore Timestamp
  final bool isActive; // added for convenience

  UserAccess({
    required this.userId,
    required this.name,
    required this.timestamp,
    this.isActive = false,
  });

  factory UserAccess.fromMap(Map<String, dynamic> map) {
    final ts = map['timestamp'];
    final Timestamp parsed = (ts is Timestamp) ? ts : Timestamp.now(); // fallback

    return UserAccess(
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      timestamp: parsed,
      isActive: map['isActive'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'name': name,
    'timestamp': timestamp,
    'isActive': isActive,
  };
}

class LastUpdatedBy {
  final String userId;

  LastUpdatedBy({required this.userId});

  factory LastUpdatedBy.fromMap(Map<String, dynamic> map) => LastUpdatedBy(
    userId: map['userId'] as String? ?? '',
  );

  Map<String, dynamic> toMap() => {'userId': userId};
}

class Whiteboard {
  final String id;
  final String title;
  final List<Slide> slides;
  final String adminUserId;
  final int currentSlideIndex;
  final List<String> userDrawingAccess;
  final Timestamp timestamp; // <-- Firestore Timestamp
  final LastUpdatedBy lastUpdatedBy;
  final List<UserAccess> accessedBy;

  Whiteboard({
    required this.id,
    required this.title,
    required this.slides,
    required this.adminUserId,
    required this.currentSlideIndex,
    required this.userDrawingAccess,
    required this.timestamp,
    required this.lastUpdatedBy,
    required this.accessedBy,
  });

  factory Whiteboard.fromMap(String id, Map<String, dynamic> map) {
    // ---- timestamp ----
    final ts = map['timestamp'];
    final Timestamp parsedTimestamp = (ts is Timestamp) ? ts : Timestamp.now();

    return Whiteboard(
      id: id,
      title: map['title'] as String? ?? 'Untitled',
      slides:
          (map['slides'] as List<dynamic>? ??
                  [
                    {'drawingData': [], 'backgroundUrl': ''},
                  ])
              .map((s) => Slide.fromMap(s as Map<String, dynamic>))
              .toList(),
      adminUserId: map['adminUserId'] as String? ?? '',
      currentSlideIndex: int.tryParse('${map['currentSlideIndex']}') ?? 0,
      userDrawingAccess: List<String>.from(map['userDrawingAccess'] ?? []),
      timestamp: parsedTimestamp,
      lastUpdatedBy: LastUpdatedBy.fromMap(map['lastUpdatedBy'] as Map<String, dynamic>? ?? {'userId': ''}),
      accessedBy: (map['accessedBy'] as List<dynamic>? ?? []).map((a) => UserAccess.fromMap(a as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'slides': slides.map((s) => s.toMap()).toList(),
    'adminUserId': adminUserId,
    'currentSlideIndex': currentSlideIndex,
    'userDrawingAccess': userDrawingAccess,
    'timestamp': timestamp,
    'lastUpdatedBy': lastUpdatedBy.toMap(),
    'accessedBy': accessedBy.map((a) => a.toMap()).toList(),
  };
}

extension WhiteboardCopyWith on Whiteboard {
  Whiteboard copyWith({
    String? id,
    String? title,
    List<Slide>? slides,
    String? adminUserId,
    int? currentSlideIndex,
    List<String>? userDrawingAccess,
    Timestamp? timestamp,
    LastUpdatedBy? lastUpdatedBy,
    List<UserAccess>? accessedBy,
  }) => Whiteboard(
    id: id ?? this.id,
    title: title ?? this.title,
    slides: slides ?? this.slides,
    adminUserId: adminUserId ?? this.adminUserId,
    currentSlideIndex: currentSlideIndex ?? this.currentSlideIndex,
    userDrawingAccess: userDrawingAccess ?? this.userDrawingAccess,
    timestamp: timestamp ?? this.timestamp,
    lastUpdatedBy: lastUpdatedBy ?? this.lastUpdatedBy,
    accessedBy: accessedBy ?? this.accessedBy,
  );
}
