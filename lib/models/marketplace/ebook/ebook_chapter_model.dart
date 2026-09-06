class EbookChapterModel {
  final String id;
  final int chapterNumber;
  final String title;
  final String? description;
  final int startPage;
  final bool isFreePreview; // True jika bab ini bisa dibaca sebelum membeli

  EbookChapterModel({
    required this.id,
    required this.chapterNumber,
    required this.title,
    this.description,
    required this.startPage,
    this.isFreePreview = false,
  });

  factory EbookChapterModel.fromMap(Map<String, dynamic> map) {
    return EbookChapterModel(
      id: map['id'] ?? '',
      chapterNumber: map['chapter_number'] ?? 0,
      title: map['title'] ?? '',
      description: map['description'],
      startPage: map['start_page'] ?? 1,
      isFreePreview: map['is_free_preview'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chapter_number': chapterNumber,
      'title': title,
      'description': description,
      'start_page': startPage,
      'is_free_preview': isFreePreview,
    };
  }
}
