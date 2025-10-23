import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum ImageShape { circular, rounded, none }

class FeatureBlockModel {
  String? id;
  String? sectionTitle;
  String? sectionSubtitle;
  String? sectionDescription;
  String? sectionBackgroundColor;
  String? sectionStrokeColor;
  String? sectionType;
  double? sectionStrokeWidth;
  List<BlockItem>? blocks;

  FeatureBlockModel({
    this.id,
    this.sectionTitle,
    this.sectionSubtitle,
    this.sectionDescription,
    this.sectionBackgroundColor,
    this.sectionStrokeColor,
    this.sectionType,
    this.sectionStrokeWidth,
    this.blocks,
  });

  factory FeatureBlockModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return FeatureBlockModel.fromMap(data);
  }

  factory FeatureBlockModel.fromMap(Map<String, dynamic> data) {
    return FeatureBlockModel(
      id: data['id'] as String? ?? '',
      sectionTitle: data['section_title'] as String? ?? '',
      sectionSubtitle: data['section_subtitle'] as String? ?? '',
      sectionDescription: data['section_description'] as String?,
      sectionBackgroundColor: data['section_background_color'] as String?,
      sectionStrokeColor: data['section_stroke_color'] as String?,
      sectionType: data['section_type'] as String?,
      sectionStrokeWidth: (data['section_stroke_width'] as num?)?.toDouble(),
      blocks: data['blocks'] != null ? (data['blocks'] as List<dynamic>).map((item) => BlockItem.fromMap(item as Map<String, dynamic>)).toList() : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'section_title': sectionTitle,
      'section_subtitle': sectionSubtitle,
      'section_description': sectionDescription,
      'section_background_color': sectionBackgroundColor,
      'section_stroke_color': sectionStrokeColor,
      'section_type': sectionType,
      'section_stroke_width': sectionStrokeWidth,
      'blocks': blocks?.map((block) => block.toMap()).toList(),
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is FeatureBlockModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}

class BlockItem {
  String? id;
  String? title;
  String? description;
  String? image;
  String? imageShape;
  double? imageStrokeWidth;
  String? imageStrokeColor;

  BlockItem({
    this.id,
    this.title,
    this.description,
    this.image,
    this.imageShape,
    this.imageStrokeWidth,
    this.imageStrokeColor,
  });

  factory BlockItem.fromMap(Map<String, dynamic> data) {
    return BlockItem(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      image: data['image'] as String?,
      imageShape: data['image_shape'] as String? ?? imageShapeString(ImageShape.none),
      imageStrokeWidth: (data['image_stroke_width'] as num?)?.toDouble(),
      imageStrokeColor: data['image_stroke_color'] as String?,
    );
  }

  Map<String, dynamic> toMap({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'description': description,
      'image': image,
      'image_shape': imageShape,
      'image_stroke_width': imageStrokeWidth,
      'image_stroke_color': imageStrokeColor,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static ImageShape? imageShapeEnum(String? value) {
    Map data = EnumHelper.mapStringKey(ImageShape.values);
    return data[value];
  }

  static String? imageShapeString(ImageShape? value) {
    Map data = EnumHelper.mapEnumKey(ImageShape.values);
    return data[value];
  }
}
