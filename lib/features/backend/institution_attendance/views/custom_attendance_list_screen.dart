import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

// Import target screens
import '../controllers/custom_attendance_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isDesktop: false),
      desktopBuilder: (context, constraints) => _buildLayout(isDesktop: true),
    );
  }

  Widget _buildLayout({required bool isDesktop}) {
    return Scaffold(
      backgroundColor: isDesktop ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Event Attendance", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: isDesktop ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
            child: DynamicButton(
              onTap: () {
                // TODO: AppRoutes.pushGlobalScreen(child: const CustomAttendanceFormScreen());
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
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isDesktop ? 1200 : double.infinity),
          child: _buildMainContent(isDesktop),
        ),
      ),
    );
  }

  Widget _buildMainContent(bool isDesktop) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(EvaIcons.starOutline, size: 48, color: Theme.of(context).dividerColor),
              const SizedBox(height: 16),
              const Text("Belum ada acara khusus yang dibuat."),
            ],
          ),
        );
      }

      return ListView.separated(
        padding: const EdgeInsets.all(kSpacing),
        itemCount: controller.items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final event = controller.items[index];
          return _buildEventCard(event);
        },
      );
    });
  }

  Widget _buildEventCard(dynamic event) {
    String formattedDate = DateFormat('EEEE, dd MMMM yyyy').format(event.date.toDate());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          // Icon Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(EvaIcons.star, color: Colors.blue, size: 24),
          ),
          const SizedBox(width: 16),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Text(
                  formattedDate,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _badge("Mulai: ${event.startTime}"),
                    const SizedBox(width: 8),
                    _badge("Peserta: ${event.targetParticipants}"),
                  ],
                ),
              ],
            ),
          ),
          // Actions
          PopupMenuButton<String>(
            icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (val) {
              if (val == 'view') {
                // AppRoutes.pushGlobalScreen(
                //   child: AttendanceRecordListScreen(
                //     id: event.id,
                //     title: event.title,
                //     isEvent: true,
                //   ),
                // );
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
              const PopupMenuItem(value: 'view', child: Text("Lihat Records")),
              const PopupMenuItem(
                value: 'delete',
                child: Text("Hapus", style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}
