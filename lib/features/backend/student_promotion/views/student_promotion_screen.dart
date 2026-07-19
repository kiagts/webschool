import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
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
        title: const Text("Student Promotion", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: false,
        actions: [
          _buildAppBarAction(),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: kSpacing, left: kSpacing, right: kSpacing),
                  child: _buildConfigurationHeader(),
                ),
              ),
              _buildStudentsListSliver(),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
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
          backgroundColor: const Color(0xFF10B981), // Soft Emerald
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

  Widget _buildConfigurationHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return Flex(
            direction: isMobile ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: isMobile ? 0 : 1, child: _buildConfigCard(isSource: true)),
              if (isMobile)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Icon(Remix.arrow_down_double_line, size: 24, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Icon(Remix.arrow_right_double_line, size: 28, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                ),
              Expanded(flex: isMobile ? 0 : 1, child: _buildConfigCard(isSource: false)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildConfigCard({required bool isSource}) {
    final bgColor = isSource ? Theme.of(context).primaryColor : const Color(0xFF10B981);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: bgColor.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bgColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(isSource ? Remix.upload_cloud_2_line : Remix.download_cloud_2_line, size: 14, color: bgColor),
              ),
              const SizedBox(width: 8),
              Text(
                isSource ? "Source Class" : "Target Class",
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: bgColor),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Obx(
            () => _buildDropdownSelector(
              label: "Running Year",
              value: isSource ? controller.sourceRunningYear.value : controller.targetRunningYear.value,
              icon: Remix.calendar_line,
              onTap: () => _showYearPicker(isSource),
            ),
          ),
          const SizedBox(height: 10),
          Obx(
            () => _buildDropdownSelector(
              label: "Classroom",
              value: isSource ? controller.sourceClassroom.value?.name : controller.targetClassroom.value?.name,
              icon: Remix.building_2_line,
              onTap: () => _showClassroomPicker(isSource),
              isPrimary: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownSelector({required String label, required String? value, required IconData icon, required VoidCallback onTap, bool isPrimary = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? 'Select $label',
                    style: TextStyle(fontSize: 12, fontWeight: value != null ? FontWeight.w700 : FontWeight.normal, color: value != null ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(EvaIcons.chevronDown, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentsListSliver() {
    return Obx(() {
      if (controller.isLoading.value) {
        return const SliverFillRemaining(child: Center(child: LoadingAnimationWidget()));
      }

      if (controller.sourceClassroom.value == null) {
        return SliverFillRemaining(child: _emptyState("Pilih Kelas Asal", "Silakan pilih kelas sumber untuk memuat data siswa."));
      }

      if (controller.sourceStudents.isEmpty) {
        return SliverFillRemaining(child: _emptyState("Siswa Kosong", "Tidak ada siswa aktif di kelas ini."));
      }

      return SliverMainAxisGroup(
        slivers: [
          // Select All Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(kSpacing, 24, kSpacing, 8),
              child: Row(
                children: [
                  Obx(() {
                    bool isTargetReady = controller.targetClassroom.value != null;
                    int validCount = controller.sourceStudents.where((s) => controller.getDisableReason(s) == null).length;
                    bool allValidSelected = validCount > 0 && controller.selectedAdmissions.length == validCount;

                    return Checkbox(
                      value: allValidSelected,
                      activeColor: Theme.of(context).primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      onChanged: isTargetReady ? (v) => controller.toggleSelectAll(v ?? false) : null,
                    );
                  }),
                  Text("Select All (${controller.sourceStudents.length})", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const Spacer(),
                  if (controller.isCheckingTarget.value)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: LoadingAnimationWidget(),
                    ),
                  Obx(
                    () => Text(
                      "${controller.selectedAdmissions.length} Selected",
                      style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // List Items
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final student = controller.sourceStudents[index];

                  return Obx(() {
                    final disableReason = controller.getDisableReason(student);
                    final canSelect = disableReason == null;
                    final isSelected = controller.selectedAdmissions.contains(student.id);
                    final specificTarget = controller.individualTargets[student.id] ?? controller.targetClassroom.value;

                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: canSelect ? 1.0 : 0.5, // Mengurangi opacity jika tidak bisa dipilih
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.03) : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.06)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isSelected,
                                activeColor: Theme.of(context).primaryColor,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                onChanged: canSelect ? (v) => controller.toggleSelection(student.id!) : null,
                              ),
                              ImageWidget(
                                imageUrl: student.studentImage,
                                initial: AppHelper.getInitials(student.name ?? 'US'),
                                bgColor: AppHelper.getBgImageColor(student.id ?? ''),
                                width: 40,
                                height: 40,
                                borderRadius: 40,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(student.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                    const SizedBox(height: 4),

                                    // Informasi mengapa tidak bisa dipilih atau Chip Kelas Target
                                    if (!canSelect && controller.targetClassroom.value != null)
                                      Text(
                                        disableReason,
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent),
                                      )
                                    else if (controller.targetClassroom.value != null)
                                      InkWell(
                                        onTap: () => _changeIndividualTarget(student.id!),
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Remix.arrow_right_line, size: 10, color: Color(0xFF10B981)),
                                              const SizedBox(width: 4),
                                              Text(
                                                specificTarget?.name ?? 'Pilih Tujuan',
                                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(EvaIcons.edit2Outline, size: 10, color: Color(0xFF10B981)),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                      Text('Menunggu target kelas...', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  });
                },
                childCount: controller.sourceStudents.length,
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _emptyState(String title, String subtitle) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Remix.group_line, size: 54, color: Theme.of(context).dividerColor.withOpacity(0.3)),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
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
                // Opsi: Refresh data Source Classes jika dirasa perlu
                // controller.fetchSourceStudents();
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
              title: Text(year, style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                if (isSource)
                  controller.sourceRunningYear.value = year;
                else
                  controller.targetRunningYear.value = year;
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
          if (isSource)
            controller.sourceClassroom.value = classroom;
          else
            controller.targetClassroom.value = classroom;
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
                      const Text("Laporan Kenaikan Kelas", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text("Berhasil: ${successes.length}  |  Dilewati: ${skips.length}", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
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
                    const Text("Berhasil Dipromosikan", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                    const Text(
                      "Dilewati (Tidak Diproses)",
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
                child: const Text(
                  'Selesai & Tutup',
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
