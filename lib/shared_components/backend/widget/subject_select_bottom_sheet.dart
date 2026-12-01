// subject_select_bottom_sheet.dart
import 'package:material_ui/material_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class SubjectSelectBottomSheet extends StatefulWidget {
  final List<SubjectModel> subjects;
  final SubjectModel? selectedSubject;
  // Ubah menjadi nullable (SubjectModel?) agar bisa mengirim aksi reset
  final ValueChanged<SubjectModel?> onSubjectSelected;

  const SubjectSelectBottomSheet({
    super.key,
    required this.subjects,
    required this.selectedSubject,
    required this.onSubjectSelected,
  });

  static void show(
    BuildContext context, {
    required List<SubjectModel> subjects,
    required SubjectModel? selectedSubject,
    required ValueChanged<SubjectModel?> onSubjectSelected,
  }) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => SubjectSelectBottomSheet(
        subjects: subjects,
        selectedSubject: selectedSubject,
        onSubjectSelected: onSubjectSelected,
      ),
    );
  }

  @override
  State<SubjectSelectBottomSheet> createState() => _SubjectSelectBottomSheetState();
}

class _SubjectSelectBottomSheetState extends State<SubjectSelectBottomSheet> {
  List<SubjectModel> _filteredSubjects = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredSubjects = widget.subjects;
  }

  void _filterSubjects(String query) {
    setState(() {
      _filteredSubjects = widget.subjects.where((s) => (s.name ?? '').toLowerCase().contains(query.toLowerCase())).toList();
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
                    AppHelper.translate("select_subject"),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                ),
                // Tombol Reset Muncul Jika Ada Subject yang Terpilih
                if (widget.selectedSubject != null)
                  InkWell(
                    onTap: () {
                      widget.onSubjectSelected(null); // Kirim null untuk mereset filter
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
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterSubjects,
              decoration: InputDecoration(
                hintText: "Search subject...",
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
            child: _filteredSubjects.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Text(AppHelper.translate("no_subjects_available"), style: TextStyle(color: theme.disabledColor)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: _filteredSubjects.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ct, index) {
                      final subject = _filteredSubjects[index];
                      final isSelected = widget.selectedSubject?.id == subject.id;

                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          widget.onSubjectSelected(subject);

                          print('testing');
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected ? theme.primaryColor.withOpacity(0.04) : theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06),
                            ),
                          ),
                          child: Row(
                            children: [
                              (subject.image ?? '').isNotEmpty
                                  ? ImageWidget(
                                      imageUrl: subject.image,
                                      borderRadius: 8,
                                      width: 34,
                                      height: 34,
                                    )
                                  : Container(
                                      width: 34,
                                      height: 34,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.cardColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(EvaIcons.bookOpenOutline, size: 18, color: isSelected ? theme.primaryColor : theme.disabledColor),
                                    ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  subject.name ?? '',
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
