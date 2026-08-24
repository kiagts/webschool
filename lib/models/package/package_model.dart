// package_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class PackageModel {
  final String id;
  final String name;
  final String description;
  final double price;
  final double discountPrice;
  final int durationDays;
  final bool isPopular;
  final List<Feature> features;

  PackageModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.discountPrice,
    required this.durationDays,
    required this.isPopular,
    required this.features,
  });

  factory PackageModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};

    return PackageModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0.0).toDouble(),
      discountPrice: (data['discount_price'] ?? 0.0).toDouble(),
      durationDays: data['duration_days'] ?? 0,
      isPopular: data['is_popular'] ?? false,
      features: (data['features'] as List<dynamic>?)?.map((f) => Feature.fromMap(f)).toList() ?? [],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'price': price,
      'discount_price': discountPrice,
      'duration_days': durationDays,
      'is_popular': isPopular,
      'features': features.map((f) => f.toMap()).toList(),
    };
  }
}

class Feature {
  final String name;
  final bool enable;

  Feature({required this.name, required this.enable});

  factory Feature.fromMap(Map<String, dynamic> map) {
    return Feature(
      name: map['name'] ?? '',
      enable: map['enable'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'enable': enable,
    };
  }
}
