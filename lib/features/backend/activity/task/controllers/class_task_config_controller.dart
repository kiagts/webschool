import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassTaskConfigController extends GetxController {
  final String classId;
  final BuildContext context;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;
  final bool? initialIsGroupTask;
  final int? initialGroupCount;
  final List<Map<String, dynamic>>? initialGroups;

  final startTime = Rxn<DateTime>();
  final endTime = Rxn<DateTime>();
  final isGroupTask = RxBool(false);
  final groupCount = RxInt(0);
  final groups = RxList<Map<String, dynamic>>();
  final classMembers = RxList<UserModel>();
  final groupCountController = TextEditingController();

  ClassTaskConfigController({
    required this.classId,
    required this.context,
    this.initialStartTime,
    this.initialEndTime,
    this.initialIsGroupTask,
    this.initialGroupCount,
    this.initialGroups,
  });

  @override
  void onInit() {
    super.onInit();
    startTime.value = initialStartTime;
    endTime.value = initialEndTime;
    isGroupTask.value = initialIsGroupTask ?? false;
    groupCount.value = initialGroupCount ?? 0;
    groups.value = List<Map<String, dynamic>>.from(initialGroups ?? []);
    groupCountController.text = groupCount.value.toString();
    loadClassMembers();
    initializeGroups();
    groupCountController.addListener(() {
      final value = groupCountController.text;
      int? count = int.tryParse(value.isEmpty ? '0' : value);
      if (count != null && count >= 0 && count != groupCount.value) {
        groupCount.value = count;
        initializeGroups();
      }
    });
  }

  @override
  void onClose() {
    groupCountController.dispose();
    super.onClose();
  }

  Future<void> loadClassMembers() async {
    if (classId.isNotEmpty) {
      classMembers.value = await UserService.getStudentByClass(classId);
      classMembers.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
    } else {
      classMembers.value = [];
    }
  }

  void initializeGroups() {
    final existingGroups = List<Map<String, dynamic>>.from(groups);
    final newGroups = <Map<String, dynamic>>[];

    for (int i = 0; i < groupCount.value; i++) {
      if (i < existingGroups.length && existingGroups[i]['studentIds'] != null) {
        newGroups.add({
          'studentIds': List<String>.from(existingGroups[i]['studentIds']),
          'leaderId': existingGroups[i]['leaderId'] ?? '',
        });
      } else {
        newGroups.add({
          'studentIds': <String>[],
          'leaderId': '',
        });
      }
    }

    groups.value = newGroups;
    groups.refresh();
  }

  void autoArrangeGroups() {
    if (!isGroupTask.value || groupCount.value <= 0 || classMembers.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('set_group_count_first'));
      return;
    }
    // Clear existing group assignments
    final newGroups = <Map<String, dynamic>>[];
    for (int i = 0; i < groupCount.value; i++) {
      newGroups.add({
        'studentIds': <String>[],
        'leaderId': '',
      });
    }
    // Redistribute students
    List<UserModel> shuffledStudents = List.from(classMembers)..shuffle();
    int studentsPerGroup = (classMembers.length / groupCount.value).ceil();
    int studentIndex = 0;
    for (int i = 0; i < groupCount.value && studentIndex < classMembers.length; i++) {
      List<String> groupStudentIds = [];
      for (int j = 0; j < studentsPerGroup && studentIndex < classMembers.length; j++) {
        groupStudentIds.add(shuffledStudents[studentIndex].id!);
        studentIndex++;
      }
      newGroups[i]['studentIds'] = groupStudentIds;
      newGroups[i]['leaderId'] = groupStudentIds.isNotEmpty ? groupStudentIds.first : '';
    }
    groups.value = newGroups;
    groups.refresh();
    AppSnackbar.success(context, AppHelper.translate('groups_auto_arranged').toSentenceCase());
  }

  void resetGroups() {
    if (!isGroupTask.value || groupCount.value <= 0) {
      AppSnackbar.error(context, AppHelper.translate('set_group_count_first'));
      return;
    }
    // Reset groups to empty
    final newGroups = <Map<String, dynamic>>[];
    for (int i = 0; i < groupCount.value; i++) {
      newGroups.add({
        'studentIds': <String>[],
        'leaderId': '',
      });
    }
    groups.value = newGroups;
    groups.refresh();
    AppSnackbar.success(context, AppHelper.translate('groups_reset').toSentenceCase());
  }

  void assignStudentToGroup(int groupIndex, String studentId) {
    if (groupIndex >= groups.length || groups[groupIndex]['studentIds'].contains(studentId) || groups.any((g) => g['studentIds'].contains(studentId))) return;
    final newGroups = List<Map<String, dynamic>>.from(groups);
    newGroups[groupIndex]['studentIds'].add(studentId);
    if (newGroups[groupIndex]['leaderId'].isEmpty && newGroups[groupIndex]['studentIds'].isNotEmpty) {
      newGroups[groupIndex]['leaderId'] = studentId;
    }
    groups.value = newGroups;
    groups.refresh();
  }

  void removeStudentFromGroup(int groupIndex, String studentId) {
    if (groupIndex < groups.length) {
      final newGroups = List<Map<String, dynamic>>.from(groups);
      newGroups[groupIndex]['studentIds'].remove(studentId);
      if (newGroups[groupIndex]['leaderId'] == studentId) {
        newGroups[groupIndex]['leaderId'] = newGroups[groupIndex]['studentIds'].isNotEmpty ? newGroups[groupIndex]['studentIds'].first : '';
      }
      groups.value = newGroups;
      groups.refresh();
    }
  }

  void setGroupLeader(int groupIndex, String leaderId) {
    if (groupIndex < groups.length) {
      final newGroups = List<Map<String, dynamic>>.from(groups);
      newGroups[groupIndex]['leaderId'] = leaderId;
      groups.value = newGroups;
      groups.refresh();
    }
  }
}
