import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../../../../models/institution_attendance/custom_attendance_session_model.dart';
import '../controllers/custom_attendance_controller.dart';
import 'custom_attendance_form_screen.dart';

class CustomAttendanceListScreen extends StatefulWidget {
  const CustomAttendanceListScreen({super.key});

  @override
  State<CustomAttendanceListScreen> createState() => _CustomAttendanceListScreenState();
}

class _CustomAttendanceListScreenState extends State<CustomAttendanceListScreen> {
  late CustomAttendanceController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(CustomAttendanceController(context: context));
  }

  @override
  void dispose() {
    Get.delete<CustomAttendanceController>();
    super.dispose();
  }

  void _showClassroomBottomSheet(List<String> classIds) {
    final sortedClassIds = List<String>.from(classIds)
      ..sort((a, b) {
        final nameA = controller.classMap[a] ?? '${AppHelper.translate("class_prefix")} $a';
        final nameB = controller.classMap[b] ?? '${AppHelper.translate("class_prefix")} $b';
        return nameA.compareTo(nameB);
      });

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
          child: Container(
            padding: const EdgeInsets.all(24),
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(AppHelper.translate("target_class_list"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Remix.close_line),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1, thickness: 1),
                const SizedBox(height: 12),

                if (sortedClassIds.isEmpty)
                  Text(AppHelper.translate("no_specific_class_selected"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)))
                else
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: sortedClassIds.length,
                      separatorBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1, thickness: 1),
                      ),
                      itemBuilder: (context, index) {
                        final id = sortedClassIds[index];
                        final className = controller.classMap[id] ?? '${AppHelper.translate("class_prefix")} $id';

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Remix.book_open_line, size: 16, color: Theme.of(context).primaryColor),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  className,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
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

    // Soft color khusus layar ini
    const Color softAccent = Color(0xFFA17AF2);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppHelper.translate("event_attendance_caps"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(child: const CustomAttendanceFormScreen());
                  if (result == true) controller.fetchEvents();
                },
                backgroundColor: softAccent,
                borderRadius: BorderRadius.circular(8),
                builder: (isHovered) => Row(
                  children: [
                    const Icon(Remix.add_line, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("add_event"),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !isDesktop
          ? SizedBox(
              height: 44,
              child: FloatingActionButton.extended(
                onPressed: () async {
                  final result = await AppRoutes.pushGlobalScreen(child: const CustomAttendanceFormScreen());
                  if (result == true) controller.fetchEvents();
                },
                backgroundColor: softAccent,
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                icon: const Icon(Remix.add_line, color: Colors.white, size: 18),
                label: Text(
                  AppHelper.translate("add_event"),
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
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
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: softAccent.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());
                if (controller.items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Remix.file_list_3_line, size: 40, color: textSub.withOpacity(0.3)),
                        const SizedBox(height: 12),
                        Text(AppHelper.translate("no_special_event_created"), style: TextStyle(fontSize: 12, color: textSub)),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: 100),
                  itemCount: controller.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _buildEventCard(controller.items[index], isDark, cardBg, textMain, textSub, borderColor);
                  },
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEventCard(CustomAttendanceSessionModel event, bool isDark, Color cardBg, Color textMain, Color textSub, Color borderColor) {
    String formattedDate = DateFormat('EEE, dd MMM yyyy').format(event.date.toDate());
    final isSelectedGroups = event.targetParticipants == 'selected_groups';
    final classCount = event.targetGroupIds?.length ?? 0;
    final inputBg = isDark ? const Color(0xFF1A1B22) : const Color(0xFFF9FAFB);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: inputBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFA17AF2).withOpacity(0.12), shape: BoxShape.circle),
            child: const Icon(Remix.star_line, color: Color(0xFFA17AF2), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.title,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: textMain),
                      ),
                    ),
                    if (event.isClosed)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          AppHelper.translate("close_caps"),
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formattedDate,
                  style: const TextStyle(fontSize: 12, color: Color(0xFFA17AF2), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.time_line, size: 12, color: textSub),
                          const SizedBox(width: 4),
                          Text(
                            event.startTime ?? '-',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: textSub),
                          ),
                        ],
                      ),
                    ),
                    if (isSelectedGroups)
                      Material(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          onTap: () => _showClassroomBottomSheet(event.targetGroupIds ?? []),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "${AppHelper.translate("scope_label")}: $classCount ${AppHelper.translate("classes_label")}",
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Remix.external_link_line, size: 12, color: Colors.blue),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          "${AppHelper.translate("scope_label")}: ${event.targetParticipants}",
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: textSub),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // --- POPUP MENU ---
          PopupMenuButton<String>(
            icon: Icon(Remix.more_2_line, color: textSub.withOpacity(0.6)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 4,
            color: cardBg,
            offset: const Offset(0, 40),
            onSelected: (val) async {
              if (val == 'view') {
                // TODO: Arahkan ke Attendance Record
              } else if (val == 'edit') {
                final result = await AppRoutes.pushGlobalScreen(child: CustomAttendanceFormScreen(existingSession: event));
                if (result == true) controller.fetchEvents();
              } else if (val == 'delete') {
                AppDialog.show(
                  context: context,
                  title: AppHelper.translate("delete_event_title"),
                  content: AppHelper.translate("confirm_delete_event_attendance"),
                  confirmText: AppHelper.translate("delete_id"),
                  onConfirm: () => controller.deleteEvent(event.id),
                );
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'view',
                child: Row(
                  children: [
                    Icon(Remix.eye_line, size: 16),
                    SizedBox(width: 12),
                    Text(AppHelper.translate("view_records"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Remix.edit_line, size: 16, color: Colors.blue),
                    SizedBox(width: 12),
                    Text(AppHelper.translate("edit"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Remix.delete_bin_line, size: 16, color: Colors.redAccent),
                    SizedBox(width: 12),
                    Text(
                      AppHelper.translate("delete_id"),
                      style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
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
}
