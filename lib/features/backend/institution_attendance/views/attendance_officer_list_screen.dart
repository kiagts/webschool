import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;

    const Color softAccent = Color(0xFFF48FB1);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppHelper.translate("attendance_officers"),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 1.2),
        ),
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 10, bottom: 10),
              child: DynamicButton(
                onTap: () {
                  controller.clearForm();
                  _showAddOfficerBottomSheet(context);
                },
                backgroundColor: softAccent,
                borderRadius: BorderRadius.circular(8),
                builder: (isHovered) => Row(
                  children: [
                    Icon(Remix.add_line, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text(
                      AppHelper.translate("add_officer"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !isDesktop
          ? SizedBox(
              height: 40,
              child: FloatingActionButton.extended(
                onPressed: () {
                  controller.clearForm();
                  _showAddOfficerBottomSheet(context);
                },
                backgroundColor: softAccent,
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                icon: const Icon(Remix.add_line, color: Colors.white, size: 16),
                label: Text(
                  AppHelper.translate("add_officer"),
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11),
                ),
              ),
            )
          : null,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: softAccent.withOpacity(0.03), blurRadius: 30, spreadRadius: -5, offset: const Offset(0, 8)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: Obx(() {
                if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
                if (controller.officers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Remix.user_settings_line, size: 36, color: textSub.withOpacity(0.3)),
                        const SizedBox(height: 10),
                        Text(AppHelper.translate("no_attendance_officer_selected"), style: TextStyle(fontSize: 11, color: textSub)),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(isDesktop ? 24 : 16).copyWith(bottom: 100),
                  itemCount: controller.officers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return _buildOfficerCard(controller.officers[index], isDark, cardBg, textMain, textSub, borderColor);
                  },
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfficerCard(AttendanceOfficerModel officer, bool isDark, Color cardBg, Color textMain, Color textSub, Color borderColor) {
    final inputBg = isDark ? const Color(0xFF1A1B22) : const Color(0xFFF9FAFB);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: inputBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ImageWidget(
            width: 40,
            height: 40,
            borderRadius: 20,
            imageUrl: officer.officerImage,
            initial: officer.officerName.isNotEmpty ? officer.officerName[0].toUpperCase() : '?',
            bgColor: const Color(0xFFF48FB1).withOpacity(0.12),
            initialFontSize: 16,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  officer.officerName,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textMain),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Remix.map_pin_2_line, size: 10, color: textSub),
                    const SizedBox(width: 4),
                    Text(
                      officer.assignedGate ?? '-',
                      style: TextStyle(fontSize: 10, color: textSub, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (officer.canScanStudent) _buildSoftPermissionBadge("Siswa", Colors.blue),
                    if (officer.canScanTeacher) _buildSoftPermissionBadge("Guru", Colors.teal),
                    if (officer.canScanStaff) _buildSoftPermissionBadge("Staf", Colors.purple),
                    if (officer.canRecapAttendance) _buildSoftPermissionBadge("Rekap", Colors.orange),
                  ],
                ),
              ],
            ),
          ),
          // --- POPUP MENU ACTION BUTTONS ---
          PopupMenuButton<String>(
            icon: Icon(Remix.more_2_line, color: textSub.withOpacity(0.6), size: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 3,
            color: cardBg,
            offset: const Offset(0, 36),
            onSelected: (val) {
              if (val == 'edit') {
                controller.prepareEditForm(officer);
                _showEditOfficerBottomSheet(context, officer);
              } else if (val == 'delete') {
                AppDialog.show(
                  context: context,
                  title: "Hapus Petugas",
                  content: AppHelper.translate("confirm_delete_officer"),
                  confirmText: AppHelper.translate("delete_id"),
                  onConfirm: () => controller.deleteOfficer(context, officer.id),
                );
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'edit',
                height: 36,
                child: Row(
                  children: [
                    Icon(Remix.edit_line, size: 14, color: Colors.blue),
                    SizedBox(width: 10),
                    Text(AppHelper.translate("edit"), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                height: 36,
                child: Row(
                  children: [
                    Icon(Remix.delete_bin_line, size: 14, color: Colors.redAccent),
                    SizedBox(width: 10),
                    Text(
                      AppHelper.translate("delete_id"),
                      style: TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSoftPermissionBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  // --- BOTTOM SHEET EDIT PETUGAS ---
  void _showEditOfficerBottomSheet(BuildContext context, AttendanceOfficerModel officer) {
    final theme = Theme.of(context);
    final inputBg = theme.brightness == Brightness.dark ? const Color(0xFF1A1B22) : const Color(0xFFF9FAFB);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Text(AppHelper.translate("change_settings"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 14),

              // Profil Preview
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      width: 36,
                      height: 36,
                      borderRadius: 18,
                      imageUrl: officer.officerImage,
                      initial: officer.officerName[0].toUpperCase(),
                      bgColor: theme.primaryColor.withOpacity(0.12),
                    ),
                    const SizedBox(width: 12),
                    Text(officer.officerName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Form Lokasi
              Text(
                AppHelper.translate("guard_post_location"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: TextField(
                  controller: controller.gateController,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate("example_main_gate"),
                    borderRadius: 8,
                    bgColor: inputBg,
                  ).copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                ),
              ),
              const SizedBox(height: 16),

              // Permissions
              Text(
                AppHelper.translate("permission_to_scan"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              Obx(
                () => Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _buildCheckboxTile("Siswa", controller.canScanStudent),
                    _buildCheckboxTile("Guru", controller.canScanTeacher),
                    _buildCheckboxTile("Staf", controller.canScanStaff),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                AppHelper.translate("permission_data_management"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              Obx(
                () => Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _buildCheckboxTile(AppHelper.translate("report_recap_access"), controller.canRecapAttendance),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Obx(
                () => SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: DynamicButton(
                    onTap: controller.isSaving.value ? null : () => controller.updateOfficer(context, officer.id),
                    backgroundColor: theme.primaryColor,
                    borderRadius: BorderRadius.circular(8),
                    builder: (_) => controller.isSaving.value
                        ? const SizedBox(width: 16, height: 16, child: LoadingAnimationWidget())
                        : Text(
                            AppHelper.translate("save_changes_id"),
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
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

  // --- FORM TAMBAH PETUGAS BARU ---
  void _showAddOfficerBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    final inputBg = theme.brightness == Brightness.dark ? const Color(0xFF1A1B22) : const Color(0xFFF9FAFB);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Text(AppHelper.translate("add_new_officer"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 16),

              Text(
                AppHelper.translate("select_teacher_staff"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: () => _showUserSelectionBottomSheet(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: inputBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Obx(
                          () => Text(
                            controller.selectedUser.value?.name ?? AppHelper.translate("search_employee_name"),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: controller.selectedUser.value == null ? FontWeight.normal : FontWeight.w500,
                              color: controller.selectedUser.value == null ? Colors.grey.shade500 : theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      Icon(Remix.search_line, size: 16, color: Colors.grey.shade500),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                AppHelper.translate("guard_post_location"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: TextField(
                  controller: controller.gateController,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate("example_main_gate"),
                    borderRadius: 8,
                    bgColor: inputBg,
                  ).copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                AppHelper.translate("permission_to_scan"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              Obx(
                () => Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _buildCheckboxTile("Siswa", controller.canScanStudent),
                    _buildCheckboxTile("Guru", controller.canScanTeacher),
                    _buildCheckboxTile("Staf", controller.canScanStaff),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                AppHelper.translate("permission_data_management"),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
              ),
              const SizedBox(height: 6),
              Obx(
                () => Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    _buildCheckboxTile(AppHelper.translate("report_recap_access"), controller.canRecapAttendance),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Obx(
                () => SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: DynamicButton(
                    onTap: controller.isSaving.value ? null : () => controller.addOfficer(context),
                    backgroundColor: theme.primaryColor,
                    borderRadius: BorderRadius.circular(8),
                    builder: (_) => controller.isSaving.value
                        ? const SizedBox(width: 16, height: 16, child: LoadingAnimationWidget())
                        : Text(
                            AppHelper.translate("save_officer"),
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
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
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: controller.searchController,
                  onChanged: controller.searchUsers,
                  autofocus: true,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate("search_employee_name"),
                    hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                    prefixIcon: Icon(Remix.search_line, color: Colors.grey.shade500, size: 16),
                    filled: true,
                    fillColor: theme.primaryColor.withOpacity(0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                if (controller.isFetchingUsers.value) return const Center(child: LoadingAnimationWidget());
                if (controller.filteredUsers.isEmpty)
                  return Center(
                    child: Text(AppHelper.translate("no_employee_found"), style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  );

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  physics: const BouncingScrollPhysics(),
                  itemCount: controller.filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = controller.filteredUsers[index];
                    return InkWell(
                      onTap: () {
                        controller.selectedUser.value = user;
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                        child: Row(
                          children: [
                            ImageWidget(
                              width: 36,
                              height: 36,
                              borderRadius: 18,
                              imageUrl: user.image,
                              initial: user.name?.isNotEmpty == true ? user.name!.substring(0, 1).toUpperCase() : '?',
                              bgColor: theme.primaryColor.withOpacity(0.1),
                              initialFontSize: 14,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    (user.role ?? '-').toUpperCase(),
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Remix.arrow_right_s_line, size: 16, color: theme.dividerColor.withOpacity(0.3)),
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
        SizedBox(
          height: 20,
          width: 20,
          child: Checkbox(
            value: state.value,
            activeColor: Theme.of(context).primaryColor,
            side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
            onChanged: (val) => state.value = val ?? false,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
