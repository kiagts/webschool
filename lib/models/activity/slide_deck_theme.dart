import 'package:cloud_firestore/cloud_firestore.dart';

class SlideDeckTheme {
  final String id;
  final String name;
  final String image;
  final List<String> slides;

  SlideDeckTheme({
    required this.id,
    required this.name,
    required this.image,
    required this.slides,
  });

  // Create a SlideDeckTheme from a Firestore document snapshot
  factory SlideDeckTheme.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return SlideDeckTheme(
      id: data['id'] as String? ?? '',
      name: data['name'] as String? ?? '',
      image: data['image'] as String? ?? '',
      slides: data['slides'] is List ? List<String>.from(data['slides'].map((e) => e as String? ?? '')) : [],
    );
  }

  // Convert SlideDeckTheme to a Map for Firestore storage
  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'image': image,
      'slides': slides,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  // CopyWith method for creating a new instance with updated fields
  SlideDeckTheme copyWith({
    String? id,
    String? name,
    String? image,
    List<String>? slides,
  }) {
    return SlideDeckTheme(
      id: id ?? this.id,
      name: name ?? this.name,
      image: image ?? this.image,
      slides: slides ?? this.slides,
    );
  }

  @override
  String toString() {
    return 'SlideDeckTheme(id: $id, name: $name, image: $image, slides: $slides)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SlideDeckTheme && other.id == id && other.name == name && other.image == image && other.slides.length == slides.length && other.slides.asMap().entries.every((e) => slides[e.key] == e.value);
  }

  @override
  int get hashCode => Object.hash(id, name, image, slides);
}
