import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SubjectPickerDialog extends StatefulWidget {
  final Rxn<SubjectModel> selectedSubject;
  final Function(SubjectModel?) onSubjectSelected;

  const SubjectPickerDialog({
    super.key,
    required this.selectedSubject,
    required this.onSubjectSelected,
  });

  @override
  State<SubjectPickerDialog> createState() => _SubjectPickerDialogState();
}

class _SubjectPickerDialogState extends State<SubjectPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<SubjectModel> _subjects = [];
  List<SubjectModel> _filteredSubjects = [];
  SubjectModel? selectedSubject;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    selectedSubject = widget.selectedSubject.value;
    _fetchSubjects();
    _searchController.addListener(() {
      setState(() {
        _filteredSubjects = _subjects.where((subject) {
          final name = subject.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  Future<void> _fetchSubjects() async {
    try {
      final subjects = await AcademyService.getSubject('');
      setState(() {
        _subjects = subjects;
        _filteredSubjects = subjects;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_subjects').toSentenceCase());
      }
      debugPrint('Error fetching subjects: $e');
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
      constraints: BoxConstraints(maxWidth: 600),
      margin: EdgeInsets.all(kSpacing),
      padding: EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_subject').toTitleCase(),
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
            constraints: BoxConstraints(maxHeight: 300),
            child: _isLoading
                ? LoadingAnimationWidget()
                : ListView.separated(
                    itemCount: _filteredSubjects.length + 1,
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                    ),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        final isSelected = selectedSubject == null;
                        return ListTile(
                          title: Text(
                            AppHelper.translate('all').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? Theme.of(context).colorScheme.primary : null,
                            ),
                          ),
                          trailing: Radio<SubjectModel?>(
                            value: null,
                            groupValue: selectedSubject,
                            onChanged: (value) {
                              setState(() {
                                selectedSubject = value;
                              });
                            },
                          ),
                        );
                      }
                      final subject = _filteredSubjects[index - 1];
                      final isSelected = selectedSubject?.id == subject.id;
                      return ListTile(
                        title: Text(
                          subject.name ?? AppHelper.translate('unknown'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Theme.of(context).colorScheme.primary : null,
                          ),
                        ),
                        trailing: Radio<SubjectModel?>(
                          value: subject,
                          groupValue: selectedSubject,
                          onChanged: (value) {
                            setState(() {
                              selectedSubject = value;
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
                widget.onSubjectSelected(selectedSubject);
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
