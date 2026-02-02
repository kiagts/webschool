import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/online_exam/views/online_exam_event_detail_screen.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/online_exam_event_view_controller.dart';
// import 'online_exam_student_list_screen.dart'; // Import your detailed exam list screen here

class OnlineExamEventViewScreen extends StatefulWidget {
  const OnlineExamEventViewScreen({super.key});

  @override
  State<OnlineExamEventViewScreen> createState() => _OnlineExamEventViewScreenState();
}

class _OnlineExamEventViewScreenState extends State<OnlineExamEventViewScreen> {
  late OnlineExamEventViewController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventViewController(context: context));
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<OnlineExamEventViewController>();
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  // --- Design Colors (Mimicking List Screen) ---
  Color _getStatusColor(String status) {
    switch (status) {
      case 'ONGOING':
        return const Color(0xFF4CAF50); // Green
      case 'UPCOMING':
        return const Color(0xFFFF9800); // Orange
      case 'FINISHED':
        return const Color(0xFF9E9E9E); // Grey
      default:
        return const Color(0xFF2196F3); // Blue
    }
  }

  Color _getTypeColor(String type) {
    if (type.toUpperCase().contains('MID')) return const Color(0xFF3F51B5);
    if (type.toUpperCase().contains('FINAL')) return const Color(0xFFE91E63);
    return const Color(0xFF009688);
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
            child: searchWidget(),
          ),
          Expanded(child: Obx(() => contentWidget())),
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
                    _buildDesktopHeader(),
                    Divider(height: 32, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
                    Expanded(child: Obx(() => contentWidget())),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            "My Exam Schedules",
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          Row(
            children: [
              SizedBox(width: 260, child: searchWidget()),
              const SizedBox(width: 16),
              IconButton(
                onPressed: controller.fetchStudentEvents,
                icon: const Icon(EvaIcons.refreshOutline),
                tooltip: "Refresh",
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget searchWidget() => TextField(
    controller: _searchTextController,
    onChanged: _onSearchTextChanged,
    style: AppDecoration.inputTextStyle(context),
    decoration: AppDecoration.customInputDecoration(
      context,
      hintText: AppHelper.translate('search_exams').toSentenceCase(),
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

  Widget contentWidget() {
    if (controller.isLoading.value) {
      return const Center(child: LoadingAnimationWidget());
    }

    if (controller.displayItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.calendarOutline, size: 48, color: Theme.of(context).disabledColor),
            const SizedBox(height: 12),
            Text(
              "No active exam events found for your class.",
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).disabledColor),
            ),
          ],
        ),
      );
    }

    // Mimicking the Staggered Grid from the list screen
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
      child: StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context)
            ? 1
            : ResponsiveBuilder.isTablet(context)
            ? 2
            : 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: List.generate(
          controller.displayItems.length,
          (index) {
            final event = controller.displayItems[index];
            return _buildEventCard(event);
          },
        ),
      ),
    );
  }

  Widget _buildEventCard(event) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final timeStatus = controller.getEventTimeStatus(event);
    final statusColor = _getStatusColor(timeStatus);
    final typeColor = _getTypeColor(event.type);
    final isAccessible = timeStatus == 'ONGOING';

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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (isAccessible) {
              // Navigate to specific exams
              AppRoutes.pushGlobalScreen(child: OnlineExamEventDetailScreen(eventId: event.id));
            } else {
              // Optional: Show snackbar "Exam not yet started" or "Exam finished"
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Row 1: Badges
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
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: typeColor),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              timeStatus,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Row 2: Title
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),

                      // Row 3: Subtitle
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
                        child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                      ),

                      // Row 4: Footer
                      Row(
                        children: [
                          Icon(EvaIcons.calendarOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (isAccessible) Icon(EvaIcons.arrowCircleRightOutline, size: 18, color: Theme.of(context).primaryColor),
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
        ),
      ),
    );
  }
}
