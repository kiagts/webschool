import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart'; // <-- Import Staggered Grid View
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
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

  // --- Fungsi Helper untuk Jumlah Kolom Responsif ---
  int _getCrossAxisCount(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width >= 1100) return 3; // Desktop
    if (width >= 650) return 2; // Tablet
    return 1; // Mobile
  }

  // --- Refined, Soft, Professional Colors ---
  Color _getStatusColor(String status) {
    switch (status) {
      case 'ONGOING':
        return const Color(0xFF10B981); // Soft Emerald Green
      case 'UPCOMING':
        return const Color(0xFFF59E0B); // Soft Amber/Orange
      case 'FINISHED':
        return const Color(0xFF94A3B8); // Soft Slate Gray
      default:
        return const Color(0xFF3B82F6); // Soft Blue
    }
  }

  Color _getTypeColor(String type) {
    final t = type.toUpperCase();
    if (t.contains('MID') || t.contains('UTS')) return const Color(0xFF6366F1); // Soft Indigo
    if (t.contains('FINAL') || t.contains('UAS')) return const Color(0xFFF43F5E); // Soft Rose
    if (t.contains('TRY')) return const Color(0xFF0EA5E9); // Soft Sky Blue
    return const Color(0xFF8B5CF6); // Soft Purple
  }

  // --- Bottom Sheet untuk Daftar Kelas (Dengan FutureBuilder & Sorting) ---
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle Drag
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: Theme.of(context).primaryColor, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    "Participating Classes",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.2)),

              // FutureBuilder untuk fetch data kelas berdasarkan ID
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          "No classes assigned to this event.",
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
                                style: TextStyle(color: Theme.of(context).colorScheme.error),
                              ),
                            );
                          }

                          List<ClassroomModel> classes = snapshot.data ?? [];

                          // Sorting: Pertama by Code, Kedua by Name
                          classes.sort((a, b) {
                            int codeCompare = (a.code ?? '').toLowerCase().compareTo((b.code ?? '').toLowerCase());
                            if (codeCompare != 0) return codeCompare;

                            return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                          });

                          if (classes.isEmpty) {
                            return Center(
                              child: Text(
                                "Class data not found.",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                            );
                          }

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 30, top: 10),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final classroom = classes[index];

                              // Format nama kelas
                              final String className = classroom.name ?? 'Unknown Class';

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        className,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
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
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 24,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    _buildDesktopHeader(),
                    Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Online Exam",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "View and manage exam events",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(width: 280, child: _buildSearchWidget()),
              const SizedBox(width: 16),
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  onPressed: controller.fetchStudentEvents,
                  icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).primaryColor),
                  tooltip: "Refresh",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchWidget() => TextField(
    controller: _searchTextController,
    onChanged: _onSearchTextChanged,
    style: Theme.of(context).textTheme.bodyMedium,
    decoration: InputDecoration(
      hintText: AppHelper.translate('search_exams').toSentenceCase(),
      hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 14),
      prefixIcon: Icon(EvaIcons.searchOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: Theme.of(context).dividerColor.withOpacity(0.05),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      suffixIcon: _searchTextController.text.isNotEmpty
          ? IconButton(
              icon: Icon(EvaIcons.closeCircle, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              onPressed: () {
                _searchTextController.clear();
                controller.searchQuery.value = '';
                controller.updateDisplayItems();
              },
            )
          : null,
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
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(EvaIcons.calendarOutline, size: 56, color: Theme.of(context).primaryColor.withOpacity(0.5)),
                ),
                const SizedBox(height: 20),
                Text(
                  "No Exams Scheduled",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  "There are no active exam events right now.",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
          // <-- Implementasi Staggered Grid View
          crossAxisCount: _getCrossAxisCount(context), // <-- Dynamic Column Count
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // ClipRRect agar isi dalam card (termasuk background full-height di kiri) tidak keluar dari border radius
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.02),
            onTap: () {
              context.push('${AppUrl.onlineExamEvent}/${event.id}');
            },
            child: Stack(
              children: [
                // IntrinsicHeight memaksa Row memiliki tinggi mengikuti anak tertingginya (yaitu konten kanan)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- 1. Left Side: Full Height Date Range ---
                      Container(
                        width: 85,
                        decoration: BoxDecoration(
                          color: Theme.of(context).dividerColor.withOpacity(0.04), // Background pemisah
                          border: Border(
                            right: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Start Date
                            Text(
                              monthFormat.format(event.startDate).toUpperCase(),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor, letterSpacing: 1),
                            ),
                            Text(
                              dayFormat.format(event.startDate),
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: statusColor, height: 1.1),
                            ),

                            // Range Indicator
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Icon(EvaIcons.arrowDownwardOutline, size: 16, color: onSurfaceColor.withOpacity(0.2)),
                            ),

                            // End Date
                            Text(
                              monthFormat.format(event.endDate).toUpperCase(),
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.redAccent, letterSpacing: 1),
                            ),
                            Text(
                              dayFormat.format(event.endDate),
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.redAccent, height: 1.1),
                            ),
                          ],
                        ),
                      ),

                      // --- 2. Right Side: Main Content ---
                      Expanded(
                        child: Padding(
                          // Padding dipindah ke sini agar bagian kiri bisa nempel ke pinggir kartu
                          padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title
                              Text(
                                event.title,
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  height: 1.3,
                                ),
                              ),

                              const SizedBox(height: 10),

                              // Wrap for Badges (Type, Class Count, Academic Year)
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  // Type Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: typeColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      event.type.toUpperCase(),
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: typeColor),
                                    ),
                                  ),

                                  // Target Classes Count
                                  if (event.targetClassIds != null && event.targetClassIds.isNotEmpty)
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => _showClassesBottomSheet(context, event.targetClassIds),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).primaryColor.withOpacity(0.08),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.15)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(EvaIcons.inboxOutline, size: 14, color: Theme.of(context).primaryColor),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${event.targetClassIds.length} Classes',
                                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Academic Year & Semester
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).dividerColor.withOpacity(0.04),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.bookOpenOutline, size: 14, color: onSurfaceColor.withOpacity(0.5)),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${event.academicYear} • Sem ${event.semester}',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: onSurfaceColor.withOpacity(0.7)),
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

                // --- 3. Top Right Status Badge ---
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16), // Melengkung di pojok kiri bawah badge
                      ),
                    ),
                    child: Text(
                      timeStatus.toUpperCase(),
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                        color: statusColor,
                        letterSpacing: 0.5,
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
