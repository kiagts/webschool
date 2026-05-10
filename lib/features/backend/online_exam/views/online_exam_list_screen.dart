import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Background scaffold yang soft
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exams List',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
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
          icon: const Icon(EvaIcons.arrowBackOutline),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1), // Border sangat subtle
        ),
      ),
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildBody(isMobile: true),
        desktopBuilder: (context, constraints) => _buildBody(isMobile: false),
      ),
    );
  }

  Widget _buildBody({required bool isMobile}) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: isMobile ? 16 : desktopContentPadding),
          child: Row(
            children: [
              Expanded(child: _searchWidget()),
              const SizedBox(width: 12),
              _addButton(isMobile),
            ],
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.isLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }
            if (controller.displayExams.isEmpty) {
              return _emptyState();
            }
            return SingleChildScrollView(
              padding: EdgeInsets.only(left: isMobile ? 16 : desktopContentPadding, right: isMobile ? 16 : desktopContentPadding, bottom: 40),
              child: _gridList(isMobile),
            );
          }),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.04),
              shape: BoxShape.circle,
            ),
            child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
          ),
          const SizedBox(height: 16),
          Text(
            'No Exams Found',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Theme.of(context).colorScheme.onSurface),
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

  Widget _searchWidget() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)), // Subtle border
        boxShadow: Theme.of(context).brightness == Brightness.light ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 2))] : [],
      ),
      child: TextField(
        controller: _searchTextController,
        onChanged: _onSearchTextChanged,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: 'Search exams...',
          hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13, fontWeight: FontWeight.normal),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          suffixIcon: _searchTextController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  onPressed: () {
                    _searchTextController.clear();
                    controller.searchQuery.value = '';
                    controller.updateDisplayItems();
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _addButton(bool isMobile) {
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: OnlineExamFormScreen(eventId: widget.eventId));
        if (result == true) controller.fetchExams();
      },
      backgroundColor: Theme.of(context).primaryColor,
      builder: (_) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(EvaIcons.plus, color: Colors.white, size: 18),
          if (!isMobile) ...[
            const SizedBox(width: 8),
            const Text(
              'Add Exam',
              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _gridList(bool isMobile) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 1 : 3,
      mainAxisSpacing: 16, // Jarak diperbesar sedikit agar lebih bernapas
      crossAxisSpacing: 16,
      children: controller.displayExams.map((exam) {
        return _buildExamCard(exam);
      }).toList(),
    );
  }

  Widget _buildExamCard(dynamic exam) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(isDark ? 0.2 : 0.08)), // Sangat halus
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Theme.of(context).primaryColor.withOpacity(0.03), // Shadow soft pastel
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Soft Category Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    exam.category.toString().toUpperCase(),
                    style: TextStyle(fontSize: 9, letterSpacing: 0.8, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w800),
                  ),
                ),
                // Flat modern PopupMenu
                Theme(
                  data: Theme.of(context).copyWith(
                    popupMenuTheme: PopupMenuThemeData(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                    ),
                  ),
                  child: PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: Icon(EvaIcons.moreHorizontalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                    onSelected: (val) async {
                      if (val == 'delete') controller.deleteExam(exam.id);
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
                        child: Row(
                          children: [
                            Icon(EvaIcons.edit2Outline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                            const SizedBox(width: 12),
                            const Text('Edit', style: TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.08)),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(EvaIcons.trash2Outline, size: 16, color: Colors.red),
                            SizedBox(width: 12),
                            Text('Delete', style: TextStyle(color: Colors.red, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              exam.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Theme.of(context).colorScheme.onSurface, height: 1.3),
            ),
            if (exam.code != null && exam.code.toString().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Code: ${exam.code}',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
            ],
            const SizedBox(height: 16),
            Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.08)), // Subtle divider
            const SizedBox(height: 16),
            Row(
              children: [
                _buildInfoChip(context, EvaIcons.clockOutline, '${exam.durationMinutes} m'),
                const SizedBox(width: 12),
                _buildInfoChip(context, EvaIcons.inboxOutline, '${exam.assignedClassIds.length} Classes'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(BuildContext context, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
      ],
    );
  }
}
