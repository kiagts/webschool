import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../controllers/quiz_detail_controller.dart';

class QuizDetailScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const QuizDetailScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<QuizDetailScreen> createState() => _QuizDetailScreenState();
}

class _QuizDetailScreenState extends State<QuizDetailScreen> {
  late final QuizDetailController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      QuizDetailController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    Get.delete<QuizDetailController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'Not set';
    final dateTime = timestamp.toDate();
    return DateFormat('dd MMM yyyy, hh:mm a').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            pinned: true,
            centerTitle: false,
            titleSpacing: 0,
            toolbarHeight: 45,
            automaticallyImplyLeading: false,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: kSpacing),
                child: IconButton(
                  icon: Icon(
                    EvaIcons.close,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  onPressed: () => AppRoutes.goBack(context: context),
                ),
              ),
            ],
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return showTitle
                    ? Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                        ),
                        child: Text(
                          widget.activity.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : const SizedBox.shrink();
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
              ),
              child: Obx(
                () => controller.isLoading.value
                    ? SizedBox(
                        height: 120,
                        child: LoadingAnimationWidget(),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.activity.title,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 22 : 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (widget.activity.briefDescription != null && widget.activity.briefDescription!.isNotEmpty)
                            Text(
                              widget.activity.briefDescription!,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          SizedBox(height: kSpacing * 2),
                          Text(
                            AppHelper.translate('quiz_info').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: kSpacing / 2),
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Column(
                              children: [
                                IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('start_date').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: _formatTimestamp(
                                                    widget.activity.classSchedules?[widget.classroomId]?['startTime'],
                                                  ),
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      VerticalDivider(
                                        width: 1,
                                        thickness: 1,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('end_date').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: _formatTimestamp(
                                                    widget.activity.classSchedules?[widget.classroomId]?['endTime'],
                                                  ),
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                ),
                                IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('passing_grade').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: widget.activity.quizPassingGrade?.toString() ?? 'Not set',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      VerticalDivider(
                                        width: 1,
                                        thickness: 1,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('number_of_questions').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: widget.activity.quizNumberOfQuestion?.toString() ?? 'Not set',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                ),
                                IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('duration').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: widget.activity.quizDuration?.toString() ?? 'Not set',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: ' minutes',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      VerticalDivider(
                                        width: 1,
                                        thickness: 1,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Padding(
                                          padding: const EdgeInsets.all(kSpacing),
                                          child: RichText(
                                            text: TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: ' ${AppHelper.translate('attempts_allowed').toTitleCase()} : ',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: widget.activity.quizNumberOfAttempt?.toString() ?? 'Not set',
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: kSpacing * 2),
                          if (widget.activity.quizInstruction != null && widget.activity.quizInstruction!.isNotEmpty) ...[
                            Text(
                              AppHelper.translate('instructions').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: kSpacing),
                            Container(
                              padding: EdgeInsets.all(kSpacing),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                ),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                widget.activity.quizInstruction!,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                          SizedBox(height: kSpacing * 2),
                          Text(
                            AppHelper.translate('settings').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: kSpacing),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(kSpacing),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppHelper.translate('randomize_questions').toTitleCase()}: ${widget.activity.quizRandomQuestion == true ? AppHelper.translate('yes').toSentenceCase() : AppHelper.translate('no').toSentenceCase()}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                SizedBox(height: kSpacing / 2),
                                Text(
                                  '${AppHelper.translate('question_timer').toTitleCase()}: ${widget.activity.quizQuestionTimer == true ? AppHelper.translate('enabled').toSentenceCase() : AppHelper.translate('disabled').toSentenceCase()}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                SizedBox(height: kSpacing / 2),
                                Text(
                                  '${AppHelper.translate('suspicious_protection').toTitleCase()}: ${widget.activity.quizSuspiciousProtection == true ? AppHelper.translate('enabled').toSentenceCase() : AppHelper.translate('disabled').toSentenceCase()}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                if (widget.activity.quizSuspiciousProtection == true)
                                  Text(
                                    '${AppHelper.translate('suspicious_tolerance').toTitleCase()}: ${widget.activity.quizSuspiciousTolerance ?? 'Not set'}',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(height: kSpacing * 2),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
