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
import 'package:skulhub/utils/helpers/app_helper.dart';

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
              Text("${AppHelper.translate('class')}: ${detail.className}", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              const SizedBox(height: 24),

              Text(AppHelper.translate('change_attendance_status'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),

              Wrap(
                spacing: 12,
                runSpacing: 12,
                children:
                    [
                      {'label': AppHelper.translate('present'), 'value': 'present', 'color': Colors.green},
                      {'label': AppHelper.translate('late'), 'value': 'late', 'color': Colors.orange},
                      {'label': AppHelper.translate('early'), 'value': 'early', 'color': Colors.blue},
                      {'label': AppHelper.translate('permission'), 'value': 'permission', 'color': Colors.purple},
                      {'label': AppHelper.translate('sick'), 'value': 'sick', 'color': Colors.amber},
                      {'label': AppHelper.translate('absent'), 'value': 'absent', 'color': Colors.redAccent},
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
                  labelText: AppHelper.translate('additional_notes'),
                  hintText: AppHelper.translate('enter_reason_for_leave'),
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
                  builder: (_) => Text(
                    AppHelper.translate('apply'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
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
              Text(AppHelper.translate('sync_options'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(AppHelper.translate('select_sync_method'), style: const TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 24),

              _buildSyncOptionTile(
                title: AppHelper.translate('soft_sync'),
                subtitle: AppHelper.translate('soft_sync_desc'),
                icon: Remix.refresh_line,
                color: Colors.blue,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(isFinal: false, isHardSync: false);
                },
              ),
              const SizedBox(height: 12),

              _buildSyncOptionTile(
                title: AppHelper.translate('hard_sync'),
                subtitle: AppHelper.translate('hard_sync_desc'),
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
          final clsName = controller.selectedClass.value?.name;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(clsName != null ? "${AppHelper.translate('recap')}: $clsName" : AppHelper.translate('general_recap_ledger'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                    isFinalized ? AppHelper.translate('final') : AppHelper.translate('draft'),
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isFinalized ? Colors.green : Colors.orange),
                  ),
                ),
              ],
            ],
          );
        }),
        elevation: 0,
        centerTitle: true,
        actions: [
          Obx(() {
            final hasData = controller.currentRecap.value != null;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            if (controller.isLoading.value) return const SizedBox.shrink();

            return Row(
              children: [
                if (hasData)
                  IconButton(
                    icon: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 20),
                    tooltip: AppHelper.translate('delete_recap'),
                    onPressed: _showDeleteConfirmationDialog,
                  ),
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 12, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: Colors.orange.shade500,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        builder: (_) => Row(
                          children: [
                            const Icon(Remix.save_3_line, size: 16, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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

      floatingActionButton: Obx(() {
        if (controller.isLoading.value || !isMobile || controller.selectedClass.value == null) return const SizedBox.shrink();
        final isFinalized = controller.currentRecap.value?.isFinalized == true;

        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

        if (isFinalized || isCurrentSessionHoliday) return const SizedBox.shrink();

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: Theme.of(context).primaryColor,
          icon: const Icon(Remix.download_cloud_2_line, color: Colors.white),
          label: Text(
            AppHelper.translate('sync'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                                  ],
                                ),
                              ),
                            ),

                            const Spacer(),

                            Obx(() {
                              final isFinalized = controller.currentRecap.value?.isFinalized == true;
                              final hasData = controller.currentRecap.value != null;
                              final classSelected = controller.selectedClass.value != null;

                              final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                              final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                              if (!classSelected || isCurrentSessionHoliday) return const SizedBox.shrink();

                              return Row(
                                spacing: 8,
                                children: [
                                  if (isFinalized)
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
                                            AppHelper.translate('unfinalize'),
                                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (!isFinalized && hasData)
                                    DynamicButton(
                                      onTap: () => controller.finalizeRecap(),
                                      backgroundColor: Colors.green.shade600,
                                      borderRadius: BorderRadius.circular(12),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      builder: (_) => Row(
                                        children: [
                                          const Icon(Remix.lock_2_line, size: 16, color: Colors.white),
                                          const SizedBox(width: 6),
                                          Text(
                                            AppHelper.translate('finalize'),
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (!isFinalized && !isMobile)
                                    DynamicButton(
                                      onTap: _showSyncOptionsBottomSheet,
                                      backgroundColor: Theme.of(context).primaryColor,
                                      borderRadius: BorderRadius.circular(12),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      builder: (_) => Row(
                                        children: [
                                          Icon(hasData ? Remix.refresh_line : Remix.download_cloud_2_line, size: 16, color: Colors.white),
                                          const SizedBox(width: 6),
                                          Text(
                                            hasData ? AppHelper.translate('sync') : AppHelper.translate('pull_data'),
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 20),

                        Obx(() {
                          if (controller.availableSessions.length > 1) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('session_and_event_schedule'),
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 38,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: controller.availableSessions.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      return Obx(
                                        () {
                                          final session = controller.availableSessions[index];
                                          final isSelected = controller.selectedSessionId.value == session.id;
                                          return GestureDetector(
                                            onTap: () => controller.changeSession(session.id),
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                              decoration: BoxDecoration(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(20)),
                                              child: Text(
                                                session.title,
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.grey.shade600),
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            );
                          }
                          return const SizedBox.shrink();
                        }),

                        if (controller.availableClasses.isNotEmpty) ...[
                          Text(
                            AppHelper.translate('class'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey),
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: controller.availableClasses.map((cls) {
                                final isSelected = controller.selectedClass.value?.id == cls.id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8.0),
                                  child: InkWell(
                                    onTap: () => controller.changeClass(cls),
                                    borderRadius: BorderRadius.circular(20),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.1)),
                                        boxShadow: isSelected ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 3))] : [],
                                      ),
                                      child: Text(
                                        cls.name ?? AppHelper.translate('unknown'),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                          color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        Obx(() {
                          final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                          final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                          if (controller.selectedClass.value != null && !isCurrentSessionHoliday) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatsGrid(),
                                const SizedBox(height: 24),

                                Text(AppHelper.translate('student_list'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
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
                                        _buildFilterBtn(AppHelper.translate('all'), "all"),
                                        _buildFilterBtn(AppHelper.translate('present'), "present"),
                                        _buildFilterBtn(AppHelper.translate('early'), "early"),
                                        _buildFilterBtn(AppHelper.translate('late'), "late"),
                                        _buildFilterBtn(AppHelper.translate('permission'), "permission"),
                                        _buildFilterBtn(AppHelper.translate('sick'), "sick"),
                                        _buildFilterBtn(AppHelper.translate('absent'), "absent"),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                TextField(
                                  onChanged: (val) => controller.searchQuery.value = val,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    hintText: AppHelper.translate('search_student_name'),
                                    prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).disabledColor),
                                    borderRadius: 12,
                                  ),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              ],
                            );
                          }
                          return const SizedBox.shrink();
                        }),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                  sliver: Obx(() {
                    if (controller.isFetchingData.value || controller.isProcessingRecap.value) {
                      return const SliverToBoxAdapter(
                        child: Center(
                          child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
                        ),
                      );
                    }

                    final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
                    final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

                    if (isCurrentSessionHoliday) {
                      return SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.only(top: 20),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50).withOpacity(0.05),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFF4CAF50).withOpacity(0.15)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(EvaIcons.smilingFaceOutline, size: 64, color: Color(0xFF4CAF50)),
                              const SizedBox(height: 16),
                              Text(
                                AppHelper.translate('today_is_free'),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF4CAF50)),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate('no_daily_attendance_for_holiday'),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (controller.selectedClass.value == null) {
                      return SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(60.0),
                            child: Column(
                              children: [
                                Icon(EvaIcons.layersOutline, size: 48, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                                const SizedBox(height: 16),
                                Text(
                                  AppHelper.translate('select_class_filter'),
                                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontSize: 16, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    if (controller.filteredStudentDetails.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(40.0),
                            child: Text(controller.currentRecap.value == null ? AppHelper.translate('pull_data') : AppHelper.translate('data_not_found'), style: TextStyle(color: Theme.of(context).disabledColor)),
                          ),
                        ),
                      );
                    }

                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final entry = controller.filteredStudentDetails[index];
                          return _buildStudentCompactCard(entry.key, entry.value);
                        },
                        childCount: controller.filteredStudentDetails.length,
                      ),
                    );
                  }),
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
            _buildStatBox(width, AppHelper.translate('present'), r?.presentCount ?? 0, Colors.green),
            _buildStatBox(width, AppHelper.translate('early'), r?.earlyCount ?? 0, Colors.blue),
            _buildStatBox(width, AppHelper.translate('late'), r?.lateCount ?? 0, Colors.orange),
            _buildStatBox(width, AppHelper.translate('permission'), r?.permitCount ?? 0, Colors.purple),
            _buildStatBox(width, AppHelper.translate('sick'), r?.sickCount ?? 0, Colors.amber),
            _buildStatBox(width, AppHelper.translate('absent'), r?.absentCount ?? 0, Colors.redAccent),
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

    final classMetadataMap = controller.currentRecap.value?.slotMetadata ?? {};
    final sortedSlots = detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(detail.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        AppHelper.translate(detail.finalStatus).toUpperCase(),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text("${AppHelper.translate('in')}: $inTime • ${AppHelper.translate('out')}: $outTime", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),

                if (detail.notes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Text(
                      "📝 ${AppHelper.translate('note')}: ${detail.notes}",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.purple.shade400),
                    ),
                  ),

                if (sortedSlots.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sortedSlots.map((slotDetail) {
                        Color slotColor = Colors.grey;
                        IconData slotIcon = Icons.access_time_rounded;

                        if (slotDetail.status == 'present') {
                          slotColor = Colors.green;
                          slotIcon = Icons.check_circle_rounded;
                        } else if (slotDetail.status == 'absent') {
                          slotColor = Colors.redAccent;
                          slotIcon = Icons.cancel_rounded;
                        } else if (slotDetail.status == 'permission' || slotDetail.status == 'sick') {
                          slotColor = Colors.amber.shade600;
                          slotIcon = Icons.info_rounded;
                        } else if (slotDetail.status == 'none' || slotDetail.status == 'not_set') {
                          slotColor = Theme.of(context).disabledColor;
                          slotIcon = Icons.help_outline_rounded;
                        }

                        final meta = classMetadataMap[slotDetail.slotNumber.toString()];
                        final subjName = meta?.subjectName ?? '-';

                        return GestureDetector(
                          onTap: () => _showSlotDetailDialog(detail.name, slotDetail, meta, slotColor, slotIcon),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: slotColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: slotColor.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(slotIcon, size: 12, color: slotColor),
                                const SizedBox(width: 4),
                                Text(
                                  subjName,
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: slotColor),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (!isFinalized)
            IconButton(
              icon: Icon(Remix.edit_box_line, size: 20, color: Theme.of(context).primaryColor.withOpacity(0.8)),
              onPressed: () => _showEditStatusBottomSheet(studentId, detail),
            ),
        ],
      ),
    );
  }

  void _showSlotDetailDialog(String studentName, SlotAttendanceDetail slotDetail, ClassSlotMetadata? meta, Color color, IconData icon) {
    String statusText = AppHelper.translate('not_yet_attended');
    if (slotDetail.status == 'present')
      statusText = AppHelper.translate('present');
    else if (slotDetail.status == 'absent')
      statusText = AppHelper.translate('absent_without_reason');
    else if (slotDetail.status == 'permission')
      statusText = AppHelper.translate('permission');
    else if (slotDetail.status == 'sick')
      statusText = AppHelper.translate('sick');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              statusText.toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              "${AppHelper.translate('slot')} ${slotDetail.slotNumber} • ${meta?.timeRange ?? '-'}",
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 24),
            _buildDetailRow(EvaIcons.bookOpenOutline, AppHelper.translate('subject'), meta?.subjectName ?? '-'),
            const SizedBox(height: 12),
            _buildDetailRow(EvaIcons.personOutline, AppHelper.translate('teacher_in_charge'), meta?.teacherName ?? '-'),

            if (slotDetail.notes != null && slotDetail.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Remix.chat_quote_line, size: 14, color: Colors.amber),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate('teacher_note'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.amber),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(slotDetail.notes!, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8))),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),
            DynamicButton(
              onTap: () => Navigator.pop(ctx),
              backgroundColor: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(12),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              builder: (_) => Text(
                AppHelper.translate('close'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).disabledColor),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        constraints: BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Remix.error_warning_line, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text(AppHelper.translate('delete_recap_question'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          AppHelper.translate('delete_recap_desc'),
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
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
            builder: (_) => Text(
              AppHelper.translate('delete_recap'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
