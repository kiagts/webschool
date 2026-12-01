import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../components/classroom_picker_dialog.dart';
import '../controllers/student_promotion_controller.dart';

class StudentPromotionScreen extends StatefulWidget {
  const StudentPromotionScreen({super.key});

  @override
  State<StudentPromotionScreen> createState() => _StudentPromotionScreenState();
}

class _StudentPromotionScreenState extends State<StudentPromotionScreen> {
  late StudentPromotionController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentPromotionController(context: context));
  }

  @override
  void dispose() {
    Get.delete<StudentPromotionController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("student_promotion"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: false,
        actions: [
          _buildAppBarAction(),
        ],
      ),
      // MENGGUNAKAN LAYOUT COLUMN & EXPANDED STANDAR (NON-SLIVER)
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;

          return Column(
            children: [
              // 1. HEADER (Fixed di atas, tidak ikut di-scroll)
              Padding(
                padding: const EdgeInsets.only(top: kSpacing, left: kSpacing, right: kSpacing, bottom: 8),
                child: _buildConfigurationHeader(isDesktop: isDesktop),
              ),

              // 2. MAIN CONTENT (Area yang dinamis / Flexible Space)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // PANEL KIRI: Data Siswa (Memiliki ListView.builder independen)
                    Expanded(
                      child: Column(
                        children: [
                          _buildSearchBarAndSelectAll(),
                          Expanded(
                            child: _buildListViewBuilder(),
                          ),
                        ],
                      ),
                    ),

                    // PANEL KANAN: Target Siswa (Hanya tampil di Desktop)
                    if (isDesktop)
                      Container(
                        width: 320,
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05))),
                        ),
                        child: _buildTargetSidePanel(isMobile: false),
                      ),
                  ],
                ),
              ),

              // PANEL TARGET MOBILE (Fixed di bawah layar khusus untuk versi Mobile)
              if (!isDesktop)
                Obx(() {
                  // Sembunyikan panel bawah kalau tidak ada target class agar list siswa maksimal
                  if (controller.targetClassroom.value == null) return const SizedBox.shrink();

                  return Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
                    ),
                    child: _buildTargetSidePanel(isMobile: true),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAppBarAction() {
    return Obx(() {
      if (controller.selectedAdmissions.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: DynamicButton(
          isLoading: controller.isPromoting.value,
          onTap: _confirmPromotion,
          backgroundColor: const Color(0xFF10B981),
          borderRadius: BorderRadius.circular(10),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Remix.flight_takeoff_line, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              Text(
                "Promote (${controller.selectedAdmissions.length})",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildConfigurationHeader({required bool isDesktop}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Flex(
        direction: isDesktop ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: isDesktop ? 1 : 0, child: _buildConfigCard(isSource: true)),
          if (!isDesktop)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Icon(Remix.arrow_down_double_line, size: 24, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Icon(Remix.arrow_right_double_line, size: 24, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            ),
          Expanded(flex: isDesktop ? 1 : 0, child: _buildConfigCard(isSource: false)),
        ],
      ),
    );
  }

  Widget _buildConfigCard({required bool isSource}) {
    final bgColor = isSource ? Theme.of(context).primaryColor : const Color(0xFF10B981);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: bgColor.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: bgColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(isSource ? Remix.upload_cloud_2_line : Remix.download_cloud_2_line, size: 14, color: bgColor),
              ),
              const SizedBox(width: 8),
              Text(
                isSource ? "Source" : "Target Class",
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: bgColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Obx(
                  () => _buildDropdownSelector(
                    label: "Year",
                    value: isSource ? controller.sourceRunningYear.value : controller.targetRunningYear.value,
                    onTap: () => _showYearPicker(isSource),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Obx(
                  () => _buildDropdownSelector(
                    label: isSource ? "Class (Opt)" : "Classroom",
                    value: isSource ? (controller.sourceClassroom.value?.name ?? 'Semua') : controller.targetClassroom.value?.name,
                    onTap: () => _showClassroomPicker(isSource),
                    isOptional: isSource,
                    onClear: () => controller.sourceClassroom.value = null,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownSelector({
    required String label,
    required String? value,
    required VoidCallback onTap,
    bool isOptional = false,
    VoidCallback? onClear,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? 'Pilih',
                    style: TextStyle(fontSize: 11, fontWeight: value != null ? FontWeight.w700 : FontWeight.normal, color: value != null ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (isOptional && value != 'Semua' && onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(Remix.close_circle_fill, size: 14, color: Colors.redAccent),
              )
            else
              Icon(EvaIcons.chevronDown, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
          ],
        ),
      ),
    );
  }

  // WIDGET SEARCH BAR DAN CHECKBOX SELECT ALL
  Widget _buildSearchBarAndSelectAll() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 8),
      child: Column(
        children: [
          // Search Bar
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
            ),
            child: TextField(
              onChanged: (val) => controller.searchQuery.value = val,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Cari nama siswa...',
                hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                prefixIcon: Icon(Remix.search_line, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Header Select All (Hanya Obx pada elemen spesifik agar tidak me-render ulang TextField)
          Row(
            children: [
              Obx(() {
                bool isTargetReady = controller.targetClassroom.value != null;
                final currentValidIds = controller.filteredStudents.where((s) => controller.getDisableReason(s) == null).map((e) => e.id!).toList();
                bool allValidSelected = currentValidIds.isNotEmpty && currentValidIds.every((id) => controller.selectedAdmissions.contains(id));

                return SizedBox(
                  width: 32,
                  height: 32,
                  child: Checkbox(
                    value: allValidSelected,
                    activeColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                    onChanged: isTargetReady ? (v) => controller.toggleSelectAll(v ?? false) : null,
                  ),
                );
              }),
              Obx(
                () => Text(
                  AppHelper.translate("select_all_count", args: [controller.filteredStudents.length.toString()]),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
              const Spacer(),
              Obx(
                () => controller.isCheckingTarget.value
                    ? const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: SizedBox(height: 16, width: 16, child: LoadingAnimationWidget()),
                      )
                    : const SizedBox.shrink(),
              ),
              Obx(
                () => Text(
                  "${controller.selectedAdmissions.length} Selected",
                  style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // WIDGET LISTVIEW.BUILDER (Penyebab utama lag telah diperbaiki di sini)
  Widget _buildListViewBuilder() {
    return Obx(() {
      // Outer Obx ini HANYA me-render ulang jika loading, ganti sumber, atau jumlah data filter berubah.
      // TIDAK me-render ulang saat siswa dicentang.
      if (controller.isLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.sourceRunningYear.value == null) {
        return _emptyState("Pilih Tahun Ajaran", "Silakan pilih tahun ajaran sumber untuk memuat data siswa.");
      }

      if (controller.sourceStudents.isEmpty) {
        return _emptyState("Siswa Kosong", "Tidak ada siswa aktif di kriteria ini.");
      }

      return ListView.builder(
        padding: const EdgeInsets.only(left: kSpacing, right: kSpacing, bottom: 20),
        physics: const BouncingScrollPhysics(),
        itemCount: controller.filteredStudents.length,
        itemBuilder: (context, index) {
          final student = controller.filteredStudents[index];
          return _buildStudentItemRow(student);
        },
      );
    });
  }

  // ITEM ROW DENGAN ISOLATED OBX (Hanya baris ini yang dirender ulang saat dicentang)
  Widget _buildStudentItemRow(StudentAdmissionModel student) {
    return Obx(() {
      final disableReason = controller.getDisableReason(student);
      final canSelect = disableReason == null;
      final isSelected = controller.selectedAdmissions.contains(student.id);
      final specificTarget = controller.individualTargets[student.id] ?? controller.targetClassroom.value;

      return AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: canSelect ? 1.0 : 0.5,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.03) : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Checkbox(
                    value: isSelected,
                    activeColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                    onChanged: canSelect ? (v) => controller.toggleSelection(student.id!) : null,
                  ),
                ),
                const SizedBox(width: 4),
                ImageWidget(
                  imageUrl: student.studentImage,
                  initial: AppHelper.getInitials(student.name ?? 'US'),
                  bgColor: AppHelper.getBgImageColor(student.id ?? ''),
                  width: 32,
                  height: 32,
                  borderRadius: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student.name ?? 'Unknown',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).dividerColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              student.className ?? '-',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),

                      if (!canSelect && controller.targetClassroom.value != null)
                        Text(
                          disableReason,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.redAccent),
                        )
                      else if (controller.targetClassroom.value != null)
                        InkWell(
                          onTap: () => _changeIndividualTarget(student.id!),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  specificTarget?.name ?? 'Pilih Tujuan',
                                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
                                ),
                                const SizedBox(width: 2),
                                const Icon(EvaIcons.edit2Outline, size: 9, color: Color(0xFF10B981)),
                              ],
                            ),
                          ),
                        )
                      else
                        Text(AppHelper.translate("waiting_for_target_class"), style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  // WIDGET TARGET PANEL (Di Kanan pada Desktop, Di Bawah pada Mobile)
  Widget _buildTargetSidePanel({required bool isMobile}) {
    return Obx(() {
      final targetClass = controller.targetClassroom.value;
      if (targetClass == null) {
        return Container(
          padding: const EdgeInsets.all(24),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Remix.school_line, size: 48, color: Theme.of(context).dividerColor.withOpacity(0.2)),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate("empty_target_class"),
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate("select_target_class_to_see_students"),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? kSpacing : 20, vertical: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05))),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Remix.check_double_line, size: 16, color: Color(0xFF10B981)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("students_in_class", args: [targetClass.name.toString()]),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Text(
                        AppHelper.translate("registered_count", args: [controller.targetClassStudents.length.toString()]),
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (controller.isLoadingTarget.value)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: LoadingAnimationWidget()),
            )
          else if (controller.targetClassStudents.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(AppHelper.translate("no_students_yet"), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: controller.targetClassStudents.length,
                padding: EdgeInsets.symmetric(horizontal: isMobile ? kSpacing : 20, vertical: 12),
                itemBuilder: (context, index) => _buildTargetStudentTile(controller.targetClassStudents[index]),
              ),
            ),
        ],
      );
    });
  }

  Widget _buildTargetStudentTile(StudentAdmissionModel student) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          ImageWidget(
            imageUrl: student.studentImage,
            initial: AppHelper.getInitials(student.name ?? 'US'),
            bgColor: AppHelper.getBgImageColor(student.id ?? ''),
            width: 32,
            height: 32,
            borderRadius: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(student.runningYear ?? '', style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Remix.group_line, size: 48, color: Theme.of(context).dividerColor.withOpacity(0.3)),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(subtitle, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
      ],
    );
  }

  void _confirmPromotion() {
    AppDialog.show(
      context: context,
      title: 'Konfirmasi Kenaikan Kelas',
      content: 'Anda akan mempromosikan ${controller.selectedAdmissions.length} siswa ke tahun ajaran ${controller.targetRunningYear.value}. Lanjutkan?',
      confirmText: 'Promosikan',
      cancelText: 'Batal',
      onConfirm: () async {
        final result = await controller.promoteStudents();
        if (result != null && context.mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => PromotionResultDialog(
              successes: result['successes'] ?? [],
              skips: result['skips'] ?? [],
              onClose: () {
                Navigator.pop(ctx);
              },
            ),
          );
        }
      },
    );
  }

  void _showYearPicker(bool isSource) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          itemCount: controller.runningYears.length,
          itemBuilder: (context, index) {
            final year = controller.runningYears[index];
            return ListTile(
              title: Text(year, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              onTap: () {
                if (isSource) {
                  controller.sourceRunningYear.value = year;
                } else {
                  controller.targetRunningYear.value = year;
                }
                Navigator.pop(context);
              },
            );
          },
        );
      },
    );
  }

  void _showClassroomPicker(bool isSource) {
    final currentYear = isSource ? controller.sourceRunningYear.value : controller.targetRunningYear.value;

    if (currentYear == null) {
      AppSnackbar.warning(context, 'Pilih Tahun Ajaran terlebih dahulu.');
      return;
    }

    AppModal.show(
      context: context,
      builder: (ctx) => ClassroomPickerDialog(
        runningYear: currentYear,
        selectedClassroom: isSource ? controller.sourceClassroom : controller.targetClassroom,
        onClassroomSelected: (classroom) {
          if (isSource) {
            controller.sourceClassroom.value = classroom;
          } else {
            controller.targetClassroom.value = classroom;
          }
        },
      ),
    );
  }

  void _changeIndividualTarget(String studentId) {
    if (controller.targetRunningYear.value == null) return;

    final tempRxn = Rxn<ClassroomModel>(controller.individualTargets[studentId] ?? controller.targetClassroom.value);

    AppModal.show(
      context: context,
      builder: (ctx) => ClassroomPickerDialog(
        runningYear: controller.targetRunningYear.value,
        selectedClassroom: tempRxn,
        onClassroomSelected: (classroom) {
          if (classroom != null) {
            controller.setIndividualTarget(studentId, classroom);
          }
        },
      ),
    );
  }
}

// ==========================================
// DIALOG HASIL KENAIKAN KELAS (RESULT DIALOG)
// ==========================================
class PromotionResultDialog extends StatelessWidget {
  final List<Map<String, dynamic>> successes;
  final List<Map<String, dynamic>> skips;
  final VoidCallback onClose;

  const PromotionResultDialog({
    super.key,
    required this.successes,
    required this.skips,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Remix.check_double_line, color: Color(0xFF10B981), size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppHelper.translate("promotion_report"), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        AppHelper.translate("success_skipped_count", args: [successes.length.toString(), skips.length.toString()]),
                        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                children: [
                  if (successes.isNotEmpty) ...[
                    Text(AppHelper.translate("successfully_promoted"), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    ...successes.map(
                      (e) => _buildResultRow(
                        context,
                        name: e['name'],
                        desc: "Tujuan: ${e['target']}",
                        isSuccess: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (skips.isNotEmpty) ...[
                    Text(
                      AppHelper.translate("skipped_not_processed"),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.orange),
                    ),
                    const SizedBox(height: 8),
                    ...skips.map(
                      (e) => _buildResultRow(
                        context,
                        name: e['name'],
                        desc: e['reason'],
                        isSuccess: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: onClose,
                child: Text(
                  AppHelper.translate("done_and_close"),
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultRow(BuildContext context, {required String name, required String desc, required bool isSuccess}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill, color: isSuccess ? const Color(0xFF10B981) : Colors.orange, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(desc, style: TextStyle(fontSize: 11, color: isSuccess ? const Color(0xFF10B981) : Colors.orange)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
