class ContentBodyModel {
  final String type; // 'text', 'image', 'youtube'
  final String content;

  ContentBodyModel({required this.type, required this.content});

  factory ContentBodyModel.fromMap(Map<String, dynamic> map) {
    return ContentBodyModel(
      type: map['type'] ?? 'text',
      content: map['content'] ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
    'type': type,
    'content': content,
  };
}
