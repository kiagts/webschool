import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/online_exam_event_detail_controller.dart';
// import 'exam_player_screen.dart';

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> {
  late OnlineExamEventDetailController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventDetailController(context: context, eventId: widget.eventId));
  }

  @override
  void dispose() {
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).textTheme.titleLarge?.color,
        leading: IconButton(
          icon: const Icon(EvaIcons.arrowBack),
          onPressed: () => context.pop(),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final isDesktop = ResponsiveBuilder.isDesktop(context);
        final horizontalPadding = isDesktop ? desktopContentPadding : kSpacing;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: kSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildEventInfoCard(controller.event.value, isDesktop),

              const SizedBox(height: 24),

              _buildFilterSection(),

              const SizedBox(height: 16),

              if (controller.displayExams.isEmpty)
                _buildEmptyState()
              else
                ResponsiveBuilder(
                  mobileBuilder: (context, _) => _buildGrid(1),
                  tabletBuilder: (context, _) => _buildGrid(2),
                  desktopBuilder: (context, _) => _buildGrid(3),
                ),

              const SizedBox(height: 50),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildGrid(int crossAxisCount) {
    return StaggeredGrid.count(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      children: controller.displayExams.map((exam) => _buildExamItemCard(exam)).toList(),
    );
  }

  // --- UPDATED EXAM ITEM CARD ---
  Widget _buildExamItemCard(OnlineExamModel exam) {
    final isActive = controller.isExamAccessible(exam);
    final primaryColor = Theme.of(context).primaryColor;

    // Theme color based on title hash for visual variety
    final colorSeeds = [
      AppTheme.blue,
      AppTheme.cyan,
      AppTheme.purple,
      AppTheme.orange,
      AppTheme.red,
      AppTheme.deepBlue,
    ];
    final themeColor = colorSeeds[exam.title.length % colorSeeds.length];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        // Soft Shadow, No Harsh Border
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF909090).withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 2,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            if (isActive) {
              _handleStartExam(exam);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("This exam is currently locked."), backgroundColor: Colors.orange),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header: Icon + Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: themeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(EvaIcons.fileTextOutline, color: themeColor, size: 22),
                    ),
                    if (isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          children: [
                            CircleAvatar(radius: 3, backgroundColor: AppTheme.green),
                            SizedBox(width: 6),
                            Text(
                              "OPEN",
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.green),
                            ),
                          ],
                        ),
                      )
                    else
                      Icon(EvaIcons.lockOutline, size: 20, color: Theme.of(context).disabledColor),
                  ],
                ),

                const SizedBox(height: 16),

                // 2. Title
                Text(
                  exam.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                if (exam.code != null && exam.code!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    "#${exam.code}",
                    style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
                  ),
                ],

                const SizedBox(height: 20),

                // 3. Info Chips + Play Button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Info Chips Column
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildInfoChip(EvaIcons.clockOutline, "${exam.durationMinutes}m"),
                          _buildInfoChip(EvaIcons.listOutline, "${exam.numberOfQuestions ?? 0} Qs"),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    // 4. Play Button (Bottom Right)
                    if (isActive)
                      InkWell(
                        onTap: () => _handleStartExam(exam),
                        borderRadius: BorderRadius.circular(50),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: primaryColor, // Use Primary Brand Color
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: primaryColor.withOpacity(0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(EvaIcons.playCircle, color: Colors.white, size: 24),
                        ),
                      )
                    else
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Theme.of(context).disabledColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(EvaIcons.lockOutline, color: Theme.of(context).disabledColor, size: 20),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleStartExam(OnlineExamModel exam) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Starting exam..."), duration: Duration(seconds: 1)),
    );
    // context.push(AppRoutes.examPlayer, extra: exam.id);
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.6)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  // --- CLEAN FILTER CHIPS ---
  Widget _buildFilterSection() {
    if (controller.availableSubjects.length <= 1) return const SizedBox.shrink();

    final primaryColor = Theme.of(context).primaryColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            "Filter Subjects",
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).disabledColor,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: controller.availableSubjects.map((subject) {
              final isSelected = controller.selectedSubjectFilter.value == subject;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(subject == 'All' ? "All" : subject),
                  selected: isSelected,
                  onSelected: (bool selected) {
                    if (selected) controller.selectSubjectFilter(subject);
                  },
                  showCheckmark: false, // Removed Checkmark
                  visualDensity: VisualDensity.compact,

                  // Clean Colors
                  selectedColor: primaryColor,
                  backgroundColor: Theme.of(context).cardColor,

                  // Text Style
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Theme.of(context).textTheme.bodyMedium?.color,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),

                  // No Harsh Border (Transparent side when selected or unselected)
                  side: BorderSide(
                    color: isSelected ? Colors.transparent : Theme.of(context).dividerColor.withOpacity(0.5),
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(EvaIcons.layersOutline, size: 32, color: Theme.of(context).disabledColor),
            const SizedBox(height: 8),
            Text(
              "No exams found for your class.",
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventInfoCard(dynamic event, bool isDesktop) {
    if (event == null) return const SizedBox.shrink();

    final dateFormat = DateFormat('dd MMM yyyy');
    final now = DateTime.now();
    final isOngoing = now.isAfter(event.startDate) && now.isBefore(event.endDate);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 32 : 20),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Text(
                        "${event.academicYear} • ${event.semester}",
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      event.title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isDesktop ? 24 : 20,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isOngoing ? AppTheme.green : Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(isOngoing ? EvaIcons.checkmarkCircle2 : EvaIcons.lock, color: Colors.white, size: 14),
                    if (isDesktop) ...[
                      const SizedBox(width: 6),
                      Text(
                        isOngoing ? "Active" : "Closed",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(color: Colors.white.withOpacity(0.2), height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(EvaIcons.calendarOutline, color: Colors.white.withOpacity(0.9), size: 16),
              const SizedBox(width: 8),
              Text(
                "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
