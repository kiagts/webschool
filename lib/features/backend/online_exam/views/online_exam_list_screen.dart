import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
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
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor, // Background putih/card penuh
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exams List',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (widget.eventTitle != null)
              Text(
                widget.eventTitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
          ],
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(EvaIcons.arrowBackOutline, size: 22),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: Theme.of(context).dividerColor.withOpacity(0.04), height: 1),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(child: _searchWidget()),
                const SizedBox(width: 10),
                _addButton(isMobile: true),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
              if (controller.displayExams.isEmpty) return _emptyState();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                physics: const BouncingScrollPhysics(),
                child: _buildCustomTableList(isMobile: true),
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Background abu-abu Scaffold
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exams List',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (widget.eventTitle != null)
              Text(
                widget.eventTitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
          ],
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(EvaIcons.arrowBackOutline, size: 22),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor, // KONTANER UTAMA BERWARNA CARD/PUTIH
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header Area inside the Card
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Manage Exams",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18),
                            ),
                            const SizedBox(height: 4),
                            Obx(
                              () => Text(
                                "Total ${controller.displayExams.length} exams created for this event",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 240, child: _searchWidget()), // DIBATASI 240px
                            const SizedBox(width: 12),
                            _addButton(isMobile: false),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Clean Table Header & List
                  Expanded(
                    child: Obx(() {
                      if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
                      if (controller.displayExams.isEmpty) return _emptyState();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildDesktopTableHeader(),
                          Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(bottom: 100),
                              physics: const BouncingScrollPhysics(),
                              child: _buildCustomTableList(isMobile: false),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.04),
              shape: BoxShape.circle,
            ),
            child: Icon(EvaIcons.inboxOutline, size: 42, color: Theme.of(context).primaryColor.withOpacity(0.5)),
          ),
          const SizedBox(height: 12),
          Text(
            'No Exams Found',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            'Create your first exam to get started',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
        ],
      ),
    );
  }

  // --- MODERN SEARCH WIDGET (Compact & Optimized) ---
  Widget _searchWidget() => SizedBox(
    height: 38, // Sangat compact
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            hintText: 'Search exams...',
            bgColor: Theme.of(context).scaffoldBackgroundColor, // Di dalam card, field pencarian pakai scaffoldBackgroundColor agar sedikit kontras
            borderRadius: 8,
            prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchTextController,
              builder: (context, value, child) {
                return value.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
      borderRadius: BorderRadius.circular(8), // Selaras
      minimumSize: Size(isMobile ? 38 : 100, 45),
      builder: (_) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(EvaIcons.plus, color: Colors.white, size: 16),
          if (!isMobile) ...[
            const SizedBox(width: 6),
            const Text(
              'Add Exam',
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  // --- CUSTOM TABLE LIST ---
  Widget _buildCustomTableList({required bool isMobile}) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: controller.displayExams.length,
      separatorBuilder: (_, __) => isMobile ? const SizedBox(height: 8) : const SizedBox.shrink(),
      itemBuilder: (context, index) {
        final exam = controller.displayExams[index];
        return isMobile ? _buildMobileTableRow(exam) : _buildDesktopTableRow(exam);
      },
    );
  }

  // --- DESKTOP TABLE HEADER ---
  Widget _buildDesktopTableHeader() {
    final style = TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), letterSpacing: 1.0);
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.3), // Sedikit bayangan untuk header
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('EXAM TITLE & CODE', style: style)),
          Expanded(flex: 3, child: Text('CATEGORY & DETAILS', style: style)),
          SizedBox(
            width: 100,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('ACTIONS', style: style),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP TABLE ROW (Clean Flat Row) ---
  Widget _buildDesktopTableRow(dynamic exam) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        // Hanya garis bawah, tanpa border luar/radius
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.04))),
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
                      Icon(EvaIcons.hashOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
                _buildInfoChip(EvaIcons.clockOutline, '${exam.durationMinutes}m'),
                const SizedBox(width: 12),
                _buildInfoChip(EvaIcons.inboxOutline, '${exam.assignedClassIds.length} Classes'),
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
                  icon: EvaIcons.editOutline,
                  color: Colors.orange,
                  onTap: () async {
                    final result = await AppRoutes.pushGlobalScreen(
                      child: OnlineExamFormScreen(eventId: widget.eventId, examId: exam.id),
                    );
                    if (result == true) controller.fetchExams();
                  },
                ),
                const SizedBox(width: 8),
                _buildActionIcon(
                  icon: EvaIcons.trashOutline,
                  color: Colors.redAccent,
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
  Widget _buildMobileTableRow(dynamic exam) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor, // Di mobile, layar putih, maka row pake scaffoldBackgroundColor agar kontras
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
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
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(EvaIcons.hashOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
                  icon: Icon(EvaIcons.moreVerticalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
                          const Icon(EvaIcons.editOutline, size: 16, color: Colors.orange),
                          const SizedBox(width: 10),
                          const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.04)),
                    const PopupMenuItem(
                      value: 'delete',
                      height: 40,
                      child: Row(
                        children: [
                          Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                          SizedBox(width: 10),
                          Text(
                            'Delete',
                            style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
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
                  style: TextStyle(fontSize: 9, letterSpacing: 0.5, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                ),
              ),
              _buildInfoChip(EvaIcons.clockOutline, '${exam.durationMinutes}m'),
              _buildInfoChip(EvaIcons.inboxOutline, '${exam.assignedClassIds.length} Classes'),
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
      title: 'Delete Exam',
      content: 'Are you sure you want to delete this exam?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      onConfirm: () => controller.deleteExam(examId),
    );
  }
}
