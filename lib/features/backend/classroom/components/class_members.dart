import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

abstract class ListItem {}

class HeaderItem extends ListItem {
  final String title;
  HeaderItem(this.title);
}

class MemberItem extends ListItem {
  final UserModel user;
  final String role;
  MemberItem(this.user, this.role);
}

class ClassMembers extends StatefulWidget {
  final ClassroomModel classroom;
  const ClassMembers({super.key, required this.classroom});

  @override
  State<ClassMembers> createState() => _ClassMembersState();
}

class _ClassMembersState extends State<ClassMembers> {
  ClassMemberController get controller => Get.put(
    ClassMemberController(classroom: widget.classroom),
    tag: widget.classroom.id,
  );

  @override
  void dispose() {
    super.dispose();
    Get.delete<ClassMemberController>(tag: widget.classroom.id);
  }

  // Generate initials from user name
  String getInitials(String? name) {
    if (name == null || name.isEmpty) return '??';
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '??';
    return parts.take(2).map((part) => part.isNotEmpty ? part[0].toUpperCase() : '').join();
  }

  // Generate consistent background color based on user ID
  Color getUserColor(String? userId) {
    const List<Color> colors = [
      Color(0xFFEF5350), // Red
      Color(0xFFF06292), // Pink
      Color(0xFFAB47BC), // Purple
      Color(0xFF5C6BC0), // Indigo
      Color(0xFF4FC3F7), // Light Blue
      Color(0xFF26A69A), // Teal
      Color(0xFF66BB6A), // Green
      Color(0xFFFFB300), // Amber
      Color(0xFFFB8C00), // Orange
      Color(0xFF8D6E63), // Brown
    ];
    if (userId == null || userId.isEmpty) return colors[0];
    // Use hash code of userId to select a color
    final hash = userId.hashCode.abs();
    return colors[hash % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, 0),
          child: buildSearch(),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, kSpacing),
          child: buildTabsAndFilter(context),
        ),
        Expanded(
          child: Obx(
            () => controller.isLoading.value
                ? LoadingAnimationWidget()
                : ListView.builder(
                    itemCount: controller.filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = controller.filteredItems[index];
                      if (item is HeaderItem) {
                        return Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Row(
                            children: [
                              Text(
                                item.title,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                                ),
                              ),
                              SizedBox(width: 10),
                              Expanded(child: Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
                            ],
                          ),
                        );
                      } else if (item is MemberItem) {
                        return ListTile(
                          visualDensity: VisualDensity(vertical: -3),
                          leading: (item.user.image ?? '') == ''
                              ? CircleAvatar(
                                  radius: 20,
                                  backgroundColor: getUserColor(item.user.id),
                                  child: Text(
                                    getInitials(item.user.name),
                                    style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                )
                              : ImageWidget(
                                  imageUrl: item.user.image!,
                                  borderRadius: 30,
                                  width: 40,
                                  height: 40,
                                ),
                          title: Text(
                            item.user.name ?? 'Unknown',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(item.role, style: Theme.of(context).textTheme.bodySmall),
                        );
                      } else {
                        return SizedBox.shrink();
                      }
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget buildSearch() {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.searchController,
        onChanged: (value) {
          controller.filterList();
        },
        decoration: AppDecoration.customInputDecoration(
          context,
          hintText: AppHelper.translate('search').toTitleCase(),
          prefixIcon: Icon(Icons.search, size: 20),
          borderRadius: 30,
        ),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      ),
    );
  }

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('teacher', AppHelper.translate('teacher').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('student', AppHelper.translate('student').toSentenceCase()),
        ],
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedTab.value = value;
          controller.filterList();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedTab.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
            ),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }
}

class ClassMemberController extends GetxController {
  final ClassroomModel classroom;
  ClassMemberController({required this.classroom});

  final TextEditingController searchController = TextEditingController();
  final RxBool isLoading = false.obs;
  final RxString selectedTab = 'all'.obs;
  final RxList<UserModel> teachers = RxList<UserModel>([]);
  final RxList<UserModel> students = RxList<UserModel>([]);
  final RxList<ListItem> filteredItems = RxList<ListItem>([]);
  final dbRefs = Get.find<FirestoreReferences>();
  SchoolSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    getData();
    searchController.addListener(() {
      filterList();
    });
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    // Fetch teachers
    Query teacherQuery = dbRefs.teachingAssignmentRef;
    teacherQuery = teacherQuery.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    teacherQuery = teacherQuery.where('classroom_id', isEqualTo: classroom.id);

    QuerySnapshot teacherSnapshot = await teacherQuery.get();
    List<String> teacherIds = teacherSnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).teacherId ?? 'xxx').toSet().toList();
    List<UserModel> tmpTeachers = await UserService.getUserByListId(teacherIds);

    // Fetch students
    Query studentQuery = dbRefs.studentAdmissionRef;
    studentQuery = studentQuery.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    studentQuery = studentQuery.where('classroom_id', isEqualTo: classroom.id);

    QuerySnapshot studentSnapshot = await studentQuery.get();
    List<String> studentIds = studentSnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId ?? 'xxx').toSet().toList();
    List<UserModel> tmpStudents = await UserService.getUserByListId(studentIds);

    // Sort by name
    tmpTeachers.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    tmpStudents.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    teachers.assignAll(tmpTeachers);
    students.assignAll(tmpStudents);
    filterList();
    isLoading.value = false;
  }

  void filterList() {
    final query = searchController.text.trim().toLowerCase();
    final visibility = selectedTab.value;

    List<UserModel> filteredTeachers = teachers.where((member) => query.isEmpty || (member.name ?? '').toLowerCase().contains(query)).toList();
    filteredTeachers.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    List<UserModel> filteredStudents = students.where((member) => query.isEmpty || (member.name ?? '').toLowerCase().contains(query)).toList();
    filteredStudents.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    List<ListItem> filtered = [];

    if (visibility == 'all' && filteredTeachers.isNotEmpty) {
      filtered.add(HeaderItem('Teachers'));
      filtered.addAll(filteredTeachers.map((u) => MemberItem(u, 'Teacher')));
    } else if (visibility == 'teacher' && filteredTeachers.isNotEmpty) {
      filtered.add(HeaderItem('Teachers'));
      filtered.addAll(filteredTeachers.map((u) => MemberItem(u, 'Teacher')));
    }

    if (visibility == 'all' && filteredStudents.isNotEmpty) {
      filtered.add(HeaderItem('Students'));
      filtered.addAll(filteredStudents.map((u) => MemberItem(u, 'Student')));
    } else if (visibility == 'student' && filteredStudents.isNotEmpty) {
      filtered.add(HeaderItem('Students'));
      filtered.addAll(filteredStudents.map((u) => MemberItem(u, 'Student')));
    }

    filteredItems.assignAll(filtered);
  }

  void refreshData() {
    isLoading.value = true;
    teachers.clear();
    students.clear();
    filteredItems.clear();
    getData();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
