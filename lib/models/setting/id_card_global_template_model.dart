class IdCardGlobalTemplateModel {
  final String id;
  final String name;
  final String frontEmptyImage; // Background polos untuk desain
  final String frontExampleImage; // Preview dengan data contoh
  final String backEmptyImage;
  final String backExampleImage;
  final String orientation; // 'vertical' atau 'horizontal'

  IdCardGlobalTemplateModel({
    required this.id,
    required this.name,
    required this.frontEmptyImage,
    required this.frontExampleImage,
    required this.backEmptyImage,
    required this.backExampleImage,
    required this.orientation,
  });

  factory IdCardGlobalTemplateModel.fromMap(Map<String, dynamic> map) {
    return IdCardGlobalTemplateModel(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      frontEmptyImage: map['front_empty_image'] ?? '',
      frontExampleImage: map['front_example_image'] ?? '',
      backEmptyImage: map['back_empty_image'] ?? '',
      backExampleImage: map['back_example_image'] ?? '',
      orientation: map['orientation'] ?? 'vertical',
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'front_empty_image': frontEmptyImage,
    'front_example_image': frontExampleImage,
    'back_empty_image': backEmptyImage,
    'back_example_image': backExampleImage,
    'orientation': orientation,
  };
}
