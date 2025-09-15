import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_bottomshet.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuestionGroupScreen extends StatefulWidget {
  const QuestionGroupScreen({super.key});

  @override
  State<QuestionGroupScreen> createState() => _QuestionGroupScreenState();
}

class _QuestionGroupScreenState extends State<QuestionGroupScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel get user => Get.find<UserController>().userData.value ?? UserModel();
  List<QuestionGroupModel> listData = [];
  List<QuestionGroupModel> filteredListData = [];
  final TextEditingController titleController = TextEditingController();
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();
  final Rxn<UserModel> filterTeacher = Rxn<UserModel>();
  List<UserModel> teacherList = [];
  bool loading = false;
  bool bodyLoading = true;

  void getData() async {
    if (loading) return;

    setState(() {
      loading = true;
    });

    QuerySnapshot snapshot;
    if (isAdmin) {
      snapshot = await dbRefs.questionGroupRef.get();
    } else {
      snapshot = await dbRefs.questionGroupRef.where('author_id', isEqualTo: user.id ?? fiEqualSafety).get();
    }

    var futureLoop = snapshot.docs.map((document) async {
      QuestionGroupModel data = QuestionGroupModel.fromFirestore(document);
      listData.add(data);
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    if (isAdmin) {
      await fetchTeachers();
    }

    setState(() {
      loading = false;
      bodyLoading = false;
      filteredListData = List.from(listData);
    });
  }

  Future<void> fetchTeachers() async {
    teacherList = await UserService.getUserByType('teacher') ?? [];
    setState(() {});
  }

  void filterData() {
    setState(() {
      if (isAdmin && filterTeacher.value != null) {
        filteredListData = listData.where((group) => group.authorId == filterTeacher.value!.id).toList();
      } else {
        filteredListData = List.from(listData);
      }
    });
  }

  void addData() async {
    if (loading || user.id == null) return;

    if (isAdmin && selectedTeacher.value == null) {
      AppSnackbar.error(context, tr('select_teacher_required').toSentenceCase());
      return;
    }

    setState(() => loading = true);
    DocumentReference ref = dbRefs.questionGroupRef.doc();
    String authorId = isAdmin ? selectedTeacher.value!.id! : user.id!;
    List<String?> authorisedUsers = [authorId];

    QuestionGroupModel data = QuestionGroupModel(
      id: ref.id,
      authorId: authorId,
      authorisedUsers: authorisedUsers,
      title: titleController.text,
    );
    await ref.set(data.toFirestore(), SetOptions(merge: true));
    if (mounted) Navigator.pop(context);
    setState(() {
      loading = false;
      listData.insert(0, data);
      debugPrint('Added group for teacher: ${data.authorId}');
      filterData();
    });
  }

  void updateData({required QuestionGroupModel group}) async {
    if (loading || user.id == null) return;

    if (isAdmin && selectedTeacher.value == null) {
      AppSnackbar.error(context, tr('select_teacher_required').toSentenceCase());
      return;
    }

    setState(() => loading = true);
    DocumentReference ref = dbRefs.questionGroupRef.doc(group.id);
    String authorId = isAdmin ? selectedTeacher.value!.id! : group.authorId!;
    List<String?> authorisedUsers = {...group.authorisedUsers, authorId}.toList();

    QuestionGroupModel data = QuestionGroupModel(
      id: group.id,
      authorId: authorId,
      authorisedUsers: authorisedUsers,
      title: titleController.text,
      createdAt: group.createdAt,
    );
    await ref.set(data.toFirestore(), SetOptions(merge: true));
    if (mounted) Navigator.pop(context);
    setState(() {
      loading = false;
      int index = listData.indexWhere((element) => element.id == group.id);
      if (index != -1) {
        listData[index] = data;
      }
      debugPrint('Updated group for teacher: ${data.authorId}');
      filterData();
    });
  }

  bool get isAdmin => user.role == 'admin';

  void _showTeacherFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            tr('filter_by_teacher').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 800),
            child: GroupTeacherFilterDialog(
              teacherList: teacherList,
              onTeacherSelected: (teacher) {
                filterTeacher.value = teacher;
                filterData();
                Navigator.pop(dialogContext);
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                tr('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('question_group').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: () async {
              titleController.text = '';
              selectedTeacher.value = null;
              if (isAdmin && teacherList.isEmpty) {
                await fetchTeachers();
              }
              if (context.mounted) AppBottomSheet.show(context: context, child: groupForm());
            },
            icon: Icon(Remix.add_line),
          ),
        ],
      ),
      body: bodyLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: EdgeInsets.symmetric(vertical: 10, horizontal: 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isAdmin)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: OutlinedButton.icon(
                            onPressed: _showTeacherFilterDialog,
                            icon: const Icon(Icons.group),
                            label: Text(tr('filter_by_teacher').toSentenceCase()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.primary,
                              side: BorderSide(color: Theme.of(context).colorScheme.primary),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filteredListData.isEmpty
                        ? Center(child: Text(tr('no_data').toSentenceCase()))
                        : ListView.builder(
                            itemCount: filteredListData.length,
                            itemBuilder: (context, index) {
                              final group = filteredListData[index];
                              final teacher = teacherList.firstWhereOrNull((element) => element.id == group.authorId) ?? UserModel(name: tr('unknown'));
                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                child: ListTile(
                                  title: Text(
                                    group.title ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                  ),
                                  subtitle: isAdmin
                                      ? Text(
                                          teacher.name ?? tr('unknown'),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: Colors.grey.shade600),
                                        )
                                      : null,
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        onPressed: () async {
                                          titleController.text = group.title ?? '';
                                          selectedTeacher.value = teacherList.firstWhereOrNull((element) => element.id == group.authorId);
                                          if (isAdmin && teacherList.isEmpty) {
                                            await fetchTeachers();
                                          }
                                          if (context.mounted) {
                                            AppBottomSheet.show(
                                              context: context,
                                              child: groupForm(group: group),
                                            );
                                          }
                                        },
                                        icon: const Icon(Remix.edit_box_line),
                                        iconSize: 20,
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          AppDialog.show(
                                            context: context,
                                            title: tr('delete_confirmation').toTitleCase(),
                                            content: tr('delete_item_confirmation').toSentenceCase(),
                                            confirmText: tr('delete').toTitleCase(),
                                            cancelText: tr('cancel').toTitleCase(),
                                            onConfirm: () async {
                                              await dbRefs.questionGroupRef.doc(group.id).delete();
                                              setState(() {
                                                listData.removeWhere((element) => element.id == group.id);
                                                filterData();
                                              });
                                            },
                                          );
                                        },
                                        icon: const Icon(Remix.delete_bin_4_line),
                                        iconSize: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget groupForm({QuestionGroupModel? group}) => SingleChildScrollView(
    child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.all(15),
      child: EasySeparatedColumn(
        crossAxisAlignment: CrossAxisAlignment.start,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                tr('question_group').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                ),
              ),
            ),
          ),
          FormBuilderTextField(
            name: 'title',
            controller: titleController,
            decoration: InputDecoration(
              hintText: tr('title').toSentenceCase(),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (isAdmin)
            DropdownSearchFieldWidget<UserModel>(
              labelText: '${tr('select_teacher').toTitleCase()}*',
              hintText: tr('select_teacher').toSentenceCase(),
              selectedValue: selectedTeacher.value,
              asyncItems: (p0) async => await UserService.getUserByType('teacher') ?? [],
              itemAsString: (UserModel item) => item.name ?? item.id ?? '',
              onChanged: (item) => selectedTeacher.value = item,
              compareFn: (i, s) => i.id == s.id,
            ),
          const SizedBox(height: 10),
          DynamicButton(
            onTap: () => group == null ? addData() : updateData(group: group),
            backgroundColor: Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
            builder: (isHovered) => loading
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    tr('save').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isHovered ? Colors.white70 : Colors.white,
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

class GroupTeacherFilterDialog extends StatefulWidget {
  final List<UserModel> teacherList;
  final Function(UserModel?) onTeacherSelected;

  const GroupTeacherFilterDialog({super.key, required this.teacherList, required this.onTeacherSelected});

  @override
  _GroupTeacherFilterDialogState createState() => _GroupTeacherFilterDialogState();
}

class _GroupTeacherFilterDialogState extends State<GroupTeacherFilterDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _filteredTeachers = [];

  @override
  void initState() {
    super.initState();
    _filteredTeachers = widget.teacherList.toList();
    _searchController.addListener(() {
      setState(() {
        _filteredTeachers = widget.teacherList.where((teacher) {
          final name = teacher.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: tr('search_teachers').toSentenceCase(),
                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: Colors.grey.shade500,
                ),
                prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 300,
            child: ListView.separated(
              itemCount: _filteredTeachers.length + 1,
              separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade200),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    title: Text(
                      tr('all_teachers').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                    onTap: () {
                      widget.onTeacherSelected(null);
                    },
                  );
                }
                final teacher = _filteredTeachers[index - 1];
                return ListTile(
                  title: Text(
                    teacher.name ?? tr('unknown'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 16,
                      color: Colors.black87,
                    ),
                  ),
                  onTap: () {
                    widget.onTeacherSelected(teacher);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
