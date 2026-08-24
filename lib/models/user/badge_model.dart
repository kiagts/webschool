import 'package:cloud_firestore/cloud_firestore.dart';

class BadgeModel {
  final String? id;
  final String name;
  final String description;
  final String imageUrl; // URL utama untuk gambar PNG lencana
  final String color; // Kode hex untuk aksen warna UI (misal: background lencana)

  // --- RULE ENGINE ---
  final String triggerAction;
  final int targetCount;
  final int bonusPoints;

  BadgeModel({
    this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    this.color = '#FFD700', // Default Gold
    required this.triggerAction,
    required this.targetCount,
    this.bonusPoints = 0,
  });

  factory BadgeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BadgeModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['image_url'] ?? '',
      color: data['color'] ?? '#FFD700',
      triggerAction: data['trigger_action'] ?? '',
      targetCount: data['target_count'] ?? 1,
      bonusPoints: data['bonus_points'] ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'color': color,
      'trigger_action': triggerAction,
      'target_count': targetCount,
      'bonus_points': bonusPoints,
      'created_at': FieldValue.serverTimestamp(),
    };
  }
}
