import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          MobileAppbar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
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
          const SizedBox(height: kSpacing),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: kSpacing),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).shadowColor.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Exam Events",
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                          Row(
                            children: [
                              SizedBox(width: 260, child: searchWidget()),
                              const SizedBox(width: 16),
                              topMenu(),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 32, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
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
      return const LoadingAnimationWidget();
    }
    if (controller.displayItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.folderRemoveOutline, size: 48, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            const SizedBox(height: 12),
            Text(
              'No exam events found',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
      child: listItems(),
    );
  }

  Widget searchWidget() => Container(
    height: 40,
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
    ),
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: InputDecoration(
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        filled: false,
        border: InputBorder.none,
        contentPadding: const EdgeInsets.only(top: 4), // Vertically centers text in compact height
        prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchQuery.value = '';
                  _debounceTimer?.cancel();
                  controller.refreshData();
                },
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              )
            : null,
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: const OnlineExamEventFormScreen());
        if (result != null) await controller.refreshData();
      },
      builder: (isHovered) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 8),
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: primary.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate('add_new').toTitleCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        );
      },
      backgroundColor: Colors.transparent,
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
        mainAxisSpacing: 12, // Compact spacing
        crossAxisSpacing: 12,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final event = controller.displayItems[index];
            final dateFormat = DateFormat('dd MMM yyyy');
            final statusColor = _getStatusColor(event.status);
            final typeColor = _getTypeColor(event.type);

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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16), // Compact padding
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Row 1: Badges & Menu
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: typeColor.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  event.type.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: typeColor,
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: 20,
                                width: 20,
                                child: PopupMenuButton<String>(
                                  padding: EdgeInsets.zero,
                                  icon: Icon(Icons.more_horiz, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                                  elevation: 3,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                                    _buildPopupItem(EvaIcons.layersOutline, 'view_exams', Colors.blue),
                                    _buildPopupItem(EvaIcons.editOutline, 'edit', Colors.orange),
                                    _buildPopupItem(EvaIcons.trashOutline, 'delete', Colors.red),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Row 2: Title
                          Text(
                            event.title,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),

                          // Row 3: Subtitle (Year/Sem)
                          Text(
                            '${event.academicYear} • Sem ${event.semester}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),

                          // Divider
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: Theme.of(context).dividerColor, // User requested color
                            ),
                          ),

                          // Row 4: Footer (Date & Status)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(EvaIcons.calendarOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  event.status,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Slim Color Strip Left
                    Positioned(
                      left: 0,
                      top: 16,
                      bottom: 16,
                      child: Container(
                        width: 3,
                        decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(3),
                            bottomRight: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      if (controller.hasMorePages.value)
        Center(
          child: DynamicButton(
            onTap: () {
              SchedulerBinding.instance.addPostFrameCallback((_) {
                controller.loadMore();
              });
            },
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.isLoading.value) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.primary)) else Icon(EvaIcons.arrowDownOutline, size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  controller.isLoading.value ? 'Loading...' : 'Load More',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            backgroundColor: Colors.transparent,
          ),
        ),
      const SafeArea(top: false, child: SizedBox(height: 10)),
    ],
  );

  PopupMenuItem<String> _buildPopupItem(IconData icon, String labelKey, Color iconColor) {
    return PopupMenuItem<String>(
      value: labelKey == 'view_exams' ? 'exams' : labelKey,
      height: 40, // Compact menu item
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 12),
          Text(
            AppHelper.translate(labelKey).toTitleCase(),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }
}
