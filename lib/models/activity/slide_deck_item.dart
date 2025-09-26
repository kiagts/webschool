class SlideItem {
  final String id;
  String title;
  String? description;
  String? image;
  String? imagePosition;
  String? imageQuery;
  List<String>? availableImages;
  Map<String, double>? titleOffset;
  Map<String, double>? titleSize;
  Map<String, double>? descriptionOffset;
  Map<String, double>? descriptionSize;
  Map<String, double>? imageOffset;
  Map<String, double>? imageSize;
  double? imageRotation;
  int? backgroundIndex;

  SlideItem({
    String? id,
    required this.title,
    this.description,
    this.image,
    this.imagePosition,
    this.imageQuery,
    this.availableImages,
    this.titleOffset,
    this.titleSize,
    this.descriptionOffset,
    this.descriptionSize,
    this.imageOffset,
    this.imageSize,
    this.imageRotation,
    this.backgroundIndex,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  SlideItem copyWith({
    String? id,
    String? title,
    String? description,
    String? image,
    String? imagePosition,
    String? imageQuery,
    List<String>? availableImages,
    Map<String, double>? titleOffset,
    Map<String, double>? titleSize,
    Map<String, double>? descriptionOffset,
    Map<String, double>? descriptionSize,
    Map<String, double>? imageOffset,
    Map<String, double>? imageSize,
    double? imageRotation,
    int? backgroundIndex,
  }) {
    return SlideItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      image: image ?? this.image,
      imagePosition: imagePosition ?? this.imagePosition,
      imageQuery: imageQuery ?? this.imageQuery,
      availableImages: availableImages ?? this.availableImages,
      titleOffset: titleOffset ?? this.titleOffset,
      titleSize: titleSize ?? this.titleSize,
      descriptionOffset: descriptionOffset ?? this.descriptionOffset,
      descriptionSize: descriptionSize ?? this.descriptionSize,
      imageOffset: imageOffset ?? this.imageOffset,
      imageSize: imageSize ?? this.imageSize,
      imageRotation: imageRotation ?? this.imageRotation,
      backgroundIndex: backgroundIndex ?? this.backgroundIndex,
    );
  }

  factory SlideItem.fromFirestore(Map<String, dynamic> data) {
    return SlideItem(
      id: data['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: data['title'] as String? ?? '',
      description: data['description'] as String?,
      image: data['image'] as String?,
      imagePosition: data['imagePosition'] as String?,
      imageQuery: data['imageQuery'] as String?,
      availableImages: data['availableImages'] is List ? List<String>.from(data['availableImages']) : [],
      titleOffset: data['titleOffset'] is Map ? Map<String, double>.from(data['titleOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      titleSize: data['titleSize'] is Map ? Map<String, double>.from(data['titleSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      descriptionOffset: data['descriptionOffset'] is Map ? Map<String, double>.from(data['descriptionOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      descriptionSize: data['descriptionSize'] is Map ? Map<String, double>.from(data['descriptionSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageOffset: data['imageOffset'] is Map ? Map<String, double>.from(data['imageOffset'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageSize: data['imageSize'] is Map ? Map<String, double>.from(data['imageSize'].map((k, v) => MapEntry(k as String, double.tryParse('$v') ?? 0.0))) : null,
      imageRotation: data['imageRotation'] != null ? double.tryParse('${data['imageRotation']}') ?? 0.0 : null,
      backgroundIndex: data['backgroundIndex'] != null ? int.tryParse('${data['backgroundIndex']}') ?? 0 : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'image': image,
      'imagePosition': imagePosition,
      'imageQuery': imageQuery,
      'availableImages': availableImages,
      'titleOffset': titleOffset,
      'titleSize': titleSize,
      'descriptionOffset': descriptionOffset,
      'descriptionSize': descriptionSize,
      'imageOffset': imageOffset,
      'imageSize': imageSize,
      'imageRotation': imageRotation,
      'backgroundIndex': backgroundIndex,
    }..removeWhere((key, value) => value == null);
  }
}
