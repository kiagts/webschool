import 'package:flutter/material.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class LessonPlanDetailScreen extends StatefulWidget {
  final Activity activity;
  const LessonPlanDetailScreen({super.key, required this.activity});

  @override
  State<LessonPlanDetailScreen> createState() => _LessonPlanDetailScreenState();
}

class _LessonPlanDetailScreenState extends State<LessonPlanDetailScreen> {
  // Colorful Soft Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _purpleSoft = const Color(0xFF8B5CF6);
  final Color _roseSoft = const Color(0xFFF43F5E);
  final Color _cyanSoft = const Color(0xFF06B6D4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeader(),
                        const SizedBox(height: 24),

                        // Overview
                        if (widget.activity.lessonPlanOverview != null)
                          _buildSectionCard(
                            title: 'Overview',
                            content: widget.activity.lessonPlanOverview!,
                            icon: Remix.information_line,
                            color: _primarySoft,
                          ),

                        // Objectives
                        if (widget.activity.lessonPlanObjectives != null) _buildObjectivesSection(widget.activity.lessonPlanObjectives!),

                        // Materials
                        if (widget.activity.lessonPlanMaterials != null)
                          _buildSectionCard(
                            title: 'Materials Needed',
                            content: widget.activity.lessonPlanMaterials!,
                            icon: Remix.briefcase_4_line,
                            color: _orangeSoft,
                          ),

                        // Procedure
                        if (widget.activity.lessonPlanProcedure != null && widget.activity.lessonPlanProcedure!.isNotEmpty) _buildProcedureSection(widget.activity.lessonPlanProcedure!),

                        // Assessment
                        if (widget.activity.lessonPlanAssessment != null)
                          _buildSectionCard(
                            title: 'Assessment',
                            content: widget.activity.lessonPlanAssessment!,
                            icon: Remix.bar_chart_box_line,
                            color: _purpleSoft,
                          ),

                        // Homework
                        if (widget.activity.lessonPlanHomework != null)
                          _buildSectionCard(
                            title: 'Homework',
                            content: widget.activity.lessonPlanHomework!,
                            icon: Remix.book_read_line,
                            color: _roseSoft,
                          ),

                        const SizedBox(height: 50),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: Icon(Remix.arrow_left_s_line, size: 22, color: _textMain),
      ),
      title: Text(
        AppHelper.translate("lesson_plan"),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _primarySoft.withOpacity(0.2)),
          ),
          child: Text(
            AppHelper.translate("lesson_plan"),
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _primarySoft, letterSpacing: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.activity.title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
        ),
      ],
    );
  }

  Widget _buildSectionCard({required String title, required String content, required IconData icon, required Color color}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 16),
          ),
          title: Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                content,
                style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildObjectivesSection(String rawObjectives) {
    final List<String> objectivesList = rawObjectives.split('\n').where((s) => s.trim().isNotEmpty).map((s) => s.trim().replaceAll(RegExp(r'^[-•*]\s*'), '')).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _emeraldSoft.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                child: Icon(Remix.focus_2_line, color: _emeraldSoft, size: 16),
              ),
              const SizedBox(width: 12),
              Text(
                AppHelper.translate("learning_objectives"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...objectivesList.map(
            (obj) => Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Remix.checkbox_circle_fill, color: _emeraldSoft, size: 14),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      obj,
                      style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcedureSection(List<dynamic> procedureSteps) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 16),
          child: Text(
            AppHelper.translate("procedure_label"),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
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
                SizedBox(
                  width: 32,
                  child: Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: _cyanSoft.withOpacity(0.15),
                          shape: BoxShape.circle,
                          border: Border.all(color: _cyanSoft.withOpacity(0.5)),
                        ),
                        child: Center(
                          child: Text(
                            "${idx + 1}",
                            style: TextStyle(color: _cyanSoft, fontWeight: FontWeight.w700, fontSize: 10),
                          ),
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: _borderColor,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderColor),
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
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
                              ),
                            ),
                            if (step.duration != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _textSub.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Remix.time_line, size: 10, color: _textSub),
                                    const SizedBox(width: 4),
                                    Text(
                                      step.duration!,
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          step.description,
                          style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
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
