import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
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
        final nameA = controller.classMap[a] ?? 'Kelas $a';
        final nameB = controller.classMap[b] ?? 'Kelas $b';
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
                    const Text("Daftar Kelas Target", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(EvaIcons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1, thickness: 1),
                const SizedBox(height: 12),

                if (sortedClassIds.isEmpty)
                  Text("Tidak ada kelas spesifik yang dipilih.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)))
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
                        final className = controller.classMap[id] ?? 'Kelas $id';

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(EvaIcons.bookOpenOutline, size: 18, color: Theme.of(context).primaryColor),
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
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Event Attendance", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(child: const CustomAttendanceFormScreen());
                  if (result == true) controller.fetchEvents();
                },
                backgroundColor: Colors.blue,
                borderRadius: BorderRadius.circular(8),
                builder: (isHovered) => const Row(
                  children: [
                    Icon(EvaIcons.plus, color: Colors.white, size: 18),
                    SizedBox(width: 4),
                    Text(
                      "Tambah Acara",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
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
                backgroundColor: Colors.blue,
                elevation: 4,
                shape: const StadiumBorder(),
                icon: const Icon(EvaIcons.plus, color: Colors.white, size: 18),
                label: const Text(
                  "Tambah Acara",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.items.isEmpty) return const Center(child: Text("Belum ada acara khusus yang dibuat."));

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 80),
          itemCount: controller.items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            return _buildEventCard(controller.items[index]);
          },
        );
      }),
    );
  }

  Widget _buildEventCard(CustomAttendanceSessionModel event) {
    String formattedDate = DateFormat('EEE, dd MMM yyyy').format(event.date.toDate());
    final isSelectedGroups = event.targetParticipants == 'selected_groups';
    final classCount = event.targetGroupIds?.length ?? 0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(EvaIcons.star, color: Colors.blue, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(event.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                    if (event.isClosed)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: const Text(
                          "TUTUP",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formattedDate,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text("Mulai: ${event.startTime}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    ),

                    if (isSelectedGroups)
                      Material(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          onTap: () => _showClassroomBottomSheet(event.targetGroupIds ?? []),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Scope: $classCount Kelas",
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue),
                                ),
                                const SizedBox(width: 4),
                                const Icon(EvaIcons.externalLinkOutline, size: 12, color: Colors.blue),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Text("Scope: ${event.targetParticipants}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // --- POPUP MENU ---
          PopupMenuButton<String>(
            icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 4,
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
                  title: "Hapus Acara",
                  content: "Apakah Anda yakin ingin menghapus sesi absensi acara ini?",
                  confirmText: "Hapus",
                  onConfirm: () => controller.deleteEvent(event.id),
                );
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'view',
                child: Row(
                  children: [
                    Icon(EvaIcons.eyeOutline, size: 18),
                    SizedBox(width: 12),
                    Text("Lihat Records", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(EvaIcons.editOutline, size: 18, color: Colors.blue),
                    SizedBox(width: 12),
                    Text("Edit", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(EvaIcons.trashOutline, size: 18, color: Colors.redAccent),
                    SizedBox(width: 12),
                    Text(
                      "Hapus",
                      style: TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600),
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
