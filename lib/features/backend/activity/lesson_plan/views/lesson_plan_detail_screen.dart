import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/config/themes/app_theme.dart';

class LessonPlanDetailScreen extends StatefulWidget {
  final Activity activity;
  const LessonPlanDetailScreen({super.key, required this.activity});

  @override
  State<LessonPlanDetailScreen> createState() => _LessonPlanDetailScreenState();
}

class _LessonPlanDetailScreenState extends State<LessonPlanDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _isScrolled = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Change AppBar style when scrolled past a threshold
    final isScrolled = _scrollController.offset > 50;
    if (_isScrolled.value != isScrolled) {
      _isScrolled.value = isScrolled;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _isScrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final contentPadding = isDesktop ? desktopContentPadding : kSpacing;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      extendBodyBehindAppBar: true, // Allows content to go behind the AppBar
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // --- Transparent-to-Solid App Bar ---
          ValueListenableBuilder<bool>(
            valueListenable: _isScrolled,
            builder: (context, isScrolled, _) {
              return SliverAppBar(
                pinned: true,
                floating: false,
                elevation: isScrolled ? 1 : 0,
                // Animate the background color
                backgroundColor: isScrolled ? theme.cardColor : Colors.transparent,
                surfaceTintColor: Colors.transparent,
                leading: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isScrolled ? Colors.transparent : theme.cardColor.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: () => AppRoutes.goBack(context: context),
                    icon: Icon(
                      EvaIcons.arrowBack,
                      color: theme.colorScheme.onSurface,
                      size: 20,
                    ),
                  ),
                ),
                title: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: isScrolled ? 1.0 : 0.0,
                  child: Text(
                    widget.activity.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              );
            },
          ),

          // --- Content Body ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                contentPadding,
                kSpacing,
                contentPadding,
                kSpacing,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Main Header
                  _buildHeader(theme, isDesktop),
                  const SizedBox(height: 32),

                  // Overview
                  if (widget.activity.lessonPlanOverview != null)
                    _buildSectionCard(
                      context,
                      title: 'Overview',
                      content: widget.activity.lessonPlanOverview!,
                      icon: EvaIcons.infoOutline,
                      accentColor: AppTheme.blue,
                    ),

                  // Objectives (New List Style)
                  if (widget.activity.lessonPlanObjectives != null)
                    _buildObjectivesSection(
                      context,
                      widget.activity.lessonPlanObjectives!,
                    ),

                  // Materials
                  if (widget.activity.lessonPlanMaterials != null)
                    _buildSectionCard(
                      context,
                      title: 'Materials Needed',
                      content: widget.activity.lessonPlanMaterials!,
                      icon: EvaIcons.briefcaseOutline,
                      accentColor: AppTheme.orange,
                    ),

                  // Procedure
                  if (widget.activity.lessonPlanProcedure != null && widget.activity.lessonPlanProcedure!.isNotEmpty) _buildProcedureSection(context, widget.activity.lessonPlanProcedure!),

                  // Assessment
                  if (widget.activity.lessonPlanAssessment != null)
                    _buildSectionCard(
                      context,
                      title: 'Assessment',
                      content: widget.activity.lessonPlanAssessment!,
                      icon: EvaIcons.activityOutline,
                      accentColor: AppTheme.purple,
                    ),

                  // Homework
                  if (widget.activity.lessonPlanHomework != null)
                    _buildSectionCard(
                      context,
                      title: 'Homework',
                      content: widget.activity.lessonPlanHomework!,
                      icon: EvaIcons.bookOpenOutline,
                      accentColor: AppTheme.red,
                    ),

                  const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.blue, AppTheme.cyan],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppTheme.blue.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Text(
            "LESSON PLAN",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.activity.title,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontSize: isDesktop ? 36 : 28,
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurface,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  // --- New Objectives Section ---
  Widget _buildObjectivesSection(BuildContext context, String rawObjectives) {
    final theme = Theme.of(context);
    final accentColor = AppTheme.green;

    // Split text by new lines to create a list
    final List<String> objectivesList = rawObjectives
        .split('\n')
        .where((s) => s.trim().isNotEmpty)
        .map((s) => s.trim().replaceAll(RegExp(r'^[-•*]\s*'), '')) // Remove existing bullets if any
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: accentColor.withOpacity(0.1), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(EvaIcons.radioButtonOnOutline, color: accentColor, size: 22),
                ),
                const SizedBox(width: 16),
                Text(
                  "Learning Objectives",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          Divider(color: theme.dividerColor.withOpacity(0.5), height: 1),

          // List Items
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: objectivesList
                  .map(
                    (obj) => Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(EvaIcons.checkmarkCircle2, color: accentColor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              obj,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                height: 1.5,
                                color: theme.colorScheme.onSurface.withOpacity(0.9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  // --- Standard Section Card (Overview, Materials, Assessment) ---
  Widget _buildSectionCard(
    BuildContext context, {
    required String title,
    required String content,
    required IconData icon,
    required Color accentColor,
  }) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
      ),
      child: Theme(
        // Force the expansion tile divider color to transparent
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                content,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.6,
                  fontSize: 15,
                  color: theme.colorScheme.onSurface.withOpacity(0.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcedureSection(BuildContext context, List<dynamic> procedureSteps) {
    final theme = Theme.of(context);
    final accentColor = AppTheme.cyan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8.0, bottom: 16.0),
          child: Text(
            "Procedure",
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),

        ...procedureSteps.asMap().entries.map((entry) {
          int idx = entry.key;
          var step = entry.value;
          bool isLast = idx == procedureSteps.length - 1;

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Timeline Line
                SizedBox(
                  width: 50,
                  child: Column(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: accentColor, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            "${idx + 1}",
                            style: TextStyle(
                              color: accentColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [accentColor, accentColor.withOpacity(0.1)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Step Card
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                step.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            if (step.duration != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: theme.scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.clockOutline, size: 14, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                                    const SizedBox(width: 6),
                                    Text(
                                      step.duration!,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          step.description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.7),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }
}
