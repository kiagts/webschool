import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';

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
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showClassFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Pilih Filter Kelas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  IconButton(icon: const Icon(EvaIcons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            Flexible(
              child: Obx(
                () => ListView.builder(
                  shrinkWrap: true,
                  itemCount: controller.availableClasses.length,
                  itemBuilder: (context, index) {
                    final className = controller.availableClasses[index];
                    final isSelected = controller.selectedClassFilter.value == className;
                    return ListTile(
                      title: Text(
                        className,
                        style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? Theme.of(context).primaryColor : null),
                      ),
                      trailing: isSelected ? Icon(EvaIcons.checkmark, color: Theme.of(context).primaryColor) : null,
                      onTap: () {
                        controller.selectedClassFilter.value = className;
                        controller.applyFilters();
                        Navigator.pop(ctx);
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
  }

  void _showEditStatusBottomSheet(String studentId, AttendanceStudentDetail detail) {
    String localStatus = detail.finalStatus;
    final noteTextController = TextEditingController(text: detail.notes ?? '');

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Text(detail.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 4),
              Text("Kelas: ${detail.className}", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              const SizedBox(height: 24),

              const Text("Ubah Status Kehadiran:", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),

              Wrap(
                spacing: 12,
                runSpacing: 12,
                children:
                    [
                      {'label': 'Hadir', 'value': 'present', 'color': Colors.green},
                      {'label': 'Telat', 'value': 'late', 'color': Colors.orange},
                      {'label': 'Cepat', 'value': 'early', 'color': Colors.blue},
                      {'label': 'Izin', 'value': 'permission', 'color': Colors.purple},
                      {'label': 'Sakit', 'value': 'sick', 'color': Colors.amber},
                      {'label': 'Alpa', 'value': 'absent', 'color': Colors.redAccent},
                    ].map((item) {
                      final isSelected = localStatus == item['value'];
                      final activeColor = item['color'] as Color;
                      return GestureDetector(
                        onTap: () => setModalState(() => localStatus = item['value'] as String),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? activeColor.withOpacity(0.12) : Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: isSelected ? activeColor.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.08)),
                          ),
                          child: Text(
                            item['label'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              color: isSelected ? activeColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 24),

              TextField(
                controller: noteTextController,
                maxLines: 2,
                style: const TextStyle(fontSize: 13),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: "Catatan Tambahan (Keterangan)",
                  hintText: "Masukkan alasan jika izin/sakit...",
                  borderRadius: 14,
                ),
              ),
              const SizedBox(height: 30),

              Align(
                alignment: Alignment.centerRight,
                child: DynamicButton(
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.updateStudentStatus(studentId, localStatus, noteTextController.text);
                  },
                  backgroundColor: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(30),
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  builder: (_) => const Text(
                    "Terapkan",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSyncOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Opsi Sinkronisasi", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text("Pilih metode penarikan data dari sistem absensi.", style: TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 24),

              _buildSyncOptionTile(
                title: "Soft Sync (Sinkron Sebagian)",
                subtitle: "Hanya menarik jam masuk/pulang. Status yang diubah manual (Izin/Sakit) TIDAK tertimpa.",
                icon: Remix.refresh_line,
                color: Colors.blue,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(isFinal: false, isHardSync: false);
                },
              ),
              const SizedBox(height: 12),

              _buildSyncOptionTile(
                title: "Hard Sync (Sinkron Penuh)",
                subtitle: "Menarik ulang semua data dari mesin. PERINGATAN: Perubahan manual akan tertimpa!",
                icon: Remix.refresh_fill,
                color: Colors.redAccent,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(isFinal: false, isHardSync: true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncOptionTile({required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Obx(() {
          final isFinalized = controller.currentRecap.value?.isFinalized ?? false;
          final hasData = controller.currentRecap.value != null;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Buku Besar Rekap", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (hasData) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isFinalized ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: isFinalized ? Colors.green.withOpacity(0.3) : Colors.orange.withOpacity(0.3)),
                  ),
                  child: Text(
                    isFinalized ? "FINAL" : "DRAFT",
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isFinalized ? Colors.green : Colors.orange),
                  ),
                ),
              ],
            ],
          );
        }),
        elevation: 0,
        centerTitle: false,
        actions: [
          Obx(() {
            final hasData = controller.currentRecap.value != null;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            final isLoading = controller.isLoading.value;

            if (isLoading) return const SizedBox.shrink();

            return Row(
              children: [
                // Tombol Hapus Rekap
                if (hasData)
                  IconButton(
                    icon: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 20),
                    tooltip: "Hapus Rekap",
                    onPressed: _showDeleteConfirmationDialog,
                  ),

                // Tombol Simpan
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 12, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: Colors.orange.shade500,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        builder: (_) => const Row(
                          children: [
                            Icon(Remix.save_3_line, size: 16, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              "Simpan",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!hasUnsavedChanges) const SizedBox(width: 12),
              ],
            );
          }),
        ],
      ),

      // ---> FAB MURNI HANYA UNTUK SINKRONISASI DI MOBILE <---
      floatingActionButton: Obx(() {
        if (controller.isLoading.value || !isMobile) return const SizedBox.shrink();

        final isFinalized = controller.currentRecap.value?.isFinalized == true;
        if (isFinalized) return const SizedBox.shrink(); // Sembunyikan FAB jika data sudah final

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: Theme.of(context).primaryColor,
          icon: const Icon(Remix.download_cloud_2_line, color: Colors.white),
          label: const Text(
            "Sinkronisasi",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        );
      }),

      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- BARIS TANGGAL, FINALISASI & SYNC ---
                        Row(
                          children: [
                            InkWell(
                              onTap: () => _pickDate(context),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(16)),
                                child: Row(
                                  children: [
                                    Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).primaryColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_drop_down, size: 20, color: Theme.of(context).primaryColor),
                                  ],
                                ),
                              ),
                            ),
                            Spacer(),
                            const SizedBox(width: 8),

                            // TOMBOL FINALISASI DAN SYNC (Muncul di Mobile & Desktop)
                            Obx(() {
                              final isFinalized = controller.currentRecap.value?.isFinalized == true;
                              final hasData = controller.currentRecap.value != null;

                              return Row(
                                spacing: 8,
                                children: [
                                  // Jika Finalized -> Tombol Unfinalize & Badge
                                  if (isFinalized) ...[
                                    DynamicButton(
                                      onTap: () => controller.unfinalizeRecap(),
                                      backgroundColor: Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.circular(12),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      builder: (_) => Row(
                                        children: [
                                          Icon(Remix.lock_unlock_line, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                          const SizedBox(width: 6),
                                          Text(
                                            "Batal Final",
                                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  // Jika Belum Finalized
                                  if (!isFinalized) ...[
                                    if (hasData) ...[
                                      // ---> TOMBOL FINALISASI <---
                                      DynamicButton(
                                        onTap: () => controller.finalizeRecap(),
                                        backgroundColor: Colors.green.shade600,
                                        borderRadius: BorderRadius.circular(12),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        builder: (_) => const Row(
                                          children: [
                                            Icon(Remix.lock_2_line, size: 16, color: Colors.white),
                                            SizedBox(width: 6),
                                            Text(
                                              "Finalisasi",
                                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    // ---> TOMBOL SYNC DESKTOP ONLY <---
                                    // Karena di mobile sinkronisasi sudah ada di FAB
                                    if (!isMobile)
                                      DynamicButton(
                                        onTap: _showSyncOptionsBottomSheet,
                                        backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                                        hoverColor: Theme.of(context).primaryColor.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(12),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        builder: (_) => Row(
                                          children: [
                                            Icon(hasData ? Remix.refresh_line : Remix.download_cloud_2_line, size: 16, color: Theme.of(context).primaryColor),
                                            const SizedBox(width: 6),
                                            Text(
                                              hasData ? "Sinkronisasi" : "Tarik Data",
                                              style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ],
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 20),

                        _buildStatsGrid(),
                        const SizedBox(height: 24),

                        if (controller.availableSessions.length > 1) ...[
                          SizedBox(
                            height: 38,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: controller.availableSessions.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final session = controller.availableSessions[index];
                                final isSelected = controller.selectedSessionId.value == session.id;
                                return GestureDetector(
                                  onTap: () => controller.changeSession(session.id),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(20)),
                                    child: Text(
                                      session.title,
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.grey.shade600),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        const Text("Daftar Lembar Rekap", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.03), borderRadius: BorderRadius.circular(12)),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                _buildFilterBtn("Semua", "all"),
                                _buildFilterBtn("Hadir", "present"),
                                _buildFilterBtn("Cepat", "early"),
                                _buildFilterBtn("Telat", "late"),
                                _buildFilterBtn("Izin", "permission"),
                                _buildFilterBtn("Sakit", "sick"),
                                _buildFilterBtn("Alpa", "absent"),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                onChanged: (val) => controller.searchQuery.value = val,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  hintText: "Cari nama siswa...",
                                  prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).disabledColor),
                                  borderRadius: 12,
                                ),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                            const SizedBox(width: 10),
                            InkWell(
                              onTap: _showClassFilterBottomSheet,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).dividerColor.withOpacity(0.03),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                                ),
                                child: Icon(EvaIcons.funnelOutline, size: 20, color: Theme.of(context).primaryColor),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                  sliver: controller.isProcessingRecap.value
                      ? const SliverToBoxAdapter(
                          child: Center(
                            child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
                          ),
                        )
                      : controller.filteredStudentDetails.isEmpty
                      ? SliverToBoxAdapter(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(40.0),
                              child: Text("Data tidak ditemukan.", style: TextStyle(color: Theme.of(context).disabledColor)),
                            ),
                          ),
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final entry = controller.filteredStudentDetails[index];
                              return _buildStudentCompactCard(entry.key, entry.value);
                            },
                            childCount: controller.filteredStudentDetails.length,
                          ),
                        ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildFilterBtn(String title, String mode) {
    return Obx(() {
      final isSelected = controller.filterMode.value == mode;
      return InkWell(
        onTap: () => controller.changeFilter(mode),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          margin: const EdgeInsets.only(right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 2))] : [],
          ),
          child: Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade500),
          ),
        ),
      );
    });
  }

  Widget _buildStatsGrid() {
    final r = controller.currentRecap.value;
    return LayoutBuilder(
      builder: (context, constraints) {
        final double spacing = 10.0;
        final int crossAxisCount = ResponsiveBuilder.isMobile(context) ? 3 : 6;
        final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            _buildStatBox(width, "Hadir", r?.presentCount ?? 0, Colors.green),
            _buildStatBox(width, "Cepat", r?.earlyCount ?? 0, Colors.blue),
            _buildStatBox(width, "Telat", r?.lateCount ?? 0, Colors.orange),
            _buildStatBox(width, "Izin", r?.permitCount ?? 0, Colors.purple),
            _buildStatBox(width, "Sakit", r?.sickCount ?? 0, Colors.amber),
            _buildStatBox(width, "Alpa", r?.absentCount ?? 0, Colors.redAccent),
          ],
        );
      },
    );
  }

  Widget _buildStatBox(double width, String label, int value, Color color) {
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
          Text(
            value.toString(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentCompactCard(String studentId, AttendanceStudentDetail detail) {
    Color statusColor = Colors.redAccent;
    if (detail.finalStatus == 'present')
      statusColor = Colors.green;
    else if (detail.finalStatus == 'late')
      statusColor = Colors.orange;
    else if (detail.finalStatus == 'early')
      statusColor = Colors.blue;
    else if (detail.finalStatus == 'permission')
      statusColor = Colors.purple;
    else if (detail.finalStatus == 'sick')
      statusColor = Colors.amber;

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(detail.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        detail.finalStatus.toUpperCase(),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text("Kelas: ${detail.className}  |  In: $inTime • Out: $outTime", style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                if (detail.notes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      "📝 Catatan: ${detail.notes}",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.purple.shade400),
                    ),
                  ),
              ],
            ),
          ),

          if (!isFinalized)
            IconButton(
              icon: Icon(Remix.edit_box_line, size: 18, color: Theme.of(context).primaryColor.withOpacity(0.7)),
              onPressed: () => _showEditStatusBottomSheet(studentId, detail),
            ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Remix.error_warning_line, color: Colors.redAccent),
            SizedBox(width: 8),
            Text("Hapus Rekap?", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: const Text(
          "Apakah Anda yakin ingin menghapus data rekap ini? Tindakan ini hanya menghapus lembar rekap (Buku Besar) dan TIDAK akan menghapus data log absen dari mesin/records.",
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              "Batal",
              style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.bold),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteRecap();
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => const Text(
              "Hapus Rekap",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
