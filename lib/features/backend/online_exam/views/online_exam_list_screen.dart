import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/online_exam_list_controller.dart';
import 'online_exam_form_screen.dart';
// import 'online_exam_form_screen.dart'; // Import your Exam Form screen here

class OnlineExamListScreen extends StatefulWidget {
  final String eventId;
  final String? eventTitle; // Optional: to display in AppBar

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
    // Use tag to allow multiple instances (if user opens multiple events)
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
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exams List',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (widget.eventTitle != null)
              Text(
                widget.eventTitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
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
          padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: isMobile ? kSpacing : desktopContentPadding),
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
              padding: EdgeInsets.symmetric(horizontal: isMobile ? kSpacing : desktopContentPadding, vertical: kSpacing),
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
          Icon(EvaIcons.fileTextOutline, size: 48, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
          const SizedBox(height: 12),
          Text(
            'No exams created yet',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchWidget() {
    return TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: InputDecoration(
        hintText: 'Search exams...',
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.only(top: 4),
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
    );
  }

  Widget _addButton(bool isMobile) {
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: OnlineExamFormScreen(eventId: widget.eventId));
        if (result == true) controller.fetchExams();
      },
      builder: (_) => Row(
        children: [
          const Icon(EvaIcons.plus, color: Colors.white, size: 18),
          if (!isMobile) ...[
            const SizedBox(width: 8),
            const Text(
              'Add Exam',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }

  Widget _gridList(bool isMobile) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 1 : 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: controller.displayExams.map((exam) {
        return _buildExamCard(exam);
      }).toList(),
    );
  }

  Widget _buildExamCard(exam) {
    // Note: Using 'dynamic' for exam in loop for brevity, but it is OnlineExamModel
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    exam.category,
                    style: const TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.bold),
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.more_horiz, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              exam.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            if (exam.code != null)
              Text(
                'Code: ${exam.code}',
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
            const SizedBox(height: 12),
            Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                const SizedBox(width: 4),
                Text(
                  '${exam.durationMinutes} mins',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                ),
                const Spacer(),
                Icon(EvaIcons.peopleOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                const SizedBox(width: 4),
                Text(
                  '${exam.assignedClassIds.length} Classes',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
