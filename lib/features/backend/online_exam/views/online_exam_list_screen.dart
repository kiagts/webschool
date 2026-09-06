import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/online_exam_list_controller.dart';
import 'online_exam_form_screen.dart';

class OnlineExamListScreen extends StatefulWidget {
  final String eventId;
  final String? eventTitle;

  const OnlineExamListScreen({super.key, required this.eventId, this.eventTitle});

  @override
  State<OnlineExamListScreen> createState() => _OnlineExamListScreenState();
}

class _OnlineExamListScreenState extends State<OnlineExamListScreen> {
  late OnlineExamListController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamListController(context: context, eventId: widget.eventId),
      tag: 'exam_list_${widget.eventId}',
    );
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<OnlineExamListController>(tag: 'exam_list_${widget.eventId}');
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isMobile: true),
      desktopBuilder: (context, constraints) => _buildLayout(isMobile: false),
    );
  }

  // --- UNIFIED LAYOUT ---
  Widget _buildLayout({required bool isMobile}) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              AppHelper.translate("exams_list"),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
            ),
            if (widget.eventTitle != null) ...[
              const SizedBox(height: 2),
              Text(
                widget.eventTitle!,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textSub.withOpacity(0.8)),
              ),
            ],
          ],
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 22),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200), // Max Width Wrapper 1200
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
              boxShadow: [
                if (!isMobile && !isDark) BoxShadow(color: primaryColor.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(isMobile ? 16 : 24),
                          child: isMobile
                              ? Column(
                                  children: [
                                    _searchWidget(isDark, borderColor),
                                    const SizedBox(height: 12),
                                    SizedBox(width: double.infinity, child: _addButton(isMobile: true)),
                                  ],
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppHelper.translate("manage_exams"),
                                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: textMain),
                                        ),
                                        const SizedBox(height: 4),
                                        Obx(
                                          () => Text(
                                            "Total ${controller.displayExams.length} exams created for this event",
                                            style: TextStyle(color: textSub, fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        SizedBox(width: 240, child: _searchWidget(isDark, borderColor)),
                                        const SizedBox(width: 12),
                                        _addButton(isMobile: false),
                                      ],
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Divider(height: 1, thickness: 1, color: borderColor),
                      ),
                      SliverToBoxAdapter(
                        child: Obx(() {
                          if (controller.displayExams.isEmpty && !controller.isLoading.value) {
                            return _emptyState(textMain, textSub);
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMobile && controller.displayExams.isNotEmpty) _buildDesktopTableHeader(textSub, borderColor),
                              Padding(
                                padding: EdgeInsets.fromLTRB(isMobile ? 16 : 0, isMobile ? 16 : 0, isMobile ? 16 : 0, 100),
                                child: _buildCustomTableList(isMobile: isMobile, isDark: isDark, borderColor: borderColor),
                              ),
                            ],
                          );
                        }),
                      ),
                    ],
                  ),

                  // Loading Overlay
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(Color textMain, Color textSub) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 80),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(Remix.inbox_line, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.4)),
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate("no_exams_found"),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textMain),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate("create_first_exam_to_start"),
            style: TextStyle(fontSize: 12, color: textSub),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  // --- MODERN SEARCH WIDGET ---
  Widget _searchWidget(bool isDark, Color borderColor) => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            hintText: 'Search exams...',
            bgColor: isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
            borderRadius: 8,
            prefixIcon: Icon(Remix.search_line, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchTextController,
              builder: (context, value, child) {
                return value.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Remix.close_circle_fill, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        onPressed: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                      )
                    : const SizedBox.shrink();
              },
            ),
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
    ),
  );

  // --- COMPACT ADD BUTTON ---
  Widget _addButton({required bool isMobile}) {
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: OnlineExamFormScreen(eventId: widget.eventId));
        if (result == true) controller.fetchExams();
      },
      backgroundColor: Theme.of(context).primaryColor,
      hoverColor: Theme.of(context).primaryColor.withOpacity(0.85),
      borderRadius: BorderRadius.circular(8),
      minimumSize: Size(isMobile ? double.infinity : 100, 40),
      builder: (_) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Remix.add_line, color: Colors.white, size: 16),
          if (!isMobile) ...[
            const SizedBox(width: 6),
            Text(
              AppHelper.translate("add_exam"),
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  // --- CUSTOM TABLE LIST ---
  Widget _buildCustomTableList({required bool isMobile, required bool isDark, required Color borderColor}) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: controller.displayExams.length,
      separatorBuilder: (_, __) => isMobile ? const SizedBox(height: 12) : const SizedBox.shrink(),
      itemBuilder: (context, index) {
        final exam = controller.displayExams[index];
        return isMobile ? _buildMobileTableRow(exam, isDark, borderColor) : _buildDesktopTableRow(exam, borderColor);
      },
    );
  }

  // --- DESKTOP TABLE HEADER ---
  Widget _buildDesktopTableHeader(Color textSub, Color borderColor) {
    final style = TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: textSub.withOpacity(0.6), letterSpacing: 1.2);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.3),
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(AppHelper.translate("exam_title_code"), style: style)),
          Expanded(flex: 3, child: Text(AppHelper.translate("category_details"), style: style)),
          SizedBox(
            width: 100,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(AppHelper.translate("actions_label"), style: style),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP TABLE ROW (Clean Flat Row) ---
  Widget _buildDesktopTableRow(dynamic exam, Color borderColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          // COL 1: Title & Code
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exam.title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (exam.code != null && exam.code.toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Remix.hashtag, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                      const SizedBox(width: 4),
                      Text(
                        exam.code,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // COL 2: Category & Specs
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    exam.category.toString().toUpperCase(),
                    style: TextStyle(fontSize: 9, letterSpacing: 0.5, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                _buildInfoChip(Remix.time_line, '${exam.durationMinutes}m'),
                const SizedBox(width: 12),
                _buildInfoChip(Remix.layout_masonry_line, '${exam.assignedClassIds.length} Classes'),
              ],
            ),
          ),

          // COL 3: Actions
          SizedBox(
            width: 100,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionIcon(
                  icon: Remix.edit_2_line,
                  color: const Color(0xFFF6C23E),
                  onTap: () async {
                    final result = await AppRoutes.pushGlobalScreen(
                      child: OnlineExamFormScreen(eventId: widget.eventId, examId: exam.id),
                    );
                    if (result == true) controller.fetchExams();
                  },
                ),
                const SizedBox(width: 8),
                _buildActionIcon(
                  icon: Remix.delete_bin_line,
                  color: const Color(0xFFE56A63),
                  onTap: () => _confirmDelete(exam.id),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- MOBILE TABLE ROW (Card Version) ---
  Widget _buildMobileTableRow(dynamic exam, bool isDark, Color borderColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam.title,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, height: 1.3),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (exam.code != null && exam.code.toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Remix.hashtag, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                          const SizedBox(width: 4),
                          Text(
                            exam.code,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Theme(
                data: Theme.of(context).copyWith(
                  popupMenuTheme: PopupMenuThemeData(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 4,
                  ),
                ),
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(Remix.more_2_fill, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                  offset: const Offset(0, 30),
                  onSelected: (val) async {
                    if (val == 'delete') _confirmDelete(exam.id);
                    if (val == 'edit') {
                      final result = await AppRoutes.pushGlobalScreen(
                        child: OnlineExamFormScreen(eventId: widget.eventId, examId: exam.id),
                      );
                      if (result == true) controller.fetchExams();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      height: 40,
                      child: Row(
                        children: [
                          const Icon(Remix.edit_2_line, size: 16, color: Color(0xFFF6C23E)),
                          const SizedBox(width: 10),
                          Text(AppHelper.translate("edit"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    PopupMenuDivider(height: 1, color: borderColor),
                    PopupMenuItem(
                      value: 'delete',
                      height: 40,
                      child: Row(
                        children: [
                          Icon(Remix.delete_bin_line, size: 16, color: Color(0xFFE56A63)),
                          SizedBox(width: 10),
                          Text(
                            AppHelper.translate("delete_label"),
                            style: TextStyle(color: Color(0xFFE56A63), fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  exam.category.toString().toUpperCase(),
                  style: TextStyle(fontSize: 9, letterSpacing: 0.5, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w700),
                ),
              ),
              _buildInfoChip(Remix.time_line, '${exam.durationMinutes}m'),
              _buildInfoChip(Remix.layout_masonry_line, '${exam.assignedClassIds.length} Classes'),
            ],
          ),
        ],
      ),
    );
  }

  // --- HELPERS ---
  Widget _buildInfoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
        ),
      ],
    );
  }

  Widget _buildActionIcon({required IconData icon, required Color color, required VoidCallback onTap}) {
    return Material(
      color: color.withOpacity(0.06),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        hoverColor: color.withOpacity(0.12),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }

  void _confirmDelete(String examId) {
    AppDialog.show(
      context: context,
      title: AppHelper.translate("delete_exam"),
      content: AppHelper.translate("confirm_delete_exam"),
      confirmText: 'Delete',
      cancelText: 'Cancel',
      onConfirm: () => controller.deleteExam(examId),
    );
  }
}
