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

import '../../../../models/institution_attendance/attendance_special_case_model.dart';
import '../controllers/special_case_list_controller.dart';
import 'special_case_form_screen.dart';

class SpecialCaseListScreen extends StatefulWidget {
  const SpecialCaseListScreen({super.key});

  @override
  State<SpecialCaseListScreen> createState() => _SpecialCaseListScreenState();
}

class _SpecialCaseListScreenState extends State<SpecialCaseListScreen> {
  late SpecialCaseListController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(SpecialCaseListController(context: context));
  }

  @override
  void dispose() {
    Get.delete<SpecialCaseListController>();
    super.dispose();
  }

  void _showClassroomBottomSheet(List<String> classIds) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
          child: Container(
            padding: const EdgeInsets.all(24),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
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
                const Divider(),
                const SizedBox(height: 12),
                if (classIds.isEmpty)
                  Text("Tidak ada kelas spesifik yang dipilih.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)))
                else
                  Expanded(
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 10,
                        children: classIds.map((id) {
                          // Mengambil nama kelas dari map yang ada di controller
                          final className = controller.classMap[id] ?? 'Kelas $id';
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                            ),
                            child: Text(
                              className,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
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
        title: const Text("Special Cases & Holidays", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(child: const SpecialCaseFormScreen());
                  if (result == true) {
                    controller.fetchData();
                  }
                },
                backgroundColor: Colors.orange,
                borderRadius: BorderRadius.circular(8),
                builder: (isHovered) => const Row(
                  children: [
                    Icon(EvaIcons.plus, color: Colors.white, size: 18),
                    SizedBox(width: 4),
                    Text(
                      "Add Case",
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
                  final result = await AppRoutes.pushGlobalScreen(child: const SpecialCaseFormScreen());
                  if (result == true) {
                    controller.fetchData();
                  }
                },
                backgroundColor: Colors.orange,
                elevation: 4,
                shape: const StadiumBorder(),
                icon: const Icon(EvaIcons.plus, color: Colors.white, size: 18),
                label: const Text(
                  "Tambah Case",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.items.isEmpty) return const Center(child: Text("No special cases found."));

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 80),
          itemCount: controller.items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = controller.items[index];
            return _buildCaseCard(item);
          },
        );
      }),
    );
  }

  Widget _buildCaseCard(AttendanceSpecialCaseModel item) {
    final dateStr = item.date != null ? DateFormat('EEE, dd MMM yyyy').format(item.date!.toDate()) : 'Multiple Dates / Global';
    final isClassroom = item.participantType == 'classroom';
    final classCount = item.participantIds?.length ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(item.type == 'holiday' ? EvaIcons.calendarOutline : EvaIcons.clockOutline, color: Colors.orange),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title ?? 'Untitled Case', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  dateStr,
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
                      child: Text("Type: ${item.type}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    ),

                    // --- LOGIKA SCOPE KELAS ---
                    if (isClassroom)
                      Material(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          onTap: () => _showClassroomBottomSheet(item.participantIds ?? []),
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
                        child: Text("Scope: ${item.participantType}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // --- POPUP MENU BUTTON ---
          PopupMenuButton<String>(
            icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 4,
            offset: const Offset(0, 40),
            onSelected: (value) async {
              if (value == 'edit') {
                final result = await AppRoutes.pushGlobalScreen(
                  child: SpecialCaseFormScreen(existingCase: item),
                );
                if (result == true) {
                  controller.fetchData();
                }
              } else if (value == 'delete') {
                AppDialog.show(
                  context: context,
                  title: 'Delete Case',
                  content: 'Are you sure you want to delete this special case?',
                  confirmText: 'Delete',
                  cancelText: 'Cancel',
                  onConfirm: () => controller.deleteCase(item.id),
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'edit',
                child: Row(
                  children: [
                    const Icon(EvaIcons.editOutline, size: 18, color: Colors.blue),
                    const SizedBox(width: 12),
                    const Text('Edit', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    const Icon(EvaIcons.trashOutline, size: 18, color: Colors.redAccent),
                    const SizedBox(width: 12),
                    const Text(
                      'Delete',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.redAccent),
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
