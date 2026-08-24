// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class PackageModel {
//   final String id;
//   final String name;
//   final String type;
//   final String description;
//   final int days;
//   final double perActiveStudentCharge;
//   final double perActiveStaffCharge;
//   final double prepaidCharge;
//   final int noOfStudent;
//   final int noOfStaff;
//   final List<Feature> features;
//
//   PackageModel({
//     required this.id,
//     required this.name,
//     required this.type,
//     required this.description,
//     required this.days,
//     required this.perActiveStudentCharge,
//     required this.perActiveStaffCharge,
//     required this.prepaidCharge,
//     required this.noOfStudent,
//     required this.noOfStaff,
//     required this.features,
//   });
//
//   // Convert Firestore document snapshot to Package object
//   factory PackageModel.fromFirestore(DocumentSnapshot doc) {
//     Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
//
//     return PackageModel(
//       id: doc.id,
//       name: data['name'] ?? '',
//       type: data['type'] ?? '',
//       description: data['description'] ?? '',
//       days: data['days'] ?? 0,
//       perActiveStudentCharge: (data['per_active_student_charge'] ?? 0.0).toDouble(),
//       perActiveStaffCharge: (data['per_active_staff_charge'] ?? 0.0).toDouble(),
//       prepaidCharge: (data['prepaid_charge'] ?? 0.0).toDouble(),
//       noOfStudent: data['no_of_student'] ?? 0,
//       noOfStaff: data['no_of_staff'] ?? 0,
//       features: (data['features'] as List<dynamic>?)?.map((feature) => Feature.fromMap(feature)).toList() ?? [],
//     );
//   }
//
//   // Convert Package object to Firestore document
//   Map<String, dynamic> toFirestore() {
//     return {
//       'name': name,
//       'type': type,
//       'description': description,
//       'days': days,
//       'per_active_student_charge': perActiveStudentCharge,
//       'per_active_staff_charge': perActiveStaffCharge,
//       'prepaid_charge': prepaidCharge,
//       'no_of_student': noOfStudent,
//       'no_of_staff': noOfStaff,
//       'features': features.map((feature) => feature.toMap()).toList(),
//     };
//   }
// }
//
// class Feature {
//   final String name;
//   final bool enable;
//
//   Feature({required this.name, required this.enable});
//
//   // Convert Firestore feature map to Feature object
//   factory Feature.fromMap(Map<String, dynamic> map) {
//     return Feature(
//       name: map['name'] ?? '',
//       enable: map['enable'] ?? true,
//     );
//   }
//
//   // Convert Feature object to Firestore map
//   Map<String, dynamic> toMap() {
//     return {
//       'name': name,
//       'enable': enable,
//     };
//   }
// }
