import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import '../controllers/online_exam_event_view_controller.dart';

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

  int _getCrossAxisCount(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width >= 1100) return 3;
    if (width >= 650) return 2;
    return 1;
  }

  // --- Palet Warna Soft & Clean ---
  Color _getStatusColor(String status) {
    switch (status) {
      case 'ONGOING':
        return const Color(0xFF34D399); // Soft Mint
      case 'UPCOMING':
        return const Color(0xFFFBBF24); // Soft Amber
      case 'FINISHED':
        return const Color(0xFF9CA3AF); // Soft Gray
      default:
        return const Color(0xFF818CF8); // Soft Indigo
    }
  }

  Color _getTypeColor(String type) {
    final t = type.toUpperCase();
    if (t.contains('MID') || t.contains('UTS')) return const Color(0xFF818CF8); // Soft Indigo
    if (t.contains('FINAL') || t.contains('UAS')) return const Color(0xFFE56A63); // Soft Red Pastel
    if (t.contains('TRY')) return const Color(0xFF38BDF8); // Soft Sky
    return const Color(0xFFA78BFA); // Soft Purple
  }

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: Theme.of(context).primaryColor, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    "Participating Classes",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          "No classes assigned to this event.",
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                        ),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: LoadingAnimationWidget());
                          }

                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                "Failed to load classes.",
                                style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                              ),
                            );
                          }

                          List<ClassroomModel> classes = snapshot.data ?? [];
                          classes.sort((a, b) {
                            int codeCompare = (a.code ?? '').toLowerCase().compareTo((b.code ?? '').toLowerCase());
                            if (codeCompare != 0) return codeCompare;
                            return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                          });

                          if (classes.isEmpty) {
                            return Center(
                              child: Text(
                                "Class data not found.",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                              ),
                            );
                          }

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 30, top: 8),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final classroom = classes[index];
                              final String className = classroom.name ?? 'Unknown Class';

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).primaryColor.withOpacity(0.06),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        className,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: Column(
        children: [
          const MobileAppbar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 10),
            child: _buildSearchWidget(),
          ),
          Expanded(child: Obx(() => _buildContentWidget())),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          const DesktopAppBar(),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.01),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: Column(
                  children: [
                    _buildDesktopHeader(),
                    Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    Expanded(child: Obx(() => _buildContentWidget())),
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Online Exam Events",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "View exam events",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(width: 260, child: _buildSearchWidget()),
              const SizedBox(width: 12),
              Container(
                height: 45,
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  onPressed: controller.fetchStudentEvents,
                  icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).primaryColor, size: 18),
                  tooltip: "Refresh",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchWidget() => SizedBox(
    height: 45,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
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
    ),
  );

  Widget _buildContentWidget() {
    if (controller.isLoading.value) {
      return const Center(child: LoadingAnimationWidget());
    }

    if (controller.displayItems.isEmpty) {
      return RefreshIndicator(
        onRefresh: controller.fetchStudentEvents,
        color: Theme.of(context).primaryColor,
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.6,
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.04),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(EvaIcons.calendarOutline, size: 42, color: Theme.of(context).primaryColor.withOpacity(0.4)),
                ),
                const SizedBox(height: 16),
                Text(
                  "No Exams Scheduled",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  "There are no active exam events right now.",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: RefreshIndicator(
        onRefresh: controller.fetchStudentEvents,
        color: Theme.of(context).primaryColor,
        backgroundColor: Theme.of(context).cardColor,
        child: MasonryGridView.count(
          crossAxisCount: _getCrossAxisCount(context),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, ResponsiveBuilder.isDesktop(context) ? kSpacing : 100),
          itemCount: controller.displayItems.length,
          itemBuilder: (context, index) {
            return _buildModernListCard(controller.displayItems[index]);
          },
        ),
      ),
    );
  }

  Widget _buildModernListCard(event) {
    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');

    final timeStatus = controller.getEventTimeStatus(event);
    final statusColor = _getStatusColor(timeStatus);
    final typeColor = _getTypeColor(event.type);
    final onSurfaceColor = Theme.of(context).colorScheme.onSurface;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.01),
            onTap: () {
              context.push('${AppUrl.onlineExamEvent}/${event.id}');
            },
            child: Stack(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- 1. Left Side: Compact Date Range ---
                      Container(
                        width: 65,
                        decoration: BoxDecoration(
                          color: Theme.of(context).dividerColor.withOpacity(0.02),
                          border: Border(
                            right: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.04)),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              monthFormat.format(event.startDate).toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.startDate),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: statusColor, height: 1.2),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Icon(EvaIcons.arrowDownwardOutline, size: 14, color: onSurfaceColor.withOpacity(0.2)),
                            ),
                            Text(
                              monthFormat.format(event.endDate).toUpperCase(),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.redAccent, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.endDate),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.redAccent, height: 1.2),
                            ),
                          ],
                        ),
                      ),

                      // --- 2. Right Side: Compact Main Content ---
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 10),

                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: typeColor.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      event.type.toUpperCase(),
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: typeColor),
                                    ),
                                  ),
                                  if (event.targetClassIds != null && event.targetClassIds.isNotEmpty)
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: () => _showClassesBottomSheet(context, event.targetClassIds),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).primaryColor.withOpacity(0.04),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(EvaIcons.inboxOutline, size: 12, color: Theme.of(context).primaryColor),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${event.targetClassIds.length} Classes',
                                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).primaryColor),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).dividerColor.withOpacity(0.03),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.bookOpenOutline, size: 12, color: onSurfaceColor.withOpacity(0.4)),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${event.academicYear} • Sem ${event.semester}',
                                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: onSurfaceColor.withOpacity(0.6)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // --- 3. Top Right Compact Status Badge ---
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.08),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(10),
                      ),
                    ),
                    child: Text(
                      timeStatus.toUpperCase(),
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                        letterSpacing: 0.3,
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
