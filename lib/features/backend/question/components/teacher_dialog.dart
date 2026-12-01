import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

class TeacherDialog extends StatefulWidget {
  final String? classroomId;
  final UserModel? selectedTeacher;
  final Function(UserModel?) onTeacherSelected;

  const TeacherDialog({
    super.key,
    this.classroomId,
    this.selectedTeacher,
    required this.onTeacherSelected,
  });

  @override
  State<TeacherDialog> createState() => _TeacherDialogState();
}

class _TeacherDialogState extends State<TeacherDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _teachers = [];
  List<UserModel> _filteredTeachers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
    _searchController.addListener(() {
      setState(() {
        _filteredTeachers = _teachers.where((teacher) {
          final name = teacher.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  Future<void> _fetchTeachers() async {
    try {
      List<UserModel> teachers;
      if (widget.classroomId == null || widget.classroomId!.isEmpty) {
        teachers = await UserService.getUserByType('teacher');
      } else {
        teachers = await UserService.getTeacherByClass(widget.classroomId!);
      }
      setState(() {
        _teachers = teachers;
        _filteredTeachers = teachers;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      // Error handling without snackbar
      debugPrint('Error fetching teachers: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchController,
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(
            context,
            hintText: AppHelper.translate('search').toSentenceCase(),
            borderRadius: 30,
            prefixIcon: Icon(
              EvaIcons.searchOutline,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 300,
          child: _isLoading
              ? const LoadingAnimationWidget()
              : ListView.separated(
                  itemCount: _filteredTeachers.length + 1,
                  separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return ListTile(
                        title: Text(
                          AppHelper.translate('all_teachers').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: widget.selectedTeacher == null ? Theme.of(context).colorScheme.primary : null,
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
                        teacher.name ?? AppHelper.translate('unknown'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: widget.selectedTeacher?.id == teacher.id ? Theme.of(context).colorScheme.primary : null,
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
    );
  }
}
