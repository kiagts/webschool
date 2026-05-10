import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/online_exam_event_list_controller.dart';
import 'online_exam_event_form_screen.dart';
import 'online_exam_list_screen.dart';

class OnlineExamEventListScreen extends StatefulWidget {
  const OnlineExamEventListScreen({super.key});

  @override
  State<OnlineExamEventListScreen> createState() => _OnlineExamEventListScreenState();
}

class _OnlineExamEventListScreenState extends State<OnlineExamEventListScreen> {
  late OnlineExamEventListController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OnlineExamEventListController>(tag: 'exam_list')) {
      controller = Get.find<OnlineExamEventListController>(tag: 'exam_list');
    } else {
      controller = Get.put(OnlineExamEventListController(context: context), tag: 'exam_list');
    }
    _searchTextController = TextEditingController();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<OnlineExamEventListController>(tag: 'exam_list')) {
        Get.delete<OnlineExamEventListController>(tag: 'exam_list', force: true);
      }
    });
    super.dispose();
  }

  // --- Design Helpers ---
  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PUBLISHED':
        return const Color(0xFF4CAF50); // Material Green
      case 'DRAFT':
        return const Color(0xFF9E9E9E); // Material Grey
      case 'ARCHIVED':
        return const Color(0xFFFF9800); // Material Orange
      case 'ONGOING':
        return const Color(0xFF2196F3); // Material Blue
      default:
        return const Color(0xFF9C27B0); // Material Purple
    }
  }

  Color _getTypeColor(String type) {
    if (type.toUpperCase().contains('MID')) return const Color(0xFF3F51B5); // Indigo
    if (type.toUpperCase().contains('FINAL')) return const Color(0xFFE91E63); // Pink
    return const Color(0xFF009688); // Teal
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Background diperhalus
      body: Column(
        children: [
          MobileAppbar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(child: searchWidget()),
                const SizedBox(width: 12),
                topMenu(isMobile: true),
              ],
            ),
          ),
          Expanded(
            child: Obx(() => contentWidget()),
          ),
        ],
      ),
    );
  }

  Widget desktopBuilder() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          DesktopAppBar(),
          const SizedBox(height: 20),
          Expanded(
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: desktopContentPadding),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)), // Subtle border
                boxShadow: Theme.of(context).brightness == Brightness.light ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, -4))] : [],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Exam Events",
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          Row(
                            children: [
                              SizedBox(width: 280, child: searchWidget()),
                              const SizedBox(width: 16),
                              topMenu(),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 40, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.08)), // Sangat halus
                    Expanded(
                      child: Obx(() => contentWidget()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget contentWidget() {
    if (controller.isLoading.value) {
      return const Center(child: LoadingAnimationWidget());
    }
    if (controller.displayItems.isEmpty) {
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
              child: Icon(EvaIcons.calendarOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              'No Exam Events',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              'Click add new to create an event.',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 40),
      child: listItems(),
    );
  }

  Widget searchWidget() => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      boxShadow: Theme.of(context).brightness == Brightness.light ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 2))] : [],
    ),
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: AppHelper.translate('search_here').toSentenceCase(),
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
                  _debounceTimer?.cancel();
                  controller.refreshData();
                },
              )
            : null,
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: const OnlineExamEventFormScreen());
        if (result != null) await controller.refreshData();
      },
      backgroundColor: Theme.of(context).primaryColor,
      builder: (isHovered) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(EvaIcons.plus, color: Colors.white, size: 18),
            if (!isMobile) ...[
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('add_new').toTitleCase(),
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget listItems() => Column(
    children: [
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context)
            ? 1
            : ResponsiveBuilder.isTablet(context)
            ? 2
            : 3,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final event = controller.displayItems[index];
            final dateFormat = DateFormat('dd MMM yyyy');
            final statusColor = _getStatusColor(event.status);
            final typeColor = _getTypeColor(event.type);
            final isDark = Theme.of(context).brightness == Brightness.dark;

            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(isDark ? 0.2 : 0.08)), // Subtle border
                boxShadow: isDark
                    ? []
                    : [
                        BoxShadow(
                          color: Theme.of(context).primaryColor.withOpacity(0.03), // Soft shadow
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
                    // Row 1: Badges & Menu
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: typeColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            event.type.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w800,
                              color: typeColor,
                            ),
                          ),
                        ),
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
                            onSelected: (value) async {
                              if (value == 'edit') {
                                AppRoutes.pushGlobalScreen(child: OnlineExamEventFormScreen(eventId: event.id));
                              } else if (value == 'exams') {
                                AppRoutes.pushGlobalScreen(
                                  child: OnlineExamListScreen(eventId: event.id, eventTitle: event.title),
                                );
                              } else if (value == 'delete') {
                                await controller.deleteEvent(event.id, context);
                              }
                            },
                            itemBuilder: (BuildContext context) => [
                              _buildPopupItem(EvaIcons.layersOutline, 'view_exams', Theme.of(context).colorScheme.onSurface),
                              _buildPopupItem(EvaIcons.edit2Outline, 'edit', Theme.of(context).colorScheme.onSurface),
                              PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.08)),
                              _buildPopupItem(EvaIcons.trash2Outline, 'delete', Colors.red),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 2: Title
                    Text(
                      event.title,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),

                    // Row 3: Subtitle (Year/Sem)
                    Text(
                      '${event.academicYear} • Sem ${event.semester}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                      ),
                    ),

                    // Divider
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: Theme.of(context).dividerColor.withOpacity(0.08), // Sangat halus
                      ),
                    ),

                    // Row 4: Footer (Date & Status)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(EvaIcons.calendarOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                            const SizedBox(width: 6),
                            Text(
                              '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            event.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 24),
      if (controller.hasMorePages.value)
        Center(
          child: TextButton(
            onPressed: () {
              SchedulerBinding.instance.addPostFrameCallback((_) {
                controller.loadMore();
              });
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              backgroundColor: Theme.of(context).primaryColor.withOpacity(0.05),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.isLoading.value) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).primaryColor)) else Icon(EvaIcons.arrowDownOutline, size: 16, color: Theme.of(context).primaryColor),
                const SizedBox(width: 8),
                Text(
                  controller.isLoading.value ? 'Loading...' : 'Load More',
                  style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      const SafeArea(top: false, child: SizedBox(height: 10)),
    ],
  );

  PopupMenuItem<String> _buildPopupItem(IconData icon, String labelKey, Color iconColor) {
    return PopupMenuItem<String>(
      value: labelKey == 'view_exams' ? 'exams' : labelKey,
      height: 40,
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor.withOpacity(0.7)),
          const SizedBox(width: 12),
          Text(
            AppHelper.translate(labelKey).toTitleCase(),
            style: TextStyle(fontSize: 13, color: iconColor == Colors.red ? Colors.red : null),
          ),
        ],
      ),
    );
  }
}
