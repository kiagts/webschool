class Slide {
  final List<Map<String, dynamic>>? drawingData; // ← real List
  final String? backgroundUrl;

  Slide({this.drawingData, this.backgroundUrl});

  factory Slide.fromMap(Map<String, dynamic> map) {
    final rawDrawing = map['drawingData'] ?? [];
    final List<Map<String, dynamic>> drawingData = (rawDrawing is List) ? rawDrawing.cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];

    return Slide(
      drawingData: drawingData,
      backgroundUrl: (map['backgroundUrl'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'drawingData': drawingData ?? <Map<String, dynamic>>[], // ← NO jsonEncode!
      'backgroundUrl': backgroundUrl ?? '',
    };
  }

  Slide copyWith({
    List<Map<String, dynamic>>? drawingData,
    String? backgroundUrl,
  }) {
    return Slide(
      drawingData: drawingData ?? this.drawingData,
      backgroundUrl: backgroundUrl ?? this.backgroundUrl,
    );
  }
}

class UserAccess {
  final String userId;
  final String name;
  final DateTime timestamp;

  UserAccess({
    required this.userId,
    required this.name,
    required this.timestamp,
  });

  factory UserAccess.fromMap(Map<String, dynamic> map) {
    String? timestampStr = map['timestamp'] as String?;
    DateTime parsedTime = timestampStr != null ? DateTime.tryParse(timestampStr) ?? DateTime.now() : DateTime.now();

    return UserAccess(
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      timestamp: parsedTime,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class LastUpdatedBy {
  final String userId;

  LastUpdatedBy({
    required this.userId,
  });

  factory LastUpdatedBy.fromMap(Map<String, dynamic> map) {
    return LastUpdatedBy(
      userId: map['userId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
    };
  }
}

class Whiteboard {
  final String id;
  final String title;
  final List<Slide> slides;
  final String adminUserId;
  final int currentSlideIndex;
  final List<String> userDrawingAccess;
  final DateTime timestamp;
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
    // Parse timestamp
    String? timestampStr = map['timestamp'] as String?;
    DateTime parsedTimestamp = timestampStr != null ? DateTime.tryParse(timestampStr) ?? DateTime.now() : DateTime.now();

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
      currentSlideIndex: map['currentSlideIndex'] as int? ?? 0,
      userDrawingAccess: List<String>.from(map['userDrawingAccess'] ?? []),
      timestamp: parsedTimestamp,
      lastUpdatedBy: LastUpdatedBy.fromMap(map['lastUpdatedBy'] as Map<String, dynamic>? ?? {'userId': ''}),
      accessedBy: (map['accessedBy'] as List<dynamic>? ?? []).map((access) => UserAccess.fromMap(access as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'slides': slides.map((slide) => slide.toMap()).toList(),
      'adminUserId': adminUserId,
      'currentSlideIndex': currentSlideIndex,
      'userDrawingAccess': userDrawingAccess,
      'timestamp': timestamp.toIso8601String(),
      'lastUpdatedBy': lastUpdatedBy.toMap(),
      'accessedBy': accessedBy.map((access) => access.toMap()).toList(),
    };
  }
}

extension WhiteboardCopyWith on Whiteboard {
  Whiteboard copyWith({
    String? id,
    String? title,
    List<Slide>? slides,
    String? adminUserId,
    int? currentSlideIndex,
    List<String>? userDrawingAccess,
    DateTime? timestamp,
    LastUpdatedBy? lastUpdatedBy,
    List<UserAccess>? accessedBy,
  }) {
    return Whiteboard(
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
}
