import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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
                                child: Text(className, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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

    const Color softAccent = Color(0xFFF9AC53);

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
          AppHelper.translate("special_cases_caps"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(child: const SpecialCaseFormScreen());
                  if (result == true) controller.fetchData();
                },
                backgroundColor: softAccent,
                borderRadius: BorderRadius.circular(8),
                builder: (isHovered) => Row(
                  children: [
                    const Icon(Remix.add_line, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("add_case"),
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
                  final result = await AppRoutes.pushGlobalScreen(child: const SpecialCaseFormScreen());
                  if (result == true) controller.fetchData();
                },
                backgroundColor: softAccent,
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                icon: const Icon(Remix.add_line, color: Colors.white, size: 18),
                label: Text(
                  AppHelper.translate("add_case"),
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
                if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
                if (controller.items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Remix.calendar_event_line, size: 40, color: textSub.withOpacity(0.3)),
                        const SizedBox(height: 12),
                        Text(AppHelper.translate("no_special_case_found"), style: TextStyle(fontSize: 12, color: textSub)),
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
                    return _buildCaseCard(controller.items[index], isDark, cardBg, textMain, textSub, borderColor);
                  },
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCaseCard(AttendanceSpecialCaseModel item, bool isDark, Color cardBg, Color textMain, Color textSub, Color borderColor) {
    final dateStr = item.date != null ? DateFormat('EEE, dd MMM yyyy').format(item.date!.toDate()) : AppHelper.translate("multiple_dates_global");
    final isClassroom = item.participantType == 'classroom';
    final classCount = item.participantIds?.length ?? 0;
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
            decoration: BoxDecoration(color: const Color(0xFFF9AC53).withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(item.type == 'holiday' ? Remix.calendar_event_line : Remix.time_line, color: const Color(0xFFF9AC53), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title ?? AppHelper.translate("untitled_case"),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: textMain),
                ),
                const SizedBox(height: 4),
                Text(
                  dateStr,
                  style: const TextStyle(fontSize: 12, color: Color(0xFFF9AC53), fontWeight: FontWeight.w600),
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
                          Icon(Remix.bookmark_3_line, size: 12, color: textSub),
                          const SizedBox(width: 4),
                          Text(
                            item.type ?? '-',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: textSub),
                          ),
                        ],
                      ),
                    ),
                    if (isClassroom)
                      Material(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          onTap: () => _showClassroomBottomSheet(item.participantIds ?? []),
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
                          "${AppHelper.translate("scope_label")}: ${item.participantType}",
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: textSub),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          PopupMenuButton<String>(
            icon: Icon(Remix.more_2_line, size: 20, color: textSub.withOpacity(0.6)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 4,
            color: cardBg,
            offset: const Offset(0, 40),
            onSelected: (value) async {
              if (value == 'edit') {
                final result = await AppRoutes.pushGlobalScreen(child: SpecialCaseFormScreen(existingCase: item));
                if (result == true) controller.fetchData();
              } else if (value == 'delete') {
                AppDialog.show(
                  context: context,
                  title: AppHelper.translate("delete_case_title"),
                  content: AppHelper.translate("confirm_delete_special_case"),
                  confirmText: AppHelper.translate("delete_id"),
                  cancelText: AppHelper.translate("cancel"),
                  onConfirm: () => controller.deleteCase(item.id),
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Remix.edit_line, size: 16, color: Colors.blue),
                    SizedBox(width: 12),
                    Text(AppHelper.translate("edit"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Remix.delete_bin_line, size: 16, color: Colors.redAccent),
                    SizedBox(width: 12),
                    Text(
                      AppHelper.translate("delete_id"),
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.redAccent),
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
