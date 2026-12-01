// teacher_select_bottom_sheet.dart
import 'package:material_ui/material_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

class TeacherSelectBottomSheet extends StatefulWidget {
  final UserModel? selectedTeacher;
  // Ubah menjadi nullable (UserModel?) agar bisa mengirim aksi reset
  final ValueChanged<UserModel?> onTeacherSelected;

  const TeacherSelectBottomSheet({
    super.key,
    required this.selectedTeacher,
    required this.onTeacherSelected,
  });

  static void show(
    BuildContext context, {
    required UserModel? selectedTeacher,
    required ValueChanged<UserModel?> onTeacherSelected,
  }) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => TeacherSelectBottomSheet(
        selectedTeacher: selectedTeacher,
        onTeacherSelected: onTeacherSelected,
      ),
    );
  }

  @override
  State<TeacherSelectBottomSheet> createState() => _TeacherSelectBottomSheetState();
}

class _TeacherSelectBottomSheetState extends State<TeacherSelectBottomSheet> {
  List<UserModel> _teachers = [];
  List<UserModel> _filteredTeachers = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadTeachers();
  }

  Future<void> _loadTeachers() async {
    try {
      final fetched = await UserService.getUserByType('teacher');
      setState(() {
        _teachers = fetched;
        _filteredTeachers = fetched;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _filterTeachers(String query) {
    setState(() {
      _filteredTeachers = _teachers.where((t) => (t.name ?? '').toLowerCase().contains(query.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7, minHeight: 300),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppHelper.translate("select_teacher"),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                ),
                // Tombol Reset Muncul Jika Ada Teacher yang Terpilih
                if (widget.selectedTeacher != null)
                  InkWell(
                    onTap: () {
                      widget.onTeacherSelected(null); // Kirim null untuk mereset filter
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text(
                        AppHelper.translate("reset_label"),
                        style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                  style: IconButton.styleFrom(backgroundColor: theme.scaffoldBackgroundColor),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterTeachers,
              decoration: InputDecoration(
                hintText: "Search teacher...",
                prefixIcon: const Icon(EvaIcons.searchOutline, size: 18),
                isDense: true,
                filled: true,
                fillColor: theme.scaffoldBackgroundColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: _isLoading
                ? const Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget())
                : _filteredTeachers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(AppHelper.translate("no_teachers_found"), style: TextStyle(color: theme.disabledColor)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: _filteredTeachers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, index) {
                      final teacher = _filteredTeachers[index];
                      final isSelected = widget.selectedTeacher?.id == teacher.id;

                      return InkWell(
                        onTap: () {
                          widget.onTeacherSelected(teacher);
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected ? theme.primaryColor.withOpacity(0.04) : theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06),
                            ),
                          ),
                          child: Row(
                            children: [
                              ImageWidget(
                                imageUrl: teacher.image,
                                height: 30,
                                width: 30,
                                borderRadius: 20,
                                bgColor: AppHelper.getBgImageColor(teacher.id),
                                initial: AppHelper.getInitials(teacher.name),
                                initialFontSize: 11,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  teacher.name ?? '',
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                    fontSize: 13,
                                    color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              if (isSelected) Icon(EvaIcons.checkmarkCircle2, color: theme.primaryColor, size: 20),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
