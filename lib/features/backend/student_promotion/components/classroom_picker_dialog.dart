import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassroomPickerDialog extends StatefulWidget {
  final Rxn<ClassroomModel> selectedClassroom;
  final Function(ClassroomModel?) onClassroomSelected;
  final String? runningYear;

  const ClassroomPickerDialog({
    super.key,
    required this.selectedClassroom,
    required this.onClassroomSelected,
    this.runningYear,
  });

  @override
  State<ClassroomPickerDialog> createState() => _ClassroomPickerDialogState();
}

class _ClassroomPickerDialogState extends State<ClassroomPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<ClassroomModel> _classrooms = [];
  List<ClassroomModel> _filteredClassrooms = [];
  ClassroomModel? selectedClassroom;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchClassrooms();
    _searchController.addListener(() {
      setState(() {
        _filteredClassrooms = _classrooms.where((classroom) {
          final name = classroom.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  Future<void> _fetchClassrooms() async {
    try {
      var classrooms = await AcademyService.getClassroom(runningYear: widget.runningYear);

      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      setState(() {
        _classrooms = classrooms;
        _filteredClassrooms = classrooms;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_classrooms').toSentenceCase());
      }
      debugPrint('Error fetching classrooms: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 600),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_classroom').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 350), // Dibuat sedikit lebih lega
            child: _isLoading
                ? const LoadingAnimationWidget()
                : _filteredClassrooms.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).dividerColor),
                          const SizedBox(height: 16),
                          Text(
                            AppHelper.translate("empty_class"),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Tidak ada kelas untuk tahun ajaran ${widget.runningYear ?? 'ini'}. Silakan buat kelas baru di menu master kelas untuk tahun ajaran yang Anda tuju.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _filteredClassrooms.length + 1,
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                    ),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        final isSelected = selectedClassroom == null;
                        return ListTile(
                          title: Text(
                            AppHelper.translate('all').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? Theme.of(context).colorScheme.primary : null,
                            ),
                          ),
                          trailing: Radio<ClassroomModel?>(
                            value: null,
                            groupValue: selectedClassroom,
                            onChanged: (value) {
                              setState(() {
                                selectedClassroom = value;
                              });
                            },
                          ),
                        );
                      }
                      final classroom = _filteredClassrooms[index - 1];
                      final isSelected = selectedClassroom?.id == classroom.id;
                      return ListTile(
                        title: Text(
                          classroom.name ?? AppHelper.translate('unknown'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Theme.of(context).colorScheme.primary : null,
                          ),
                        ),
                        trailing: Radio<ClassroomModel?>(
                          value: classroom,
                          groupValue: selectedClassroom,
                          onChanged: (value) {
                            setState(() {
                              selectedClassroom = value;
                            });
                          },
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                widget.onClassroomSelected(selectedClassroom);
                Navigator.pop(context);
              },
              child: Text(
                AppHelper.translate('done').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
