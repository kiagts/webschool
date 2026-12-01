import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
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
  final Color _primarySoft = const Color(0xFF6366F1);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _purpleSoft = const Color(0xFF8B5CF6);
  final Color _roseSoft = const Color(0xFFF43F5E);
  final Color _cyanSoft = const Color(0xFF06B6D4);

  bool _isStepCardStackMode = true;
  int _activeStepIndex = 0;
  double _stepDragDeltaX = 0.0;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 18.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 0,
              isDesktop ? 16 : 0,
              isDesktop ? 24 : 0,
              0,
            ),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      hPadding,
                      20,
                      hPadding,
                      90,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeader(isDesktop),
                        const SizedBox(height: 20),
                        if (widget.activity.lessonPlanOverview != null && widget.activity.lessonPlanOverview!.trim().isNotEmpty)
                          _buildSectionCard(
                            title: AppHelper.translate('overview'),
                            content: widget.activity.lessonPlanOverview!,
                            icon: Remix.information_line,
                            color: _primarySoft,
                          ),
                        if (widget.activity.lessonPlanObjectives != null && widget.activity.lessonPlanObjectives!.trim().isNotEmpty)
                          _buildObjectivesSection(
                            widget.activity.lessonPlanObjectives!,
                          ),
                        if (widget.activity.lessonPlanMaterials != null && widget.activity.lessonPlanMaterials!.trim().isNotEmpty)
                          _buildSectionCard(
                            title: AppHelper.translate('materials_needed'),
                            content: widget.activity.lessonPlanMaterials!,
                            icon: Remix.briefcase_4_line,
                            color: _orangeSoft,
                          ),
                        if (widget.activity.lessonPlanProcedure != null && widget.activity.lessonPlanProcedure!.isNotEmpty)
                          _buildProcedureSection(
                            widget.activity.lessonPlanProcedure!,
                          ),
                        if (widget.activity.lessonPlanAssessment != null && widget.activity.lessonPlanAssessment!.trim().isNotEmpty)
                          _buildSectionCard(
                            title: AppHelper.translate('assessment'),
                            content: widget.activity.lessonPlanAssessment!,
                            icon: Remix.bar_chart_box_line,
                            color: _purpleSoft,
                          ),
                        if (widget.activity.lessonPlanHomework != null && widget.activity.lessonPlanHomework!.trim().isNotEmpty)
                          _buildSectionCard(
                            title: AppHelper.translate('homework'),
                            content: widget.activity.lessonPlanHomework!,
                            icon: Remix.book_read_line,
                            color: _roseSoft,
                          ),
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

  Widget _buildHeader(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.activity.title,
          style: TextStyle(
            fontSize: isDesktop ? 20 : 17,
            fontWeight: FontWeight.w800,
            color: _textMain,
            height: 1.25,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String content,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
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
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _textMain,
              letterSpacing: -0.2,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                content,
                style: TextStyle(fontSize: 12.5, height: 1.55, color: _textSub),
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
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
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
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.focus_2_line, color: _emeraldSoft, size: 16),
              ),
              const SizedBox(width: 12),
              Text(
                AppHelper.translate("learning_objectives"),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...objectivesList.map(
            (obj) => Padding(
              padding: const EdgeInsets.only(bottom: 10.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Remix.checkbox_circle_fill,
                      color: _emeraldSoft,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      obj,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: _textSub,
                      ),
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
    final total = procedureSteps.length;
    if (_activeStepIndex >= total) _activeStepIndex = 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 12),
            child: Row(
              children: [
                Icon(Remix.stack_line, size: 16, color: _cyanSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppHelper.translate("procedure_label"),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(
                    () => _isStepCardStackMode = !_isStepCardStackMode,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _cyanSoft.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cyanSoft.withOpacity(0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isStepCardStackMode ? Remix.list_check_2 : Remix.stack_line,
                          size: 13,
                          color: _cyanSoft,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _isStepCardStackMode ? AppHelper.translate("list_view") : AppHelper.translate("card_stack_mode"),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _cyanSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isStepCardStackMode) _buildProcedureCardStackSwiper(procedureSteps) else _buildProcedureTimeline(procedureSteps),
        ],
      ),
    );
  }

  Widget _buildProcedureCardStackSwiper(List<dynamic> procedureSteps) {
    final total = procedureSteps.length;
    final currentStep = procedureSteps[_activeStepIndex];

    return Column(
      children: [
        GestureDetector(
          onHorizontalDragUpdate: (details) {
            setState(() {
              _stepDragDeltaX += details.delta.dx;
            });
          },
          onHorizontalDragEnd: (details) {
            final vx = details.primaryVelocity ?? 0;
            if ((_stepDragDeltaX < -55 || vx < -250) && _activeStepIndex < total - 1) {
              setState(() {
                _activeStepIndex++;
                _stepDragDeltaX = 0;
              });
            } else if ((_stepDragDeltaX > 55 || vx > 250) && _activeStepIndex > 0) {
              setState(() {
                _activeStepIndex--;
                _stepDragDeltaX = 0;
              });
            } else {
              setState(() => _stepDragDeltaX = 0);
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_activeStepIndex + 1 < total)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: -6,
                  top: 6,
                  child: Transform.rotate(
                    angle: 0.02,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _cyanSoft.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _cyanSoft.withOpacity(0.2)),
                      ),
                    ),
                  ),
                ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..translate(_stepDragDeltaX * 0.35)
                  ..rotateZ((_stepDragDeltaX * 0.0005).clamp(-0.04, 0.04)),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _cyanSoft.withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _cyanSoft.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${AppHelper.translate("step_label").toUpperCase()} ${_activeStepIndex + 1} / $total',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: _cyanSoft,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (currentStep.duration != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _textSub.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.time_line,
                                    size: 11,
                                    color: _textSub,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    currentStep.duration!,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: _textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        currentStep.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _textMain,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        currentStep.description,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.55,
                          color: _textSub,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          InkWell(
                            onTap: _activeStepIndex > 0 ? () => setState(() => _activeStepIndex--) : null,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Icon(
                                Remix.arrow_left_s_line,
                                size: 16,
                                color: _activeStepIndex > 0 ? _textMain : _textSub.withOpacity(0.3),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              math.min(total, 8),
                              (i) => GestureDetector(
                                onTap: () => setState(() => _activeStepIndex = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: i == _activeStepIndex ? 16 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i == _activeStepIndex ? _cyanSoft : _borderColor,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: _activeStepIndex < total - 1 ? () => setState(() => _activeStepIndex++) : null,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Icon(
                                Remix.arrow_right_s_line,
                                size: 16,
                                color: _activeStepIndex < total - 1 ? _textMain : _textSub.withOpacity(0.3),
                              ),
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
      ],
    );
  }

  Widget _buildProcedureTimeline(List<dynamic> procedureSteps) {
    return Column(
      children: procedureSteps.asMap().entries.map((entry) {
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
                          style: TextStyle(
                            color: _cyanSoft,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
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
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF1E293B) : _scaffoldBg,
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
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _textMain,
                              ),
                            ),
                          ),
                          if (step.duration != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _textSub.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.time_line,
                                    size: 10,
                                    color: _textSub,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    step.duration!,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: _textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        step.description,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: _textSub,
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
    );
  }
}
