import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_event_detail_controller.dart';

// --- DELEGATE UNTUK STICKY TABBAR ---
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyTabBarDelegate({required this.child, this.height = 50.0});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> with SingleTickerProviderStateMixin {
  late OnlineExamEventDetailController controller;
  late TabController _tabController;
  final dateFormat = DateFormat('dd MMM yyyy');

  String _selectedClassId = 'all';
  String _selectedPageSize = 'A4';

  final TextEditingController _cardTitleCtrl = TextEditingController();
  final TextEditingController _cardSubtitleCtrl = TextEditingController();
  final TextEditingController _issuePlaceDateCtrl = TextEditingController();
  final TextEditingController _signerRoleCtrl = TextEditingController();
  final TextEditingController _signerNameCtrl = TextEditingController();
  final TextEditingController _signerNipCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventDetailController(context: context, eventId: widget.eventId));

    // Inisialisasi TabController untuk CustomScrollView tanpa TabBarView
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {}); // Trigger rebuild sliver content saat tab berubah
    });

    controller.event.listen((event) {
      if (event != null) {
        final template = event.cardTemplate ?? {};
        _cardTitleCtrl.text = template['title'] ?? AppHelper.translate("exam_participant_card");
        _cardSubtitleCtrl.text = template['subtitle'] ?? '${AppHelper.translate("academic_year_prefix")} ${event.academicYear}';
        _issuePlaceDateCtrl.text = template['issuePlaceDate'] ?? '${AppHelper.translate("default_issue_place")}, ${dateFormat.format(DateTime.now())}';
        _signerRoleCtrl.text = template['signerRole'] ?? AppHelper.translate("principal");
        _signerNameCtrl.text = template['signerName'] ?? AppHelper.translate("principal_name_placeholder");
        _signerNipCtrl.text = template['signerNip'] ?? AppHelper.translate("nip_placeholder");
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _cardTitleCtrl.dispose();
    _cardSubtitleCtrl.dispose();
    _issuePlaceDateCtrl.dispose();
    _signerRoleCtrl.dispose();
    _signerNameCtrl.dispose();
    _signerNipCtrl.dispose();
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  // ==========================================
  // BOTTOM SHEETS & DIALOGS
  // ==========================================

  void _showSubjectFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(AppHelper.translate("filter_subjects"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Icon(Remix.close_circle_fill, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Obx(
                    () => ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.availableSubjects.length,
                      itemBuilder: (context, index) {
                        final subject = controller.availableSubjects[index];
                        final isSelected = controller.selectedSubjectFilter.value == subject;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                              color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                          trailing: isSelected ? Icon(Remix.check_line, color: Theme.of(context).primaryColor) : null,
                          onTap: () {
                            controller.selectSubjectFilter(subject);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEventInfoBottomSheet(BuildContext context, ExamEventModel event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.5), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 24),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
                      child: Icon(Remix.information_line, color: Theme.of(context).primaryColor, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        AppHelper.translate("online_exam_details"),
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _buildInfoChip(icon: Remix.calendar_event_line, text: "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}", color: const Color(0xFF0EA5E9)),
                    _buildInfoChip(icon: Remix.book_read_line, text: 'T.A ${event.academicYear} • ${AppHelper.translate("semester_short")} ${event.semester}', color: const Color(0xFFF59E0B)),
                    _buildInfoChip(icon: Remix.bookmark_line, text: event.type.toUpperCase(), color: const Color(0xFF10B981)),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  AppHelper.translate("description"),
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  ),
                  child: Text(
                    (event.description == null || event.description!.isEmpty) ? AppHelper.translate("no_description") : event.description!,
                    style: TextStyle(fontSize: 12, height: 1.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoChip({required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  void _showPrintCardsDialog(BuildContext context) {
    setState(() {
      _selectedClassId = 'all';
      _selectedPageSize = 'A4';
    });

    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.code ?? '').toString().compareTo((b.code ?? '').toString()));

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: Theme.of(context).cardColor,
          title: Row(
            children: [
              Icon(Remix.printer_line, color: Theme.of(context).primaryColor, size: 20),
              const SizedBox(width: 10),
              Text(AppHelper.translate("print_participant_card"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                    ),
                    child: Text(
                      AppHelper.translate("print_card_description"),
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppHelper.translate("select_class"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedClassId,
                              isExpanded: true,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 13),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                filled: true,
                                fillColor: Theme.of(context).scaffoldBackgroundColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                ),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text(AppHelper.translate("all_classes"), style: const TextStyle(fontSize: 12)),
                                ),
                                ...sortedClasses.map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name ?? 'Unknown', style: const TextStyle(fontSize: 12)),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setState(() => _selectedClassId = value!),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppHelper.translate("paper_size"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedPageSize,
                              isExpanded: true,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 13),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                filled: true,
                                fillColor: Theme.of(context).scaffoldBackgroundColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                ),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'A4',
                                  child: Text(AppHelper.translate("a4_paper"), style: TextStyle(fontSize: 12)),
                                ),
                                DropdownMenuItem(
                                  value: 'Legal',
                                  child: Text(AppHelper.translate("legal_paper"), style: TextStyle(fontSize: 12)),
                                ),
                              ],
                              onChanged: (value) => setState(() => _selectedPageSize = value!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  Text(
                    AppHelper.translate("customize_card_text_optional"),
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Theme.of(context).primaryColor),
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField(AppHelper.translate("card_title"), _cardTitleCtrl, AppHelper.translate("card_title_hint")),
                  const SizedBox(height: 12),
                  _buildDialogTextField(AppHelper.translate("card_subtitle_year"), _cardSubtitleCtrl, AppHelper.translate("card_subtitle_hint")),
                  const SizedBox(height: 12),
                  _buildDialogTextField(AppHelper.translate("issue_place_date"), _issuePlaceDateCtrl, AppHelper.translate("issue_place_date_hint")),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildDialogTextField(AppHelper.translate("signer_role"), _signerRoleCtrl, AppHelper.translate("signer_role_hint"))),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDialogTextField(AppHelper.translate("signer_name"), _signerNameCtrl, AppHelper.translate("signer_name_hint"))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField(AppHelper.translate("signer_nip"), _signerNipCtrl, AppHelper.translate("signer_nip_hint")),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppHelper.translate("cancel"),
                style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _onPrintSubmit(context),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 0,
                backgroundColor: Theme.of(context).primaryColor,
              ),
              icon: const Icon(Remix.printer_line, size: 16),
              label: Text(AppHelper.translate("save_and_print"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDialogTextField(String label, TextEditingController controller, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), // 45px height
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            isDense: true,
          ),
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  void _onPrintSubmit(BuildContext context) {
    Navigator.pop(context);
    final templateData = {
      'title': _cardTitleCtrl.text.trim(),
      'subtitle': _cardSubtitleCtrl.text.trim(),
      'issuePlaceDate': _issuePlaceDateCtrl.text.trim(),
      'signerRole': _signerRoleCtrl.text.trim(),
      'signerName': _signerNameCtrl.text.trim(),
      'signerNip': _signerNipCtrl.text.trim(),
    };
    final pageFormat = _selectedPageSize == 'Legal' ? PdfPageFormat.legal : PdfPageFormat.a4;
    controller.saveTemplateAndPrint(
      context,
      classId: _selectedClassId == 'all' ? 'all' : _selectedClassId,
      pageFormat: pageFormat,
      templateData: templateData,
    );
  }

  // ==========================================
  // TAB CONTENT BUILDER (Sliver)
  // ==========================================
  Widget _buildSliverTabContent(List<OnlineExamModel> exams, String emptyMsg, bool isDark) {
    if (exams.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), shape: BoxShape.circle),
                child: Icon(Remix.stack_line, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.4)),
              ),
              const SizedBox(height: 16),
              Text(
                emptyMsg,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ],
          ).animate().fade().scale(curve: Curves.easeOutBack),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, ResponsiveBuilder.isDesktop(context) ? 24 : 100),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: _buildModernTimelineCard(context, exams[index], index, isDark),
                ),
              ),
            );
          },
          childCount: exams.length,
        ),
      ),
    );
  }

  Widget _buildModernTimelineCard(BuildContext context, OnlineExamModel exam, int index, bool isDark) {
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;
    final borderColor = isDark ? Colors.white10 : Colors.grey.shade200;

    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeFormat = DateFormat('HH:mm');

    DateTime? earliestStart;
    DateTime? latestEnd;
    for (var classId in relevantClassIds) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) earliestStart = schedule.start;
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) latestEnd = schedule.end;
      }
    }

    earliestStart ??= DateTime.now();
    latestEnd ??= earliestStart.add(Duration(minutes: exam.durationMinutes));

    final List<Color> softAccents = [
      const Color(0xFF5B8DEF),
      const Color(0xFF23C16B),
      const Color(0xFFE56A63),
      const Color(0xFFF6C23E),
      const Color(0xFF0EA5E9),
    ];
    final accentColor = softAccents[index % softAccents.length];
    final softBgColor = accentColor.withOpacity(0.08);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: accentColor.withOpacity(0.05),
            onTap: () {
              context.push('${AppUrl.onlineExamEvent}/${controller.eventId}/exam-details/${exam.id}');
            },
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 80,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.02),
                      border: Border(right: BorderSide(color: borderColor)),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          monthFormat.format(earliestStart).toUpperCase(),
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: accentColor, letterSpacing: 0.5),
                        ),
                        Text(
                          dayFormat.format(earliestStart),
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: accentColor, height: 1.1),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeFormat.format(earliestStart),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: accentColor),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Icon(Remix.arrow_down_line, size: 14, color: onSurfaceColor.withOpacity(0.2)),
                        ),

                        Text(
                          monthFormat.format(latestEnd).toUpperCase(),
                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFFE56A63), letterSpacing: 0.5),
                        ),
                        Text(
                          dayFormat.format(latestEnd),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFFE56A63), height: 1.1),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeFormat.format(latestEnd),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFFE56A63)),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: softBgColor, borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              subjectName,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: accentColor, letterSpacing: 0.5),
                            ),
                          ),
                          const SizedBox(height: 8),

                          Text(
                            exam.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              height: 1.3,
                              color: onSurfaceColor,
                            ),
                          ),
                          const SizedBox(height: 10),

                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.group_line, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  controller.getClassNames(relevantClassIds),
                                  style: TextStyle(fontSize: 11, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.file_text_line, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.numberOfQuestions ?? exam.questions?.length ?? 0} ${AppHelper.translate("questions_count")}",
                                style: TextStyle(fontSize: 11, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                              ),

                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Text("•", style: TextStyle(fontSize: 12, color: onSurfaceColor.withOpacity(0.2))),
                              ),

                              Icon(Remix.time_line, size: 14, color: onSurfaceColor.withOpacity(0.4)),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.durationMinutes} ${AppHelper.translate("minutes_count")}",
                                style: TextStyle(fontSize: 11, color: onSurfaceColor.withOpacity(0.6), fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (!ResponsiveBuilder.isMobile(context))
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            height: 32,
                            width: 32,
                            decoration: BoxDecoration(color: softBgColor, shape: BoxShape.circle),
                            child: Icon(Remix.arrow_right_line, color: accentColor, size: 16),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fade(duration: 400.ms, delay: (index * 50).ms).slideY(begin: 0.05, duration: 400.ms, curve: Curves.easeOutQuart);
  }

  // ==========================================
  // UI BUILDER UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("exam_event_details_title"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 22),
        ),
        // --- MORE BUTTON DI APPBAR (DI LUAR CARD) ---
        actions: [
          Obx(() {
            if (controller.event.value == null) return const SizedBox.shrink();

            final event = controller.event.value!;
            final hasFilter = controller.selectedSubjectFilter.value != 'Semua Mata Pelajaran';
            final userRole = controller.userController.userData.value?.role;
            final isAdmin = userRole == 'admin';

            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  controller.isExporting.value || controller.isPrinting.value
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(width: 18, height: 18, child: LoadingAnimationWidget()),
                        )
                      : Theme(
                          data: Theme.of(context).copyWith(
                            popupMenuTheme: PopupMenuThemeData(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 4,
                            ),
                          ),
                          child: PopupMenuButton<String>(
                            icon: Icon(Remix.more_2_fill, color: textMain, size: 20),
                            color: cardBg,
                            onSelected: (value) {
                              if (value == 'filter') {
                                _showSubjectFilterBottomSheet(context);
                              } else if (value == 'detail') {
                                _showEventInfoBottomSheet(context, event);
                              } else if (value == 'print') {
                                _showPrintCardsDialog(context);
                              } else if (value == 'export') {
                                controller.exportAllResultsToExcel(context);
                              } else if (value == 'print_detail_pdf') {
                                controller.printDetailedReportPdf(context);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'filter',
                                height: 40,
                                child: Row(
                                  children: [
                                    Icon(Remix.filter_3_line, size: 16, color: textSub),
                                    const SizedBox(width: 10),
                                    Text(AppHelper.translate("filter_subjects"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'detail',
                                height: 40,
                                child: Row(
                                  children: [
                                    Icon(Remix.information_line, size: 16, color: textSub),
                                    const SizedBox(width: 10),
                                    Text(AppHelper.translate("online_exam_details"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                  ],
                                ),
                              ),
                              if (isAdmin) ...[
                                PopupMenuDivider(height: 1, color: borderColor),
                                PopupMenuItem(
                                  value: 'print',
                                  height: 40,
                                  child: Row(
                                    children: [
                                      Icon(Remix.printer_line, size: 16, color: textSub),
                                      const SizedBox(width: 10),
                                      Text(AppHelper.translate("print_participant_card"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'export',
                                  height: 40,
                                  child: Row(
                                    children: [
                                      Icon(Remix.download_2_line, size: 16, color: textSub),
                                      const SizedBox(width: 10),
                                      Text(AppHelper.translate("recap_all_scores"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'print_detail_pdf',
                                  height: 40,
                                  child: Row(
                                    children: [
                                      Icon(Remix.book_read_line, size: 16, color: textSub),
                                      const SizedBox(width: 10),
                                      Text(AppHelper.translate("detailed_report_pdf"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                  if (hasFilter && !controller.isExporting.value)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: primaryColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: scaffoldBg, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // Max Width Wrapper 1000
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
              boxShadow: [
                if (!isMobile && !isDark) BoxShadow(color: primaryColor.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  Obx(() {
                    if (controller.event.value == null && !controller.isLoading.value) {
                      return Center(child: Text(AppHelper.translate("event_not_found")));
                    }

                    if (controller.event.value != null) {
                      final event = controller.event.value!;

                      return CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          // --- SCROLLABLE TITLE ---
                          SliverToBoxAdapter(
                            child: Container(
                              color: Colors.transparent,
                              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                              child: Text(
                                event.title,
                                style: TextStyle(fontWeight: FontWeight.w700, height: 1.3, fontSize: 18, color: textMain),
                              ),
                            ),
                          ),
                          // --- STICKY TABBAR ---
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _StickyTabBarDelegate(
                              height: 50.0,
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  border: Border(bottom: BorderSide(color: borderColor)),
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: TabBar(
                                    controller: _tabController,
                                    isScrollable: !isMobile, // Tidak scrollable di mobile
                                    tabAlignment: isMobile ? null : TabAlignment.start,
                                    indicatorSize: isMobile ? TabBarIndicatorSize.tab : TabBarIndicatorSize.label, // Full width di mobile
                                    dividerColor: Colors.transparent,
                                    indicatorWeight: 2.5,
                                    indicatorColor: primaryColor,
                                    labelColor: primaryColor,
                                    labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                    unselectedLabelColor: textSub,
                                    unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                                    padding: isMobile ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
                                    tabs: [
                                      Tab(text: AppHelper.translate("today")),
                                      Tab(text: AppHelper.translate("upcoming")),
                                      Tab(text: AppHelper.translate("completed")),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // --- TAB CONTENT DISESUAIKAN DENGAN INDEX ---
                          _buildSliverTabContent(
                            _tabController.index == 0
                                ? controller.activeExams
                                : _tabController.index == 1
                                ? controller.upcomingExams
                                : controller.completedExams,
                            _tabController.index == 0
                                ? AppHelper.translate("no_active_exams_today")
                                : _tabController.index == 1
                                ? AppHelper.translate("no_upcoming_exams")
                                : AppHelper.translate("no_exam_history"),
                            isDark,
                          ),
                        ],
                      );
                    }
                    return const SizedBox.shrink();
                  }),

                  // Loading Overlay
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
