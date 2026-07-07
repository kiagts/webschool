import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_form_controller.dart';
import 'online_exam_question_management_screen.dart';

class OnlineExamFormScreen extends StatefulWidget {
  final String eventId;
  final String? examId;

  const OnlineExamFormScreen({super.key, required this.eventId, this.examId});

  @override
  State<OnlineExamFormScreen> createState() => _OnlineExamFormScreenState();
}

class _OnlineExamFormScreenState extends State<OnlineExamFormScreen> {
  late OnlineExamFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamFormController(context: context, eventId: widget.eventId, examId: widget.examId),
      tag: 'exam_form_${widget.examId ?? 'new'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.examId == null ? 'Create Online Exam' : 'Edit Online Exam',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        centerTitle: true,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(EvaIcons.arrowBackOutline, size: 22),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        return ResponsiveBuilder(
          mobileBuilder: (context, constraints) => _buildContent(isMobile: true),
          desktopBuilder: (context, constraints) => _buildContent(isMobile: false),
        );
      }),
    );
  }

  Widget _buildContent({required bool isMobile}) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(isMobile ? 16 : desktopContentPadding, 12, isMobile ? 16 : desktopContentPadding, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // 1. BASIC INFO
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Basic Information', EvaIcons.fileTextOutline),
                const SizedBox(height: 24),
                _buildResponsiveRow(
                  isMobile: isMobile,
                  children: [
                    Expanded(
                      flex: 2,
                      child: _buildTextField(controller: controller.titleCtrl, label: 'Exam Title'),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      flex: 1,
                      child: _buildTextField(controller: controller.codeCtrl, label: 'Exam Code', hint: 'Optional'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildResponsiveRow(
                  isMobile: isMobile,
                  children: [
                    Expanded(
                      child: _buildDropdownWrapper(
                        label: 'Subject',
                        child: Obx(
                          () => DropdownSearchFieldWidget<String>(
                            hintText: 'Select Subject',
                            selectedValue: controller.selectedSubject.value,
                            asyncItems: (filter) async => controller.subjects.map((e) => e['name'].toString()).where((name) => name.toLowerCase().contains(filter.toLowerCase())).toList(),
                            itemAsString: (item) => item,
                            compareFn: (i, s) => i == s,
                            onChanged: (val) {
                              final subj = controller.subjects.firstWhere((e) => e['name'] == val, orElse: () => {});
                              if (subj.isNotEmpty) controller.selectedSubject.value = subj['name'];
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      child: _buildDropdownWrapper(
                        label: 'Category',
                        child: DropdownSearchFieldWidget<String>(
                          hintText: 'Select Category',
                          selectedValue: controller.selectedCategory.value,
                          asyncItems: (filter) async => ['UAS', 'UTS', 'QUIZ', 'TRY_OUT'].where((e) => e.toLowerCase().contains(filter.toLowerCase())).toList(),
                          itemAsString: (item) => item,
                          compareFn: (i, s) => i == s,
                          onChanged: (val) => controller.selectedCategory.value = val,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _labelWidget('Supported Platforms'),
                const SizedBox(height: 12),
                _buildPlatformChips(),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. QUESTIONS CONFIGURATION (Rombak Urutan)
          _buildQuestionsSection(isMobile),
          const SizedBox(height: 16),

          // 3. SECURITY & TOKENS
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Security & Tokens', EvaIcons.shieldOutline),
                const SizedBox(height: 24),
                _buildResponsiveRow(
                  isMobile: isMobile,
                  children: [
                    Expanded(
                      child: _buildTokenField(controller: controller.startTokenCtrl, label: 'Start Token'),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      child: _buildTokenField(controller: controller.endTokenCtrl, label: 'End Token'),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      child: _buildTextField(
                        controller: controller.allowedTimeCtrl,
                        label: 'Allowed Submit Time',
                        hint: '0 for anytime',
                        isNumeric: true,
                        suffixText: "Mins",
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                _labelWidget('Proctoring & Rules'),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _buildFuturisticToggle(
                        title: 'Kiosk Mode',
                        subtitle: 'Lock device to prevent switching apps',
                        obsValue: controller.kioskMode,
                      ),
                      Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05), indent: 16, endIndent: 16),
                      _buildFuturisticToggle(
                        title: 'Anti-Cheating',
                        subtitle: 'Detect suspicious activities',
                        obsValue: controller.isSuspicionProtectionEnabled,
                        expandedInputCtrl: controller.suspiciousTolCtrl,
                        expandedInputHint: 'Tolerance (e.g. 5)',
                      ),
                      Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05), indent: 16, endIndent: 16),
                      _buildFuturisticToggle(
                        title: 'AI Proctoring',
                        subtitle: 'Face & activity tracking via camera',
                        obsValue: controller.isAiProctoringEnabled,
                        expandedInputCtrl: controller.aiProctoringTolCtrl,
                        expandedInputHint: 'Tolerance (e.g. 2)',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. SCHEDULING
          _buildShadowContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader('Scheduling & Assignments', EvaIcons.calendarOutline),
                const SizedBox(height: 24),
                _buildResponsiveRow(
                  isMobile: isMobile,
                  children: [
                    Expanded(
                      child: _buildDatePicker(obsDate: controller.startDate, label: 'Default Start Date'),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      child: _buildDatePicker(obsDate: controller.endDate, label: 'Default End Date'),
                    ),
                    const SizedBox(width: 16, height: 16),
                    Expanded(
                      child: _buildTextField(
                        controller: controller.durationCtrl,
                        label: 'Duration',
                        isNumeric: true,
                        suffixText: "Mins",
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                _labelWidget('Select Assigned Classes'),
                const SizedBox(height: 12),
                _buildClassChips(),
                const SizedBox(height: 32),

                _labelWidget('Class Configuration (Overrides)'),
                const SizedBox(height: 12),
                _buildClassConfigList(),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // --- TOMBOL AKSI ---
          _buildActionButtons(),
        ],
      ),
    );
  }

  // --- ACTION BUTTONS (Tinggi 45px) ---
  Widget _buildActionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            minimumSize: const Size(100, 45), // TINGGI 45px
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(
            "Cancel",
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        const SizedBox(width: 12),
        Obx(
          () => FilledButton(
            onPressed: controller.isSaving.value ? null : () => controller.saveData(),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              elevation: 0,
              minimumSize: const Size(130, 45), // TINGGI 45px
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: controller.isSaving.value
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text(
                    "Save Exam",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
          ),
        ),
      ],
    );
  }

  // --- WIDGET HELPER: Responsive Row ---
  Widget _buildResponsiveRow({required bool isMobile, required List<Widget> children}) {
    if (isMobile) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  // --- FUTURISTIC TOGGLE WITH INLINE INPUT (Tinggi TextField 45px) ---
  Widget _buildFuturisticToggle({
    required String title,
    required String subtitle,
    required RxBool obsValue,
    TextEditingController? expandedInputCtrl,
    String? expandedInputHint,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ],
            ),
          ),
          if (expandedInputCtrl != null)
            Obx(
              () => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: obsValue.value ? 120 : 0,
                curve: Curves.easeInOut,
                margin: EdgeInsets.only(right: obsValue.value ? 16 : 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    width: 120,
                    height: 45, // TINGGI 45px
                    child: TextField(
                      controller: expandedInputCtrl,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: _cleanInputDecoration(hint: expandedInputHint),
                    ),
                  ),
                ),
              ),
            ),
          Obx(
            () => Switch(
              value: obsValue.value,
              activeColor: Colors.white,
              activeTrackColor: Theme.of(context).primaryColor.withOpacity(0.7),
              inactiveThumbColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              inactiveTrackColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              onChanged: (val) => obsValue.value = val,
            ),
          ),
        ],
      ),
    );
  }

  // --- MODERN PLATFORM CHIPS ---
  Widget _buildPlatformChips() {
    final platforms = ['Web Browser', 'Android App', 'iOS App', 'Windows App'];
    return Obx(
      () => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: platforms.map((platform) {
          final isSelected = controller.selectedPlatforms.contains(platform);
          return InkWell(
            onTap: () => controller.togglePlatform(platform),
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.5) : Colors.transparent),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? EvaIcons.checkmarkCircle2 : EvaIcons.radioButtonOffOutline,
                    size: 16,
                    color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    platform,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- MODERN CLASS CHIPS ---
  Widget _buildClassChips() {
    return Obx(
      () => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: controller.availableClasses.map((c) {
          final classId = c['id'] as String;
          final isSelected = controller.selectedClassIds.contains(classId);
          return InkWell(
            onTap: () {
              if (isSelected) {
                controller.selectedClassIds.remove(classId);
              } else {
                controller.selectedClassIds.add(classId);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                c['name'],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- CLASS CONFIGURATION LIST ---
  Widget _buildClassConfigList() {
    return Obx(() {
      if (controller.selectedClassIds.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5), borderRadius: BorderRadius.circular(12)),
          child: Center(
            child: Text("Select classes to configure.", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
        );
      }

      return Column(
        children: controller.sortedSelectedClassIds.map((classId) {
          final className = controller.availableClasses.firstWhereOrNull((c) => c['id'] == classId)?['name'] ?? 'Class';

          final customSchedule = controller.customClassSchedules[classId];
          final customTeachers = controller.customClassTeachers[classId];
          final customProctors = controller.customClassProctors[classId];
          final customPengawas = controller.customClassPengawas[classId];

          final isCustom = customSchedule != null || (customTeachers != null && customTeachers.isNotEmpty) || (customProctors != null && customProctors.isNotEmpty) || (customPengawas != null && customPengawas.isNotEmpty);

          String subtitleText = customSchedule != null ? "${AppHelper.formatDate(customSchedule.start, format: 'dd MMM HH:mm')} - ${AppHelper.formatDate(customSchedule.end, format: 'dd MMM HH:mm')}" : "Using default schedule";

          // FORMAT ROLE SESUAI REQUEST (Misal: Teacher: 1, Proctor: 2)
          List<String> roleTexts = [];
          if (customTeachers != null && customTeachers.isNotEmpty) roleTexts.add("Teacher: ${customTeachers.length}");
          if (customProctors != null && customProctors.isNotEmpty) roleTexts.add("Proctor: ${customProctors.length}");
          if (customPengawas != null && customPengawas.isNotEmpty) roleTexts.add("Pengawas: ${customPengawas.length}");

          String assignedText = roleTexts.isNotEmpty ? roleTexts.join(", ") : "No roles assigned";

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: isCustom ? Theme.of(context).primaryColor.withOpacity(0.04) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              onTap: () => _showRolesBottomSheet(context, classId, className, customTeachers, customProctors, customPengawas), // BOTTOM SHEET TRIGGER
              leading: CircleAvatar(
                radius: 18,
                backgroundColor: isCustom ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
                child: Icon(EvaIcons.browserOutline, size: 18, color: isCustom ? Theme.of(context).primaryColor : Theme.of(context).iconTheme.color?.withOpacity(0.5)),
              ),
              title: Text(
                className,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(EvaIcons.clockOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(subtitleText, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(EvaIcons.peopleOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          assignedText,
                          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              trailing: InkWell(
                onTap: () => _showConfigDialog(context, classId, className), // TETAP BISA DIKLIK GEAR-NYA UNTUK EDIT
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Icon(EvaIcons.settings2Outline, size: 16, color: Theme.of(context).iconTheme.color?.withOpacity(0.5)),
                ),
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  // --- BOTTOM SHEET UNTUK MENAMPILKAN DAFTAR ROLE ---
  void _showRolesBottomSheet(BuildContext context, String classId, String className, List<String>? teachers, List<String>? proctors, List<String>? pengawas) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Assigned Staff",
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(className, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  IconButton(
                    icon: Icon(EvaIcons.closeCircle, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if ((teachers?.isEmpty ?? true) && (proctors?.isEmpty ?? true) && (pengawas?.isEmpty ?? true))
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      "No roles assigned for this class.",
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                    ),
                  ),
                )
              else ...[
                if (teachers != null && teachers.isNotEmpty) _buildRoleGroupList("Teacher", teachers, EvaIcons.bookOpenOutline, Colors.blue),
                if (proctors != null && proctors.isNotEmpty) _buildRoleGroupList("Proctor", proctors, EvaIcons.monitorOutline, Colors.orange),
                if (pengawas != null && pengawas.isNotEmpty) _buildRoleGroupList("Pengawas", pengawas, EvaIcons.eyeOutline, Colors.purple),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleGroupList(String title, List<String> ids, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...ids.map(
            (id) => Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 22),
              child: Text("• ${controller.getTeacherName(id)}", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }

  // --- QUESTIONS SECTION (Rombak Urutan) ---
  Widget _buildQuestionsSection(bool isMobile) {
    return _buildShadowContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Questions Configuration', EvaIcons.questionMarkCircleOutline),
          const SizedBox(height: 24),

          // 1. Questions To Show (Full Width or Row)
          _buildTextField(
            controller: controller.numberOfQuestionsController,
            label: 'Questions to Show',
            hint: 'e.g. 10 (Leave empty to show all)',
            isNumeric: true,
          ),

          const SizedBox(height: 16),

          // 2. Question Pool
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, shape: BoxShape.circle),
                  child: Icon(EvaIcons.layersOutline, color: Theme.of(context).primaryColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Obx(
                    () => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Question Pool",
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${controller.examQuestions.length} Questions Added",
                          style: TextStyle(fontSize: 12, color: controller.examQuestions.isEmpty ? Colors.red.shade400 : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OnlineExamQuestionManagementScreen(
                          questions: controller.examQuestions,
                          onSave: (updated) => controller.examQuestions.assignAll(updated),
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 45, // TINGGI 45px
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(EvaIcons.edit2Outline, color: Theme.of(context).primaryColor, size: 16),
                        if (!isMobile) ...[
                          const SizedBox(width: 8),
                          Text(
                            "Manage",
                            style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. Randomize Toggle (Di bawah Question Pool agar nyambung)
          _buildFuturisticToggle(
            title: 'Randomize Questions',
            subtitle: 'Shuffle question order for each student',
            obsValue: controller.isRandomQuestion,
          ),
        ],
      ),
    );
  }

  // --- REUSABLE WIDGETS ---
  Widget _buildShadowContainer({required Widget child}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: Theme.of(context).primaryColor, size: 18),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
        ),
      ],
    );
  }

  Widget _labelWidget(String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
    );
  }

  Widget _buildTextField({required TextEditingController controller, required String label, String? hint, bool isNumeric = false, String? suffixText}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        SizedBox(
          height: 45, // TINGGI 45px
          child: TextField(
            controller: controller,
            keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
            textAlignVertical: TextAlignVertical.center, // Centering text
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            decoration: _cleanInputDecoration(hint: hint, suffixText: suffixText),
          ),
        ),
      ],
    );
  }

  Widget _buildTokenField({required TextEditingController controller, required String label}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 45, // TINGGI 45px
                child: TextField(
                  controller: controller,
                  textAlignVertical: TextAlignVertical.center,
                  style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                  decoration: _cleanInputDecoration(hint: 'Empty to auto-gen'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => this.controller.generateToken(controller),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 45, // TINGGI 45px
                width: 45,
                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
                child: Center(child: Icon(EvaIcons.refreshOutline, size: 20, color: Theme.of(context).primaryColor)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDatePicker({required Rx<DateTime?> obsDate, required String label}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            final date = await _pickDateTime(context, obsDate.value ?? DateTime.now());
            if (date != null) {
              obsDate.value = date;
              controller.onGlobalScheduleChanged();
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Obx(
            () => Container(
              height: 45, // TINGGI 45px
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5), borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    obsDate.value != null ? DateFormat("dd MMM yyyy HH:mm").format(obsDate.value!) : 'Pick Date',
                    style: TextStyle(fontSize: 13, color: obsDate.value != null ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontWeight: FontWeight.w500),
                  ),
                  Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _labelWidget(label),
        const SizedBox(height: 8),
        // Dibungkus agar tingginya pas (bila DropdownSearchFieldWidget belum menggunakan 45px)
        SizedBox(height: 45, child: child),
      ],
    );
  }

  InputDecoration _cleanInputDecoration({String? hint, Widget? suffixIcon, String? suffixText}) {
    return AppDecoration.customInputDecoration(
      context,
      hintText: hint,
      suffixIcon: suffixIcon,
    );
  }

  // --- DIALOG CONFIG KELAS DENGAN 3 TAB ROLE ---
  void _showConfigDialog(BuildContext context, String classId, String className) {
    ExamTimeWindow schedule = controller.getClassScheduleOrGlobal(classId);
    DateTime tempStart = schedule.start;
    DateTime tempEnd = schedule.end;

    // Lists untuk 3 role
    List<String> tempTeachers = List.from(controller.getClassTeachers(classId));
    List<String> tempProctors = List.from(controller.getClassProctors(classId));
    List<String> tempPengawas = List.from(controller.getClassPengawas(classId));

    int activeRoleTab = 0;
    String searchQuery = '';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final filteredTeachers = controller.teachers.where((t) {
            final name = (t['name'] as String).toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();

          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.only(left: 24, top: 24, right: 24, bottom: 8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Configure Class Roles",
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(className, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 16)),
              ],
            ),
            content: SizedBox(
              width: 450,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    _labelWidget("Schedule Override"),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTimeTile("Start", tempStart, () async {
                            final picked = await _pickDateTime(context, tempStart);
                            if (picked != null) setState(() => tempStart = picked);
                          }),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTimeTile("End", tempEnd, () async {
                            final picked = await _pickDateTime(context, tempEnd);
                            if (picked != null) setState(() => tempEnd = picked);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // --- FUTURISTIC TAB SELECTOR ---
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _buildRoleTab("Guru", 0, activeRoleTab, tempTeachers.length, () => setState(() => activeRoleTab = 0))),
                          Expanded(child: _buildRoleTab("Proktor", 1, activeRoleTab, tempProctors.length, () => setState(() => activeRoleTab = 1))),
                          Expanded(child: _buildRoleTab("Pengawas", 2, activeRoleTab, tempPengawas.length, () => setState(() => activeRoleTab = 2))),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      height: 45, // TINGGI 45px
                      child: TextField(
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          hintText: 'Search staff...',
                          hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                          prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                          filled: true,
                          fillColor: Theme.of(context).scaffoldBackgroundColor,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                          ),
                        ),
                        style: const TextStyle(fontSize: 13),
                        onChanged: (val) {
                          setState(() {
                            searchQuery = val;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // --- LIST PEGAWAI BERDASARKAN TAB ---
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: filteredTeachers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(controller.teachers.isEmpty ? "No staff found." : "No staff match your search.", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: filteredTeachers.length,
                              itemBuilder: (ctx, index) {
                                final teacher = filteredTeachers[index];
                                final teacherId = teacher['id'];

                                List<String> activeList;
                                if (activeRoleTab == 0) {
                                  activeList = tempTeachers;
                                } else if (activeRoleTab == 1) {
                                  activeList = tempProctors;
                                } else {
                                  activeList = tempPengawas;
                                }

                                final isSelected = activeList.contains(teacherId);

                                return CheckboxListTile(
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor.withOpacity(0.8),
                                  checkColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                  title: Text(
                                    teacher['name'],
                                    style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
                                  ),
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        activeList.add(teacherId);
                                      } else {
                                        activeList.remove(teacherId);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.all(16),
            actions: [
              TextButton(
                onPressed: () {
                  controller.removeClassConfig(classId);
                  Navigator.pop(context);
                },
                child: Text(
                  "Reset",
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Theme.of(context).primaryColor,
                  elevation: 0,
                  minimumSize: const Size(100, 45), // TINGGI 45px
                ),
                onPressed: () {
                  controller.updateClassConfig(classId, ExamTimeWindow(start: tempStart, end: tempEnd), tempTeachers, tempProctors, tempPengawas);
                  Navigator.pop(context);
                },
                child: const Text("Save Config", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRoleTab(String label, int tabIndex, int activeTab, int count, VoidCallback onTap) {
    bool isActive = tabIndex == activeTab;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 38,
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))] : [],
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.w700 : FontWeight.w500, color: isActive ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    count.toString(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Theme.of(context).primaryColor),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeTile(String label, DateTime time, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            const SizedBox(height: 2),
            Text(
              AppHelper.formatDate(time, format: 'dd MMM HH:mm'),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext context, DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (date == null) return null;
    if (!context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
}
