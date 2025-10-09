import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_management_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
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
        context: context,
      ),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'Not set';
    final dateTime = timestamp.toDate();
    return DateFormat('dd MMM yyyy, hh:mm a').format(dateTime);
  }

  @override
  void dispose() {
    Get.delete<QuizDetailController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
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
                  onPressed: () => context.pop(),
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
                    ? SizedBox(height: 120, child: LoadingAnimationWidget())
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
                          if (controller.user.value?.role == 'student') ...[
                            SizedBox(height: kSpacing * 2),
                            Obx(
                              () => controller.isFetchingQuizResults.value
                                  ? SizedBox(
                                      height: 120,
                                      child: LoadingAnimationWidget(),
                                    )
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (!controller.hasPendingOrInProgressQuiz() && controller.canStartQuiz.value)
                                          Align(
                                            alignment: Alignment.center,
                                            child: DynamicButton(
                                              onTap: () {
                                                controller.triggerStartQuiz();
                                              },
                                              builder: (isHovered) => Row(
                                                mainAxisSize: MainAxisSize.min,
                                                spacing: 5,
                                                children: [
                                                  Icon(EvaIcons.paperPlaneOutline, color: Colors.white, size: 20),
                                                  Text(
                                                    AppHelper.translate('start_quiz').toTitleCase(),
                                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                      fontWeight: FontWeight.w400,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              backgroundColor: Theme.of(context).colorScheme.primary,
                                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                              minimumSize: Size(40, 40),
                                              isLoading: controller.isLoading.value,
                                            ),
                                          ),
                                        SizedBox(height: kSpacing * 2),
                                        Text(
                                          AppHelper.translate('quiz_history').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        SizedBox(height: kSpacing),
                                        if (controller.quizResults.isEmpty)
                                          Text(
                                            AppHelper.translate('no_quiz_results').toSentenceCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          )
                                        else
                                          ListView.builder(
                                            shrinkWrap: true,
                                            physics: NeverScrollableScrollPhysics(),
                                            itemCount: controller.quizResults.length,
                                            itemBuilder: (context, index) {
                                              final result = controller.quizResults[index];
                                              return Container(
                                                margin: EdgeInsets.only(bottom: kSpacing),
                                                padding: EdgeInsets.all(kSpacing),
                                                decoration: BoxDecoration(
                                                  color: Theme.of(context).cardColor,
                                                  borderRadius: BorderRadius.circular(5),
                                                  border: Border.all(
                                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                                  ),
                                                ),
                                                child: ListTile(
                                                  contentPadding: EdgeInsets.zero,
                                                  title: Text(
                                                    'Attempt ${index + 1} - ${result.status?.name.toTitleCase() ?? "Unknown"}',
                                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                  subtitle: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    spacing: 4,
                                                    children: [
                                                      Text(
                                                        'Started: ${_formatTimestamp(result.startAt)}',
                                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w400,
                                                        ),
                                                      ),
                                                      if (result.finishAt != null)
                                                        Text(
                                                          'Finished: ${_formatTimestamp(result.finishAt)}',
                                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.w400,
                                                          ),
                                                        ),
                                                      if (result.status == QuizResultStatus.finish && (result.isValidated ?? false))
                                                        Text(
                                                          'Score: ${result.totalMark?.toStringAsFixed(1) ?? "N/A"} / ${result.maxMark?.toStringAsFixed(1) ?? "N/A"} (${result.markPercentage?.toStringAsFixed(1) ?? "N/A"}%)',
                                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.w400,
                                                          ),
                                                        ),
                                                      Text(
                                                        'Passing: ${result.status == QuizResultStatus.finish ? (!(result.isValidated ?? false) ? 'Need Validation' : (result.passingStatus == QuizResultPassingStatus.passed ? 'Passed' : 'Failed')) : 'N/A'}',
                                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w600,
                                                          fontStyle: FontStyle.italic,
                                                          color: result.status == QuizResultStatus.finish ? (!(result.isValidated ?? false) ? Colors.amber : (result.passingStatus == QuizResultPassingStatus.passed ? Colors.green : Colors.red)) : Theme.of(context).colorScheme.onSurface,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  trailing: (result.status == QuizResultStatus.pending || result.status == QuizResultStatus.progress)
                                                      ? DynamicButton(
                                                          onTap: () {
                                                            controller.triggerResumeQuiz(result.id);
                                                          },
                                                          builder: (isHovered) => Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            spacing: 5,
                                                            children: [
                                                              Icon(Icons.play_arrow, color: Colors.white, size: 20),
                                                              Text(
                                                                AppHelper.translate('resume').toTitleCase(),
                                                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                                  fontWeight: FontWeight.w400,
                                                                  color: Colors.white,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          backgroundColor: Colors.amber,
                                                          hoverColor: Colors.amber.withOpacity(0.8),
                                                          isLoading: controller.isLoading.value,
                                                        )
                                                      : null,
                                                ),
                                              );
                                            },
                                          ),
                                      ],
                                    ),
                            ),
                          ] else if (controller.user.value?.role == 'admin' || controller.user.value?.role == 'teacher') ...[
                            SizedBox(height: kSpacing * 2),
                            Align(
                              alignment: Alignment.center,
                              child: DynamicButton(
                                onTap: () => AppRoutes.pushGlobalScreen(
                                  child: QuizManagementScreen(activityId: widget.activity.id, classroomId: widget.classroomId, programId: widget.programId),
                                ),
                                builder: (isHovered) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 5,
                                  children: [
                                    Icon(EvaIcons.layersOutline, color: Colors.white, size: 20),
                                    Text(
                                      AppHelper.translate('manage_quiz_result').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                        fontWeight: FontWeight.w400,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                minimumSize: Size(40, 40),
                                isLoading: controller.isLoading.value,
                              ),
                            ),
                          ],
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
