import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/student_marks_form_controller.dart';

class StudentMarksFormScreen extends StatefulWidget {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final String teacherId;
  final StudentMarksModel? initialMark;

  const StudentMarksFormScreen({
    super.key,
    required this.classroom,
    required this.subject,
    required this.teacherId,
    this.initialMark,
  });

  @override
  State<StudentMarksFormScreen> createState() => _StudentMarksFormScreenState();
}

class _StudentMarksFormScreenState extends State<StudentMarksFormScreen> {
  late StudentMarksFormController controller;
  final TextEditingController _searchController = TextEditingController();
  final double _cardRadius = 15.0;

  final Color _emerald = const Color(0xFF10B981);
  final Color _amber = const Color(0xFFF59E0B);
  final Color _rose = const Color(0xFFF43F5E);
  final Color _blue = const Color(0xFF3B82F6);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      StudentMarksFormController(
        classroom: widget.classroom,
        subject: widget.subject,
        initialMark: widget.initialMark,
        context: context,
        teacherId: widget.teacherId,
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (Get.isRegistered<StudentMarksFormController>()) {
      Get.delete<StudentMarksFormController>();
    }
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => Theme.of(context).dividerColor;
  Color get _subtleText => Theme.of(context).hintColor;
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.08 : 0.03),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  Color _getScoreColor(double? score, double maxScore) {
    if (score == null || maxScore <= 0) return _subtleText;
    final pct = (score / maxScore) * 100.0;
    if (pct >= 80) return _emerald;
    if (pct >= 60) return _amber;
    return _rose;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value && !controller.firstLoading.value,
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.75),
        progressIndicator: const LoadingAnimationWidget(),
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: _buildAppBar(context),
          body: controller.firstLoading.value ? const Center(child: LoadingAnimationWidget()) : _buildMainContent(context),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      title: Column(
        children: [
          Text(
            widget.initialMark != null ? AppHelper.translate('edit_mark').toTitleCase() : AppHelper.translate('add_mark').toTitleCase(),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          Text(
            '${widget.classroom.name ?? ""} • ${widget.subject.name ?? ""}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: _subtleText),
          ),
        ],
      ),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: _cardColor,
          child: IconButton(
            icon: Icon(
              EvaIcons.arrowBackOutline,
              color: Theme.of(context).colorScheme.onSurface,
              size: 18,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: DynamicButton(
            isLoading: controller.saving.value,
            onTap: () => controller.saveMarks(context),
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            builder: (isHovered) => Row(
              children: [
                const Icon(Symbols.save, size: 17, color: Colors.white),
                const SizedBox(width: 5),
                Text(
                  AppHelper.translate('save').toSentenceCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24 : 14,
            vertical: isDesktop ? 14 : 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Assessment Metadata & Direct MarkType Chips Card
              _buildMarkDetailsCard(isDesktop),
              SizedBox(height: isDesktop ? 14 : 10),

              // 2. Live Grade Analytics, Distribution Bar & Quick Fill Tools
              _buildLiveAnalyticsAndQuickFillCard(isDesktop),
              SizedBox(height: isDesktop ? 14 : 10),

              // 3. Student Search & Status Filter Strip
              _buildStudentFilterHeader(isDesktop),
              const SizedBox(height: 10),

              // 4. Student Score List / Table
              if (isDesktop) _buildDesktopStudentTable() else _buildMobileStudentList(),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. ASSESSMENT DETAILS CARD (Compact Mobile 3-Column Strip + Rich Desktop)
  // ===========================================================================
  Widget _buildMarkDetailsCard(bool isDesktop) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isDesktop ? 18 : 12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        boxShadow: _softShadow,
        border: Border.all(color: _dividerColor.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: MarkType Interactive Selector Pills
          Obx(() {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: MarkType.values.map((type) {
                  final bool isSelected = controller.selectedMarkType.value == type;
                  final String? typeStr = StudentMarksModel.markTypeString(type);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => controller.selectedMarkType.value = type,
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: EdgeInsets.symmetric(
                          horizontal: isDesktop ? 11 : 9,
                          vertical: isDesktop ? 6 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? _primaryColor.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? _primaryColor : _dividerColor.withOpacity(0.12),
                            width: isSelected ? 1.2 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                              size: 13,
                              color: isSelected ? _primaryColor : _subtleText,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              typeStr != null ? AppHelper.translate(typeStr).toTitleCase() : '-',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? _primaryColor : theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }),

          SizedBox(height: isDesktop ? 14 : 10),

          // Row 2 & 3: Compact Mobile Layout vs Desktop Layout
          if (isDesktop) ...[
            Row(
              children: [
                Expanded(flex: 5, child: _buildTitleField(theme)),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _buildMaxScoreField(theme)),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _buildWeightField(theme)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(flex: 6, child: _buildDescriptionField(theme)),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: _buildDatePickerButton(theme)),
              ],
            ),
          ] else ...[
            _buildTitleField(theme),
            const SizedBox(height: 8),
            // Single 3-Column Row on Mobile for Max Score + Weight + Date!
            Row(
              children: [
                Expanded(flex: 3, child: _buildMaxScoreField(theme)),
                const SizedBox(width: 7),
                Expanded(flex: 3, child: _buildWeightField(theme)),
                const SizedBox(width: 7),
                Expanded(flex: 4, child: _buildDatePickerButton(theme)),
              ],
            ),
            const SizedBox(height: 8),
            _buildDescriptionField(theme),
          ],
        ],
      ),
    );
  }

  Widget _buildTitleField(ThemeData theme) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.titleTX,
        onChanged: (v) => controller.titleRx.value = v,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: AppHelper.translate('title'),
          labelStyle: TextStyle(fontSize: 11, color: _subtleText),
          hintText: AppHelper.translate('enter_title'),
          prefixIcon: Icon(Remix.file_text_line, size: 15, color: _primaryColor),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
        ),
      ),
    );
  }

  Widget _buildMaxScoreField(ThemeData theme) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.maxScoreTX,
        onChanged: (v) {
          controller.maxScoreRx.value = v;
          controller.studentMarksStatus.refresh();
        },
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: 'Maks',
          labelStyle: TextStyle(fontSize: 10.5, color: _subtleText),
          prefixIcon: Icon(Remix.award_line, size: 14, color: _emerald),
          prefixIconConstraints: const BoxConstraints(minWidth: 30),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
        ),
      ),
    );
  }

  Widget _buildWeightField(ThemeData theme) {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.weightTX,
        onChanged: (v) => controller.weightRx.value = v,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: 'Bobot %',
          labelStyle: TextStyle(fontSize: 10.5, color: _subtleText),
          prefixIcon: Icon(Remix.percent_line, size: 14, color: _amber),
          prefixIconConstraints: const BoxConstraints(minWidth: 30),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
        ),
      ),
    );
  }

  Widget _buildDescriptionField(ThemeData theme) {
    return SizedBox(
      height: 36,
      child: TextField(
        controller: controller.descriptionTX,
        onChanged: (v) => controller.descriptionRx.value = v,
        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          labelText: '${AppHelper.translate('description')} (Opsional)',
          labelStyle: TextStyle(fontSize: 10.5, color: _subtleText),
          hintText: AppHelper.translate('add_description'),
          prefixIcon: Icon(Remix.sticky_note_line, size: 14, color: _subtleText),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
          ),
        ),
      ),
    );
  }

  Widget _buildDatePickerButton(ThemeData theme) {
    return Obx(
      () => InkWell(
        onTap: () => controller.selectDateTime(context),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _dividerColor.withOpacity(0.08)),
          ),
          child: Row(
            children: [
              Icon(Remix.calendar_event_line, size: 14, color: _primaryColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  controller.dateTime.value == null ? AppHelper.translate('not_set') : controller.timestampToString(controller.dateTime.value),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. LIVE REAL-TIME DISTRIBUTION BAR & QUICK FILL TOOLS (Compact)
  // ===========================================================================
  Widget _buildLiveAnalyticsAndQuickFillCard(bool isDesktop) {
    final theme = Theme.of(context);

    return Obx(() {
      final stats = controller.liveGradeStats;
      final int graded = (stats['graded'] ?? 0).toInt();
      final int ungraded = (stats['ungraded'] ?? 0).toInt();
      final int safe = (stats['safe'] ?? 0).toInt();
      final int warning = (stats['warning'] ?? 0).toInt();
      final int remedial = (stats['remedial'] ?? 0).toInt();
      final double avg = (stats['average'] ?? 0).toDouble();
      final double hi = (stats['highest'] ?? 0).toDouble();
      final double lo = (stats['lowest'] ?? 0).toDouble();
      final int total = controller.listStudent.length;

      return Container(
        padding: EdgeInsets.all(isDesktop ? 16 : 11),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(_cardRadius),
          boxShadow: _softShadow,
          border: Border.all(color: _dividerColor.withOpacity(0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Remix.bar_chart_box_line, size: 15, color: _primaryColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Dinilai: $graded/$total Siswa • Rata-rata: ${avg.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (ungraded > 0)
                  InkWell(
                    onTap: () => _showQuickFillDialog(context),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _primaryColor.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.magic_line, size: 11.5, color: _primaryColor),
                          const SizedBox(width: 4),
                          Text(
                            'Isi $ungraded Kosong',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // Multi-Segment Distribution Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 6,
                child: total == 0
                    ? Container(color: _dividerColor.withOpacity(0.1))
                    : Row(
                        children: [
                          if (safe > 0)
                            Expanded(
                              flex: safe,
                              child: Container(color: _emerald),
                            ),
                          if (warning > 0)
                            Expanded(
                              flex: warning,
                              child: Container(color: _amber),
                            ),
                          if (remedial > 0)
                            Expanded(
                              flex: remedial,
                              child: Container(color: _rose),
                            ),
                          if (ungraded > 0)
                            Expanded(
                              flex: ungraded,
                              child: Container(color: _dividerColor.withOpacity(0.15)),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 8),

            // Compact Horizontal Scrollable Legend Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildMiniStatPill('≥80%: $safe', _emerald),
                  const SizedBox(width: 6),
                  _buildMiniStatPill('60–79%: $warning', _amber),
                  const SizedBox(width: 6),
                  _buildMiniStatPill('<60%: $remedial', _rose),
                  const SizedBox(width: 6),
                  _buildMiniStatPill('Tertinggi: ${hi.toStringAsFixed(0)}', _blue),
                  const SizedBox(width: 6),
                  _buildMiniStatPill('Terendah: ${lo.toStringAsFixed(0)}', _subtleText),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildMiniStatPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  void _showQuickFillDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Isi Nilai Siswa yang Masih Kosong',
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan nilai default (0 - ${controller.currentMaxScore.toInt()}) untuk mengisi seluruh siswa yang belum memiliki nilai:',
              style: TextStyle(fontSize: 12, color: _subtleText),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.quickFillScoreTX,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Contoh: 75',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(AppHelper.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _primaryColor),
            onPressed: () {
              final val = double.tryParse(controller.quickFillScoreTX.text.trim());
              if (val != null) {
                controller.fillEmptyScoresWith(val);
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text(
              'Terapkan',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. STUDENT SEARCH & FILTER HEADER
  // ===========================================================================
  Widget _buildStudentFilterHeader(bool isDesktop) {
    final theme = Theme.of(context);

    return Obx(() {
      final stats = controller.liveGradeStats;
      final int graded = (stats['graded'] ?? 0).toInt();
      final int ungraded = (stats['ungraded'] ?? 0).toInt();
      final int remedial = (stats['remedial'] ?? 0).toInt();
      final String f = controller.studentFilterMode.value;
      final String query = controller.studentSearchQuery.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 35,
            child: TextField(
              controller: _searchController,
              onChanged: (v) => controller.studentSearchQuery.value = v,
              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'Cari nama siswa atau catatan...',
                hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
                prefixIcon: Icon(Remix.search_line, size: 14, color: _subtleText),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: Icon(Remix.close_circle_fill, size: 14, color: _subtleText),
                        onPressed: () {
                          _searchController.clear();
                          controller.studentSearchQuery.value = '';
                        },
                      )
                    : null,
                filled: true,
                fillColor: _cardColor,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _dividerColor.withOpacity(0.08)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterTabChip('all', 'Semua (${controller.listStudent.length})', f == 'all', _primaryColor),
                const SizedBox(width: 6),
                _buildFilterTabChip('ungraded', 'Belum Dinilai ($ungraded)', f == 'ungraded', _amber),
                const SizedBox(width: 6),
                _buildFilterTabChip('graded', 'Sudah Dinilai ($graded)', f == 'graded', _emerald),
                const SizedBox(width: 6),
                _buildFilterTabChip('remedial', 'Remedial <60% ($remedial)', f == 'remedial', _rose),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildFilterTabChip(String key, String label, bool isSelected, Color color) {
    return InkWell(
      onTap: () => controller.studentFilterMode.value = key,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : _cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.4) : _dividerColor.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? color : _subtleText,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. SINGLE-ROW COMPACT MOBILE STUDENT SCORE CARDS & DESKTOP TABLE
  // ===========================================================================
  Widget _buildMobileStudentList() {
    return Obx(() {
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentMarksStatus.length;

      final students = controller.filteredStudents;
      final double maxScore = controller.currentMaxScore;

      if (students.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              'Tidak ada siswa pada kategori ini.',
              style: TextStyle(fontSize: 12, color: _subtleText),
            ),
          ),
        );
      }

      return ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: students.length,
        separatorBuilder: (_, __) => const SizedBox(height: 7),
        itemBuilder: (context, index) {
          final student = students[index];
          final sid = student.id ?? '';
          final markData = controller.studentMarksStatus[sid] ?? {};
          final double? currentScore = (markData['score'] as num?)?.toDouble();
          final String note = (markData['note'] ?? '').toString();
          final bool hasNote = note.isNotEmpty;
          final Color scoreColor = _getScoreColor(currentScore, maxScore);
          final double? pct = currentScore != null && maxScore > 0 ? (currentScore / maxScore) * 100.0 : null;

          // Single-row compact card so 6-7 students fit on screen simultaneously
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: currentScore != null ? scoreColor.withOpacity(0.22) : _dividerColor.withOpacity(0.08),
              ),
            ),
            child: Row(
              children: [
                ImageWidget(
                  width: 30,
                  height: 30,
                  borderRadius: 15,
                  imageUrl: student.image,
                  initial: AppHelper.getInitials(student.name),
                  bgColor: AppHelper.getBgImageColor(student.id),
                  initialFontSize: 10,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name ?? AppHelper.translate('unknown'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hasNote)
                        Text(
                          note,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.blue,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        Text(
                          pct != null ? 'Capaian: ${pct.toStringAsFixed(0)}%' : 'Belum dinilai',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: pct != null ? FontWeight.w600 : FontWeight.w400,
                            color: pct != null ? scoreColor : _subtleText,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Compact Note Button
                InkWell(
                  onTap: () => _editStudentNote(student),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: hasNote ? Colors.blue.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      hasNote ? Remix.message_3_fill : Remix.message_3_line,
                      size: 15,
                      color: hasNote ? Colors.blue : _subtleText,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Compact Score Input Box
                SizedBox(
                  width: 76,
                  height: 34,
                  child: TextField(
                    controller: controller.getScoreController(sid),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: currentScore != null ? scoreColor : Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      hintText: '/${maxScore.toInt()}',
                      hintStyle: TextStyle(fontSize: 11, color: _subtleText),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: _dividerColor.withOpacity(0.1)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: _dividerColor.withOpacity(0.1)),
                      ),
                    ),
                    onChanged: (val) => controller.updateStudentScore(sid, val),
                  ),
                ),
              ],
            ),
          );
        },
      );
    });
  }

  Widget _buildDesktopStudentTable() {
    return Obx(() {
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentMarksStatus.length;

      final students = controller.filteredStudents;
      final double maxScore = controller.currentMaxScore;

      if (students.isEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(_cardRadius),
            border: Border.all(color: _dividerColor.withOpacity(0.08)),
          ),
          child: Center(
            child: Text(
              'Tidak ada siswa pada kategori ini.',
              style: TextStyle(fontSize: 12.5, color: _subtleText),
            ),
          ),
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(_cardRadius),
          boxShadow: _softShadow,
          border: Border.all(color: _dividerColor.withOpacity(0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_cardRadius),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: _isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF9FAFB),
                  border: Border(bottom: BorderSide(color: _dividerColor.withOpacity(0.08))),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      child: Text(
                        '#',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _subtleText,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        AppHelper.translate('student_name').toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _subtleText,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 150,
                      child: Center(
                        child: Text(
                          '${AppHelper.translate('score').toUpperCase()} (0 - ${maxScore.toInt()})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _subtleText,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: Center(
                        child: Text(
                          'CAPAIAN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _subtleText,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: Center(
                        child: Text(
                          AppHelper.translate('note').toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _subtleText,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: students.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: _dividerColor.withOpacity(0.06),
                  indent: 20,
                  endIndent: 20,
                ),
                itemBuilder: (context, index) {
                  final student = students[index];
                  final sid = student.id ?? '';
                  final markData = controller.studentMarksStatus[sid] ?? {};
                  final double? currentScore = (markData['score'] as num?)?.toDouble();
                  final String note = (markData['note'] ?? '').toString();
                  final bool hasNote = note.isNotEmpty;
                  final Color scoreColor = _getScoreColor(currentScore, maxScore);
                  final double? pct = currentScore != null && maxScore > 0 ? (currentScore / maxScore) * 100.0 : null;

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Text(
                            "${index + 1}",
                            style: TextStyle(color: _subtleText, fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Row(
                            children: [
                              ImageWidget(
                                width: 30,
                                height: 30,
                                borderRadius: 15,
                                imageUrl: student.image,
                                initial: AppHelper.getInitials(student.name),
                                bgColor: AppHelper.getBgImageColor(student.id),
                                initialFontSize: 10,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      student.name ?? '',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    if (hasNote)
                                      Text(
                                        note,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.blue,
                                          fontStyle: FontStyle.italic,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              height: 36,
                              child: TextField(
                                controller: controller.getScoreController(sid),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                                ],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: scoreColor,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  hintText: '-',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onChanged: (val) => controller.updateStudentScore(sid, val),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: pct != null
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scoreColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${pct.toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: scoreColor,
                                      ),
                                    ),
                                  )
                                : Text('-', style: TextStyle(color: _subtleText, fontSize: 12)),
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: Center(
                            child: IconButton(
                              icon: Icon(
                                hasNote ? Remix.message_3_fill : Remix.message_3_line,
                                size: 18,
                              ),
                              color: hasNote ? Colors.blue : _subtleText,
                              onPressed: () => _editStudentNote(student),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    });
  }

  void _editStudentNote(UserModel student) {
    controller.singleNoteTX.text = controller.studentMarksStatus[student.id]?['note'] ?? '';
    AppModal.show(
      context: context,
      builder: (dialogContext) => controller.inputSheet(
        title: '${AppHelper.translate('student_note').toTitleCase()} • ${student.name ?? ""}',
        controller: controller.singleNoteTX,
        onSubmit: () {
          controller.updateStudentNote(context, student.id, controller.singleNoteTX.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }
}
