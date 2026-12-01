import 'package:material_ui/material_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ClassroomSelectBottomSheet extends StatelessWidget {
  final List<ClassroomModel> classrooms;
  final ClassroomModel? selectedClassroom;
  final ValueChanged<ClassroomModel> onClassroomSelected;

  const ClassroomSelectBottomSheet({
    super.key,
    required this.classrooms,
    required this.selectedClassroom,
    required this.onClassroomSelected,
  });

  static void show(
    BuildContext context, {
    required List<ClassroomModel> classrooms,
    required ClassroomModel? selectedClassroom,
    required ValueChanged<ClassroomModel> onClassroomSelected,
  }) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => ClassroomSelectBottomSheet(
        classrooms: classrooms,
        selectedClassroom: selectedClassroom,
        onClassroomSelected: onClassroomSelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75, minHeight: 300),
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate("switch_classroom"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                    letterSpacing: 0.2,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.scaffoldBackgroundColor,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(32, 32),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              shrinkWrap: true,
              itemCount: classrooms.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final classroom = classrooms[index];
                final isSelected = selectedClassroom?.id == classroom.id;

                return InkWell(
                  onTap: () {
                    onClassroomSelected(classroom);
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
                          imageUrl: classroom.image,
                          height: 36,
                          width: 36,
                          borderRadius: 10,
                          initial: AppHelper.getInitials(classroom.name),
                          bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
                          initialFontSize: 13,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                classroom.name ?? '',
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  fontSize: 13,
                                  color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(EvaIcons.hash, size: 10, color: theme.disabledColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    classroom.code ?? '-',
                                    style: TextStyle(fontSize: 11, color: theme.disabledColor),
                                  ),
                                ],
                              ),
                            ],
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
