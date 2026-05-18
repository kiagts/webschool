import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';

import '../controllers/attendance_officer_controller.dart';

class AttendanceOfficerListScreen extends StatefulWidget {
  const AttendanceOfficerListScreen({super.key});

  @override
  State<AttendanceOfficerListScreen> createState() => _AttendanceOfficerListScreenState();
}

class _AttendanceOfficerListScreenState extends State<AttendanceOfficerListScreen> {
  late AttendanceOfficerController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceOfficerController());
  }

  @override
  void dispose() {
    Get.delete<AttendanceOfficerController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Petugas Absensi", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        elevation: 0,
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          controller.clearForm();
          _showAddOfficerBottomSheet(context);
        },
        backgroundColor: Theme.of(context).primaryColor,
        elevation: 2,
        label: const Row(
          children: [
            Icon(EvaIcons.plus, size: 18, color: Colors.white),
            SizedBox(width: 6),
            Text(
              "Tambah Petugas",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.officers.isEmpty) {
          return Center(
            child: Text(
              "Belum ada petugas absensi terpilih.",
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
            ),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView.separated(
              padding: const EdgeInsets.all(kSpacing),
              itemCount: controller.officers.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final officer = controller.officers[index];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, 4))],
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  ),
                  child: Row(
                    children: [
                      ImageWidget(
                        width: 44,
                        height: 44,
                        borderRadius: 22,
                        imageUrl: officer.officerImage,
                        initial: officer.officerName.isNotEmpty ? officer.officerName[0].toUpperCase() : '?',
                        bgColor: Theme.of(context).primaryColor.withOpacity(0.1),
                        initialFontSize: 16,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(officer.officerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Remix.map_pin_2_line, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                                const SizedBox(width: 4),
                                Text(officer.assignedGate ?? '-', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (officer.canScanStudent) _buildSoftPermissionBadge(context, "Siswa", Colors.blue),
                                if (officer.canScanTeacher) _buildSoftPermissionBadge(context, "Guru", Colors.teal),
                                if (officer.canScanStaff) _buildSoftPermissionBadge(context, "Staf", Colors.purple),
                                if (officer.canRecapAttendance) _buildSoftPermissionBadge(context, "Rekap", Colors.orange),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // --- ACTION BUTTONS (EDIT & DELETE) ---
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(Remix.edit_line, color: Theme.of(context).primaryColor.withOpacity(0.7), size: 18),
                            onPressed: () {
                              controller.prepareEditForm(officer);
                              _showEditOfficerBottomSheet(context, officer);
                            },
                          ),
                          IconButton(
                            icon: Icon(Remix.delete_bin_line, color: Colors.red.shade300, size: 18),
                            onPressed: () => controller.deleteOfficer(context, officer.id),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      }),
    );
  }

  Widget _buildSoftPermissionBadge(BuildContext context, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color.withOpacity(0.9)),
      ),
    );
  }

  // --- BOTTOM SHEET EDIT PETUGAS (COMPACT & CLEAN) ---
  void _showEditOfficerBottomSheet(BuildContext context, AttendanceOfficerModel officer) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: EasySeparatedColumn(
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const Text("Ubah Pengaturan Petugas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),

              // Tampilan Profil Terkunci (Denormalized preview)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      width: 40,
                      height: 40,
                      borderRadius: 20,
                      imageUrl: officer.officerImage,
                      initial: officer.officerName[0].toUpperCase(),
                      bgColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    ),
                    const SizedBox(width: 12),
                    Text(officer.officerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
              ),

              TextField(
                controller: controller.gateController,
                style: const TextStyle(fontSize: 13),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: "Lokasi Pos Penjagaan / Gerbang",
                  hintText: "Contoh: Gerbang Utama",
                ),
              ),
              const Text("Izin Melakukan Scan:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Obx(
                () => Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _buildCheckboxTile("Siswa", controller.canScanStudent),
                    _buildCheckboxTile("Guru", controller.canScanTeacher),
                    _buildCheckboxTile("Staf", controller.canScanStaff),
                  ],
                ),
              ),
              const Text("Izin Manajemen Data:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Obx(
                () => Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _buildCheckboxTile("Akses Laporan & Rekap", controller.canRecapAttendance),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Align(
                  alignment: Alignment.centerRight,
                  child: DynamicButton(
                    onTap: controller.isSaving.value ? null : () => controller.updateOfficer(context, officer.id),
                    backgroundColor: Theme.of(context).primaryColor,
                    borderRadius: BorderRadius.circular(30),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    builder: (_) => controller.isSaving.value
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text(
                            "Simpan Perubahan",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- FORM TAMBAH PETUGAS BARU (TETAP SAMA) ---
  void _showAddOfficerBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: EasySeparatedColumn(
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const Text("Tambah Petugas Baru", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),

              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pilih Guru / Staf*',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => _showUserSelectionBottomSheet(context),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Obx(
                              () => Text(
                                controller.selectedUser.value?.name ?? 'Cari nama pegawai...',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: controller.selectedUser.value == null ? Colors.grey.shade500 : Theme.of(context).colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          Icon(EvaIcons.searchOutline, size: 18, color: Colors.grey.shade500),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              TextField(
                controller: controller.gateController,
                style: const TextStyle(fontSize: 13),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: "Lokasi Pos Penjagaan / Gerbang",
                  hintText: "Contoh: Gerbang Utama",
                ),
              ),
              const Text("Izin Melakukan Scan:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Obx(
                () => Row(
                  children: [
                    _buildCheckboxTile("Siswa", controller.canScanStudent),
                    _buildCheckboxTile("Guru", controller.canScanTeacher),
                    _buildCheckboxTile("Staf", controller.canScanStaff),
                  ],
                ),
              ),
              const Text("Izin Manajemen Data:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Obx(
                () => Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _buildCheckboxTile("Akses Laporan & Rekap", controller.canRecapAttendance),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Align(
                  alignment: Alignment.centerRight,
                  child: DynamicButton(
                    onTap: controller.isSaving.value ? null : () => controller.addOfficer(context),
                    backgroundColor: Theme.of(context).primaryColor,
                    borderRadius: BorderRadius.circular(30),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    builder: (_) => controller.isSaving.value
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text(
                            "Simpan Petugas",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showUserSelectionBottomSheet(BuildContext context) {
    controller.loadAvailableUsers();
    controller.searchController.clear();
    controller.searchUsers('');

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: TextField(
                controller: controller.searchController,
                onChanged: controller.searchUsers,
                autofocus: true,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: "Cari nama pegawai...",
                  hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                  prefixIcon: Icon(EvaIcons.searchOutline, color: Colors.grey.shade500),
                  filled: true,
                  fillColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                if (controller.isFetchingUsers.value) return const Center(child: LoadingAnimationWidget());
                if (controller.filteredUsers.isEmpty) return const Center(child: Text("Tidak ditemukan pegawai"));

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: controller.filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = controller.filteredUsers[index];
                    return InkWell(
                      onTap: () {
                        controller.selectedUser.value = user;
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        child: Row(
                          children: [
                            ImageWidget(
                              width: 46,
                              height: 46,
                              borderRadius: 23,
                              imageUrl: user.image,
                              initial: user.name?.isNotEmpty == true ? user.name!.substring(0, 1).toUpperCase() : '?',
                              bgColor: Theme.of(context).primaryColor.withOpacity(0.1),
                              initialFontSize: 16,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    (user.role ?? '-').toUpperCase(),
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                                  ),
                                ],
                              ),
                            ),
                            Icon(EvaIcons.chevronRightOutline, size: 18, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckboxTile(String label, RxBool state) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(
          value: state.value,
          activeColor: Theme.of(context).primaryColor,
          side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
          onChanged: (val) => state.value = val ?? false,
        ),
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 8),
      ],
    );
  }
}
