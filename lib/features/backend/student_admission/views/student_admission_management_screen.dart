import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:badges/badges.dart' as badges;
import '../components/classroom_picker_dialog.dart';
import '../controllers/student_admission_list_controller.dart';
import 'student_admission_form_screen.dart';

class StudentAdmissionManagementScreen extends StatefulWidget {
  const StudentAdmissionManagementScreen({super.key});

  @override
  State<StudentAdmissionManagementScreen> createState() => _StudentAdmissionManagementScreenState();
}

class _StudentAdmissionManagementScreenState extends State<StudentAdmissionManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late StudentAdmissionListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(StudentAdmissionListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.searchQuery.value = text;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<StudentAdmissionListController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Student Admissions", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      "Total ${controller.totalAdmissions.value} Records",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Obx(
                        () => Checkbox(
                          value: controller.selectedAdmissions.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          activeColor: Theme.of(context).primaryColor,
                          onChanged: (bool? value) {
                            if (value != null) controller.toggleSelectAll(value);
                          },
                        ),
                      ),
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
                  _buildActiveFilterChips(),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildMainContent()),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Student Admissions", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Admission Records",
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                                ),
                                const SizedBox(height: 4),
                                Obx(
                                  () => Text(
                                    "Showing ${controller.totalAdmissions.value} student admissions",
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Obx(
                                  () => Checkbox(
                                    value: controller.selectedAdmissions.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    activeColor: Theme.of(context).primaryColor,
                                    onChanged: (bool? value) {
                                      if (value != null) controller.toggleSelectAll(value);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(width: 260, child: searchWidget()),
                                const SizedBox(width: 16),
                                topMenu(),
                              ],
                            ),
                          ],
                        ),
                        _buildActiveFilterChips(),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: "Search student, class...",
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchQuery.value = '';
                  controller.refreshData(reset: true);
                },
              )
            : null,
      ),
    ),
  );

  Widget _buildActiveFilterChips() {
    return Obx(() {
      List<Widget> chips = [];
      if (controller.selectedClassroom.value != null) {
        chips.add(
          _filterChip('Class: ${controller.selectedClassroom.value!.name}', () {
            controller.selectedClassroom.value = null;
            controller.refreshData();
          }),
        );
      }
      if (controller.selectedRunningYear.value != null) {
        chips.add(
          _filterChip('Year: ${controller.selectedRunningYear.value}', () {
            controller.selectedRunningYear.value = null;
            controller.refreshData();
          }),
        );
      }
      if (controller.selectedAdmissionStatus.value != null) {
        chips.add(
          _filterChip('Status: ${controller.selectedAdmissionStatus.value!.toSentenceCase()}', () {
            controller.selectedAdmissionStatus.value = null;
            controller.refreshData();
          }),
        );
      }
      if (chips.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Wrap(spacing: 8, runSpacing: 8, children: chips),
      );
    });
  }

  Widget _filterChip(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onRemove,
            child: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).primaryColor),
          ),
        ],
      ),
    );
  }

  // --- SHOW DIALOG UNTUK PRINT ID CARD ---
  void _showPrintIdCardDialog(BuildContext context) {
    final template = controller.idCardTemplate.value;
    final cardTitleCtrl = TextEditingController(text: template?.title ?? 'KARTU PELAJAR');
    final cardSubtitleCtrl = TextEditingController(text: template?.subtitle ?? 'TAHUN PELAJARAN berjalan');
    final issuePlaceDateCtrl = TextEditingController(text: template?.issuePlaceDate ?? 'Jakarta, 16 Juli 2024');
    final signerRoleCtrl = TextEditingController(text: template?.signerRole ?? 'Kepala Sekolah');
    final signerNameCtrl = TextEditingController(text: template?.signerName ?? 'Nama Lengkap, S.Pd');
    final signerNipCtrl = TextEditingController(text: template?.signerNip ?? 'NIP. -');

    // Gunakan RxString untuk merespons pilihan orientasi secara real-time
    final selectedOrientation = (template?.orientation ?? 'vertical').obs;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Theme.of(context).cardColor,
          title: Row(
            children: [
              Icon(Remix.ri_id_card_line, color: Theme.of(context).primaryColor),
              const SizedBox(width: 10),
              const Text("Cetak ID Card Siswa", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
                      color: Theme.of(context).primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
                    ),
                    child: Text(
                      controller.selectedAdmissions.isNotEmpty ? "Anda akan mencetak ID Card untuk ${controller.selectedAdmissions.length} siswa yang dipilih." : "Anda akan mencetak ID Card untuk seluruh siswa pada daftar saat ini (sesuai filter).",
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // NEW: Pemilihan Orientasi ID Card
                  Text(
                    "Layout ID Card",
                    style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                  ),
                  const SizedBox(height: 8),
                  Obx(
                    () => Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text("Vertikal", style: TextStyle(fontSize: 13)),
                            value: 'vertical',
                            groupValue: selectedOrientation.value,
                            activeColor: Theme.of(context).primaryColor,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (value) => selectedOrientation.value = value!,
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text("Horizontal", style: TextStyle(fontSize: 13)),
                            value: 'horizontal',
                            groupValue: selectedOrientation.value,
                            activeColor: Theme.of(context).primaryColor,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (value) => selectedOrientation.value = value!,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                  ),
                  Text(
                    "Sesuaikan Teks Template",
                    style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Judul Kartu", cardTitleCtrl, "Contoh: KARTU PELAJAR"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Sub-Judul", cardSubtitleCtrl, "Contoh: TAHUN PELAJARAN 2024/2025"),
                  const SizedBox(height: 12),
                  _buildDialogTextField("Tempat & Tanggal Terbit", issuePlaceDateCtrl, "Contoh: Bali, 16 Juli 2024"),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildDialogTextField("Jabatan", signerRoleCtrl, "Contoh: Kepala Sekolah")),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDialogTextField("Nama Pejabat", signerNameCtrl, "Contoh: Ali, S.Pd")),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildDialogTextField("NIP Pejabat", signerNipCtrl, "Contoh: NIP. 19800000000"),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Batal", style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                final templateData = {
                  'title': cardTitleCtrl.text.trim(),
                  'subtitle': cardSubtitleCtrl.text.trim(),
                  'issuePlaceDate': issuePlaceDateCtrl.text.trim(),
                  'signerRole': signerRoleCtrl.text.trim(),
                  'signerName': signerNameCtrl.text.trim(),
                  'signerNip': signerNipCtrl.text.trim(),
                  'orientation': selectedOrientation.value, // Simpan orientasi yang dipilih
                };
                controller.saveTemplateAndPrintIdCards(context, templateData);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(EvaIcons.printerOutline, size: 18),
              label: const Text("Simpan & Cetak", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  // Gunakan fungsi _buildDialogTextField yang sama seperti sebelumnya
  Widget _buildDialogTextField(String label, TextEditingController textController, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        const SizedBox(height: 6),
        TextFormField(
          controller: textController,
          decoration: InputDecoration(
            hintText: hint,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            isDense: true,
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      children: [
        Obx(
          () => controller.selectedAdmissions.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isBulkDeleting.value,
                  onTap: () => _showBulkDeleteDialog(context),
                  backgroundColor: Colors.redAccent,
                  hoverColor: Colors.redAccent.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(12),
                  minimumSize: const Size(40, 40),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 18),
                      if (!isMobile) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${controller.selectedAdmissions.length} Selected',
                          style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // NEW: PRINT ID CARD BUTTON
        Obx(
          () => DynamicButton(
            isLoading: controller.isPrinting.value,
            onTap: () {
              controller.fetchIdCardTemplate().then((_) {
                _showPrintIdCardDialog(context);
              });
            },
            backgroundColor: const Color(0xFF10B981), // Emerald soft
            hoverColor: const Color(0xFF10B981).withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.ri_id_card_line, color: Colors.white, size: 18),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
                  Text(
                    "Print ID Card",
                    style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ),

        Obx(
          () => DynamicButton(
            isLoading: controller.exporting.value,
            onTap: () => controller.exportToExcel(context),
            backgroundColor: Colors.blueAccent,
            hoverColor: Colors.blueAccent.withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.file_excel_2_line, color: Colors.white, size: 18),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
                  Text(
                    "Export",
                    style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ),

        Obx(
          () => PopupMenuButton<String>(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 8,
            shadowColor: Colors.black.withOpacity(0.1),
            offset: const Offset(0, 45),
            onSelected: (value) async {
              if (value == 'classroom') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => ClassroomPickerDialog(
                    selectedClassroom: controller.selectedClassroom,
                    onClassroomSelected: (classroom) {
                      controller.selectedClassroom.value = classroom;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'running_year') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _RunningYearPickerDialog(
                    selectedRunningYear: controller.selectedRunningYear,
                    runningYears: controller.runningYears,
                    onRunningYearSelected: (year) {
                      controller.selectedRunningYear.value = year;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'status') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _StatusPickerDialog(
                    selectedStatus: controller.selectedAdmissionStatus,
                    onStatusSelected: (status) {
                      controller.selectedAdmissionStatus.value = status;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'reset') {
                controller.selectedClassroom.value = null;
                controller.selectedRunningYear.value = null;
                controller.selectedAdmissionStatus.value = null;
                controller.refreshData(reset: true);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'classroom',
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Obx(
                  () => Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(Remix.building_2_line, size: 18, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        "Filter by Classroom",
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'running_year',
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Obx(
                  () => Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(Remix.calendar_line, size: 18, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        "Filter by Year",
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'status',
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Obx(
                  () => Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(Remix.user_settings_line, size: 18, color: controller.selectedAdmissionStatus.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        "Filter by Status",
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedAdmissionStatus.value != null ? primary : Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'reset',
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Remix.refresh_line, size: 18, color: Colors.redAccent),
                    ),
                    const SizedBox(width: 14),
                    const Text(
                      "Reset Filters",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
            child: badges.Badge(
              showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null || controller.selectedAdmissionStatus.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                ),
                child: Icon(EvaIcons.funnelOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              ),
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const StudentAdmissionFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(40, 40),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  "Add Record",
                  style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) return SizedBox(height: 300, child: const Center(child: LoadingAnimationWidget()));

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.folderOutline, size: 48, color: Theme.of(context).dividerColor),
              const SizedBox(height: 16),
              Text("No student records found.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 24 : kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.displayItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildCompactStudentRow(controller.displayItems[index]),
            ),
            const SizedBox(height: 14),
            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).primaryColor)) else Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildCompactStudentRow(item) {
    return Obx(() {
      final isSelected = controller.selectedAdmissions.contains(item.id);
      Color statusColor;
      switch (item.admissionStatus) {
        case 'active':
          statusColor = Colors.green;
          break;
        case 'graduated':
          statusColor = Colors.blue;
          break;
        default:
          statusColor = Colors.red;
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.05) : Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: isSelected,
                onChanged: (v) => controller.toggleAdmissionSelection(item.id!),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.4), width: 1.5),
                activeColor: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(width: 14),
            ImageWidget(
              imageUrl: null,
              initial: AppHelper.getInitials(item.name ?? 'US'),
              bgColor: AppHelper.getBgImageColor(item.id ?? ''),
              width: 44,
              height: 44,
              borderRadius: 44,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name ?? 'Unknown Student',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EvaIcons.inboxOutline, size: 12, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              item.className ?? 'No Class',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          (item.admissionStatus ?? '').toUpperCase(),
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  item.runningYear ?? '',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                ),
                const SizedBox(height: 4),
                PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreHorizontalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  offset: const Offset(0, 30),
                  onSelected: (value) async {
                    if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: item, context: context);
                          if (success) AppSnackbar.success(context, AppHelper.translate('student_deleted').toSentenceCase());
                        },
                      );
                    } else if (value == 'terminate') {
                      await controller.terminateStudent(item.id!, context);
                    } else if (value == 'activate') {
                      await controller.activateStudent(item.id!, context);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: const [
                          Icon(EvaIcons.trashOutline, size: 18, color: Colors.redAccent),
                          SizedBox(width: 12),
                          Text(
                            'Delete',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                    if (item.admissionStatus == 'active')
                      PopupMenuItem(
                        value: 'terminate',
                        child: Row(
                          children: const [
                            Icon(Remix.forbid_line, size: 18, color: Colors.orange),
                            SizedBox(width: 12),
                            Text(
                              'Terminate',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.orange),
                            ),
                          ],
                        ),
                      ),
                    if (item.admissionStatus != 'active')
                      PopupMenuItem(
                        value: 'activate',
                        child: Row(
                          children: const [
                            Icon(Remix.checkbox_circle_line, size: 18, color: Colors.green),
                            SizedBox(width: 12),
                            Text(
                              'Activate',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.green),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  void _showBulkDeleteDialog(BuildContext ctx) {
    AppDialog.show(
      context: ctx,
      title: AppHelper.translate('delete_selected').toTitleCase(),
      content: AppHelper.translate('delete_selected_confirmation', args: [controller.selectedAdmissions.length.toString()]).toSentenceCase(),
      confirmText: AppHelper.translate('delete').toTitleCase(),
      cancelText: AppHelper.translate('cancel').toTitleCase(),
      onConfirm: () async {
        await controller.bulkDeleteSelected(ctx);
      },
    );
  }
}

class _RunningYearPickerDialog extends StatelessWidget {
  final Rxn<String> selectedRunningYear;
  final List<String> runningYears;
  final Function(String?) onRunningYearSelected;

  const _RunningYearPickerDialog({required this.selectedRunningYear, required this.runningYears, required this.onRunningYearSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: Theme.of(context).cardColor),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('select_running_year').toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: runningYears.length + 1,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final isSelected = selectedRunningYear.value == null;
                  return ListTile(
                    title: Text(
                      "All Years",
                      style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : null),
                    ),
                    trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                    onTap: () {
                      onRunningYearSelected(null);
                      Navigator.pop(context);
                    },
                  );
                }
                final year = runningYears[index - 1];
                final isSelected = selectedRunningYear.value == year;
                return ListTile(
                  title: Text(
                    year,
                    style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : null),
                  ),
                  trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                  onTap: () {
                    onRunningYearSelected(year);
                    Navigator.pop(context);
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

class _StatusPickerDialog extends StatelessWidget {
  final Rxn<String> selectedStatus;
  final Function(String?) onStatusSelected;

  const _StatusPickerDialog({required this.selectedStatus, required this.onStatusSelected});

  @override
  Widget build(BuildContext context) {
    final statuses = [null, 'active', 'terminated', 'graduated'];
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: Theme.of(context).cardColor),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('select_status').toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: statuses.length,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              itemBuilder: (context, index) {
                final status = statuses[index];
                final isSelected = selectedStatus.value == status;
                return ListTile(
                  title: Text(
                    status == null ? 'All Status' : status.toSentenceCase(),
                    style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : null),
                  ),
                  trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                  onTap: () {
                    onStatusSelected(status);
                    Navigator.pop(context);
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
