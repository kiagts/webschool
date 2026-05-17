import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/institution_attendance_recap_controller.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

class InstitutionAttendanceRecapScreen extends StatefulWidget {
  const InstitutionAttendanceRecapScreen({super.key});

  @override
  State<InstitutionAttendanceRecapScreen> createState() => _InstitutionAttendanceRecapScreenState();
}

class _InstitutionAttendanceRecapScreenState extends State<InstitutionAttendanceRecapScreen> {
  late InstitutionAttendanceRecapController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceRecapController(context: context));
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceRecapController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) controller.changeDate(picked);
  }

  void _confirmRecap(bool isFinal) {
    AppDialog.show(
      context: context,
      title: isFinal ? "Finalisasi Absensi?" : "Tarik Data Live?",
      content: isFinal ? "Tindakan ini akan mengunci data absen hari ini sebagai data final." : "Ini akan menarik semua data scan terbaru dari Kiosk/Scanner ke Buku Besar.",
      confirmText: isFinal ? "Ya, Finalisasi" : "Tarik Sekarang",
      onConfirm: () => controller.compileAndRecapSession(isFinal: isFinal),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Buku Besar Rekapitulasi", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        final isRecapped = controller.currentRecap.value != null;
        final isFinalized = controller.currentRecap.value?.isFinalized ?? false;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(kSpacing),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: () => _pickDate(context),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).primaryColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                    ),
                                    const Icon(Icons.arrow_drop_down, size: 20),
                                  ],
                                ),
                              ),
                            ),
                            if (!isFinalized)
                              Row(
                                children: [
                                  if (isRecapped)
                                    DynamicButton(
                                      onTap: () => _confirmRecap(true),
                                      backgroundColor: Colors.redAccent,
                                      borderRadius: BorderRadius.circular(16),
                                      builder: (_) => const Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        child: Text(
                                          "Finalisasi",
                                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 8),
                                  DynamicButton(
                                    onTap: () => _confirmRecap(false),
                                    backgroundColor: Theme.of(context).primaryColor,
                                    borderRadius: BorderRadius.circular(16),
                                    builder: (_) => Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      child: controller.isProcessingRecap.value
                                          ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                          : Text(
                                              isRecapped ? "Sync Ulang" : "Rekap Sekarang",
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                            ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                child: const Row(
                                  children: [
                                    Icon(EvaIcons.lockOutline, size: 14, color: Colors.green),
                                    SizedBox(width: 4),
                                    Text(
                                      "Final",
                                      style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        if (controller.availableSessions.length > 1) ...[
                          const Text("Jadwal Sesi & Event", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: controller.availableSessions.length,
                              separatorBuilder: (context, index) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final session = controller.availableSessions[index];
                                final isSelected = controller.selectedSessionId.value == session.id;
                                return GestureDetector(
                                  onTap: () => controller.changeSession(session.id),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    decoration: BoxDecoration(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(20)),
                                    child: Text(
                                      session.title,
                                      style: TextStyle(fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 13),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        if (!isRecapped)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 60.0),
                              child: Text("Data Belum Direkap", style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          )
                        else ...[
                          _buildStatsGrid(controller.currentRecap.value!),
                          const SizedBox(height: 32),
                          Row(
                            children: [
                              const Text("Buku Besar Siswa", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const Spacer(),
                              Obx(
                                () => Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: controller.selectedClassroomId.value, // MENGGUNAKAN ID
                                      hint: const Text("Semua Kelas", style: TextStyle(fontSize: 12)),
                                      items: [
                                        const DropdownMenuItem(value: null, child: Text("Semua Kelas")),
                                        ...controller.classrooms.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name ?? ''))).toList(), // MENGGUNAKAN c.id
                                      ],
                                      onChanged: (val) => controller.changeClassroom(val),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                            ),
                            child: Row(
                              children: [
                                const Icon(EvaIcons.searchOutline, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: controller.searchController,
                                    onChanged: (val) => controller.searchStudent(val),
                                    decoration: const InputDecoration(hintText: "Cari nama siswa...", border: InputBorder.none, isDense: true),
                                  ),
                                ),
                                Obx(
                                  () => controller.searchQuery.value.isNotEmpty
                                      ? InkWell(
                                          onTap: () {
                                            controller.searchController.clear();
                                            controller.searchStudent('');
                                          },
                                          child: const Icon(EvaIcons.closeCircle, size: 18),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildFilterBtn("Semua", "all"),
                                _buildFilterBtn("Hadir", "present"),
                                _buildFilterBtn("Telat", "late"),
                                _buildFilterBtn("Sakit", "sick"),
                                _buildFilterBtn("Izin", "permit"),
                                _buildFilterBtn("Alpa", "absent"),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ),
                if (isRecapped)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                    sliver: controller.filteredStudents.isEmpty
                        ? const SliverToBoxAdapter(
                            child: Center(
                              child: Padding(padding: EdgeInsets.all(40.0), child: Text("Tidak ada siswa yang sesuai.")),
                            ),
                          )
                        : SliverList(delegate: SliverChildBuilderDelegate((context, index) => _buildStudentLedgerCard(controller.filteredStudents[index]), childCount: controller.filteredStudents.length)),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildFilterBtn(String title, String mode) {
    final isSelected = controller.filterMode.value == mode;
    return InkWell(
      onTap: () => controller.changeFilter(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: isSelected ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
        child: Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Theme.of(context).disabledColor),
        ),
      ),
    );
  }

  Widget _buildStatsGrid(InstitutionAttendanceRecapModel recap) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildStatBox(width, "Hadir", recap.presentCount, EvaIcons.checkmarkCircle2Outline, Colors.green),
            _buildStatBox(width, "Telat", recap.lateCount, EvaIcons.alertTriangleOutline, Colors.orange),
            _buildStatBox(width, "Sakit", recap.sickCount, EvaIcons.thermometerPlusOutline, Colors.purple),
            _buildStatBox(width, "Izin", recap.permitCount, EvaIcons.briefcaseOutline, Colors.blue),
            _buildStatBox(width, "Alpa", recap.absentCount, EvaIcons.closeCircleOutline, Colors.redAccent),
          ],
        );
      },
    );
  }

  Widget _buildStatBox(double width, String label, int value, IconData icon, Color color) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(value.toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
        ],
      ),
    );
  }

  Widget _buildStudentLedgerCard(AttendanceStudentDetail detail) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(detail.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const Spacer(),
              Text(
                detail.finalStatus.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildTimeInfo("Masuk", detail.checkIn.time, detail.checkIn.scanned),
              _buildTimeInfo("Pulang", detail.checkOut.time, detail.checkOut.scanned),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeInfo(String label, Timestamp? time, bool scanned) {
    final t = time != null ? DateFormat('HH:mm').format(time.toDate()) : '--:--';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
        Row(
          children: [
            Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (scanned)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.qr_code, size: 10, color: Colors.green),
              ),
          ],
        ),
      ],
    );
  }
}
