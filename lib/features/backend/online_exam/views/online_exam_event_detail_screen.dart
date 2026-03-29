import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/online_exam_event_detail_controller.dart';

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> {
  late OnlineExamEventDetailController controller;
  final dateFormat = DateFormat('dd MMM yyyy');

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

  void _showSubjectFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Filter Subjects", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Icon(EvaIcons.closeCircleOutline, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Obx(
                    () => ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.availableSubjects.length,
                      itemBuilder: (context, index) {
                        final subject = controller.availableSubjects[index];
                        final isSelected = controller.selectedSubjectFilter.value == subject;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                          trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                          onTap: () {
                            controller.selectSubjectFilter(subject);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 70,
          title: Obx(() {
            final event = controller.event.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event?.title ?? "Event Details", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                if (event != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                    style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.normal),
                  ),
                ],
              ],
            );
          }),
          actions: [
            Obx(() {
              final hasFilter = controller.selectedSubjectFilter.value != 'All Subjects';
              return Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Center(
                  child: Stack(
                    children: [
                      IconButton(
                        icon: const Icon(EvaIcons.funnelOutline),
                        onPressed: () => _showSubjectFilterBottomSheet(context),
                      ),
                      if (hasFilter)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
          // -----------------------------------------------------------------
          // MINIMALIST TAB BAR
          // -----------------------------------------------------------------
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(50),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Align(
                  // Left-align on desktop, fill on mobile
                  alignment: isDesktop ? Alignment.centerLeft : Alignment.center,
                  child: TabBar(
                    isScrollable: isDesktop,
                    tabAlignment: isDesktop ? TabAlignment.start : TabAlignment.fill,
                    dividerColor: Colors.transparent, // Hides the default gray line across the whole screen
                    splashFactory: NoSplash.splashFactory, // Removes the ink ripple for a cleaner feel
                    overlayColor: WidgetStateProperty.all(Colors.transparent), // Removes hover backgrounds
                    indicatorSize: TabBarIndicatorSize.label, // Indicator only under the text, not full width
                    indicatorWeight: 2, // Very thin, elegant line
                    indicatorColor: Theme.of(context).primaryColor,
                    labelColor: Theme.of(context).primaryColor,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    unselectedLabelColor: Theme.of(context).disabledColor,
                    unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                    tabs: const [
                      Tab(text: "Today"),
                      Tab(text: "Upcoming"),
                      Tab(text: "Completed"),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: LoadingAnimationWidget());
          }

          if (controller.event.value == null) {
            return const Center(child: Text("Event not found"));
          }

          return TabBarView(
            physics: const BouncingScrollPhysics(),
            children: [
              _ExamTabContent(exams: controller.activeExams, controller: controller, emptyMsg: "No active exams today."),
              _ExamTabContent(exams: controller.upcomingExams, controller: controller, emptyMsg: "No upcoming exams."),
              _ExamTabContent(exams: controller.completedExams, controller: controller, emptyMsg: "No completed exams."),
            ],
          );
        }),
      ),
    );
  }
}

class _ExamTabContent extends StatefulWidget {
  final List<OnlineExamModel> exams;
  final OnlineExamEventDetailController controller;
  final String emptyMsg;

  const _ExamTabContent({required this.exams, required this.controller, required this.emptyMsg});

  @override
  State<_ExamTabContent> createState() => _ExamTabContentState();
}

class _ExamTabContentState extends State<_ExamTabContent> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.exams.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).disabledColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(widget.emptyMsg, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 15)),
          ],
        ).animate().fade().scale(curve: Curves.easeOutBack),
      );
    }

    Widget content;

    if (ResponsiveBuilder.isMobile(context)) {
      content = ListView.separated(
        padding: const EdgeInsets.all(kSpacing),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        itemCount: widget.exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index], index),
      );
    } else {
      content = MasonryGridView.builder(
        padding: const EdgeInsets.all(20),
        gridDelegate: const SliverSimpleGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 400,
        ),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        itemCount: widget.exams.length,
        itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index], index),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: content,
      ),
    );
  }

  Widget _buildModernCard(BuildContext context, OnlineExamModel exam, int index) {
    final relevantClassIds = widget.controller.getRelevantClassIds(exam);
    final subjectName = widget.controller.getSubjectName(exam.subjectId);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final List<Color> softAccents = [
      const Color(0xFF42A5F5), // Soft Blue
      const Color(0xFFAB47BC), // Soft Purple
      const Color(0xFF26A69A), // Soft Teal
      const Color(0xFFFFA726), // Soft Orange
      const Color(0xFFEC407A), // Soft Pink
    ];

    final accentColor = softAccents[index % softAccents.length];
    final softBgColor = accentColor.withOpacity(isDark ? 0.15 : 0.08);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accentColor.withOpacity(0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: softBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    subjectName,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      "${exam.durationMinutes}m",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),

            Hero(
              tag: 'exam-title-${exam.id}',
              flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
                return DefaultTextStyle(
                  style: DefaultTextStyle.of(toHeroContext).style,
                  child: toHeroContext.widget,
                );
              },
              child: Text(
                exam.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.3),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(EvaIcons.peopleOutline, size: 16, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.controller.getClassNames(relevantClassIds),
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, height: 1.4),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Questions",
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${exam.numberOfQuestions ?? exam.questions?.length ?? 0}",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),

                FilledButton.icon(
                  onPressed: () {
                    context.push('${AppUrl.onlineExamEvent}/${widget.controller.eventId}/exam-details/${exam.id}');
                  },
                  style:
                      FilledButton.styleFrom(
                        backgroundColor: softBgColor,
                        foregroundColor: accentColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        elevation: 0,
                      ).copyWith(
                        overlayColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.pressed)) return accentColor.withOpacity(0.2);
                          return null;
                        }),
                      ),
                  icon: const Icon(EvaIcons.arrowForwardOutline, size: 18),
                  label: const Text(
                    "Details",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fade(duration: 400.ms, delay: (index * 50).ms).slideY(begin: 0.05, duration: 400.ms, curve: Curves.easeOutQuart);
  }
}
