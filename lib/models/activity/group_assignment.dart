part of 'activity.dart';

class GroupAssignment {
  final String groupId;
  final List<String> memberIds;
  final String leaderId;

  GroupAssignment({
    required this.groupId,
    required this.memberIds,
    required this.leaderId,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'groupId': groupId,
      'memberIds': memberIds,
      'leaderId': leaderId,
    }..removeWhere((key, value) => value == null);
  }

  factory GroupAssignment.fromFirebase(Map<String, dynamic> data) {
    return GroupAssignment(
      groupId: data['groupId'] ?? '',
      memberIds: data['memberIds'] is List ? List<String>.from(data['memberIds']) : [],
      leaderId: data['leaderId'] ?? '',
    );
  }
}
