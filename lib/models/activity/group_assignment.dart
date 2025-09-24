part of 'activity.dart';

class GroupAssignment {
  final String groupId;
  final List<String> memberIds;

  GroupAssignment({
    required this.groupId,
    required this.memberIds,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'groupId': groupId,
      'memberIds': memberIds,
    }..removeWhere((key, value) => value == null);
  }

  factory GroupAssignment.fromFirebase(Map<String, dynamic> data) {
    return GroupAssignment(
      groupId: data['groupId'] ?? '',
      memberIds: data['memberIds'] is List ? List<String>.from(data['memberIds']) : [],
    );
  }
}
