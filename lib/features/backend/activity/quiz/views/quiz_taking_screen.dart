// quiz_taking_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart'; // Added for Student Info
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
// Sesuaikan dengan import path di proyek Anda
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../components/crossword_question_quiz_start.dart';
import '../components/mcq_question_quiz_start.dart';
import '../components/subjective_question_quiz_start.dart';
import '../controllers/quiz_taking_controller.dart';

class QuizTakingScreen extends StatefulWidget {
  final String activityId;
  final String? quizResultId;
  final String classroomId;
  final String programId;
  final Function(QuizResultModel)? onQuizSubmitted;

  const QuizTakingScreen({
    super.key,
    required this.activityId,
    required this.quizResultId,
    required this.classroomId,
    required this.programId,
    this.onQuizSubmitted,
  });

  @override
  State<QuizTakingScreen> createState() => _QuizTakingScreenState();
}

class _QuizTakingScreenState extends State<QuizTakingScreen> with WidgetsBindingObserver {
  late final QuizTakingController controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = Get.put(
      QuizTakingController(
        activityId: widget.activityId,
        quizResultId: widget.quizResultId,
        classroomId: widget.classroomId,
        programId: widget.programId,
        context: context,
        onQuizSubmitted: widget.onQuizSubmitted,
      ),
      tag: widget.quizResultId ?? widget.activityId,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<QuizTakingController>(tag: widget.quizResultId ?? widget.activityId);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.detached) return;

    final isBackground = state == AppLifecycleState.hidden || state == AppLifecycleState.paused;

    if (isBackground) {
      if (controller.quiz.value?.quizSuspiciousProtection ?? false) {
        showCheatingNotification();
      }
    }
  }

  void showCheatingNotification() async {
    if (controller.warningDialogOpen.value) return;
    controller.warningDialogOpen.value = true;

    await AppModal.show(
      context: context,

      builder: (context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Container(
            padding: const EdgeInsets.all(24),
            margin: const EdgeInsets.all(kSpacing),
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.red.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(EvaIcons.alertTriangleOutline, size: 40, color: AppTheme.red),
                ),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("suspicious_activity_detected"),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  AppHelper.translate("leaving_app_prohibited"),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.red,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      controller.setSuspiciousAttempt();
                    },
                    child: Text(
                      AppHelper.translate("i_understand"),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    controller.warningDialogOpen.value = false;
  }

  /// Displays the Quiz Details Modal
  void _showQuizDetails() {
    final quiz = controller.quiz.value;
    if (quiz == null) return;

    // Logic for Question Count display
    final int configuredCount = quiz.quizNumberOfQuestion ?? 0;
    final int actualAddedCount = (quiz.quizQuestions ?? []).length;
    final int displayCount = actualAddedCount > configuredCount ? configuredCount : actualAddedCount;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6, // Slightly taller to accommodate user info
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // --- STUDENT INFO ---
                  _buildStudentInfo(context),
                  const SizedBox(height: 24),

                  // Title
                  Text(
                    quiz.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),

                  // Brief Description
                  if (quiz.briefDescription?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      quiz.briefDescription!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // --- STATS ROW ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _detailItem(context, AppHelper.translate("duration"), "${quiz.quizDuration} mins", EvaIcons.clockOutline, AppTheme.orange),
                        _detailItem(context, AppHelper.translate("pass_grade"), "${quiz.quizPassingGrade ?? 0}", EvaIcons.awardOutline, AppTheme.green),
                        _detailItem(context, AppHelper.translate("questions"), "$displayCount", EvaIcons.questionMarkCircleOutline, AppTheme.blue),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  Divider(color: Theme.of(context).dividerColor),
                  const SizedBox(height: 16),

                  // Instructions
                  if (quiz.quizInstruction?.isNotEmpty ?? false) ...[
                    Row(
                      children: [
                        Icon(EvaIcons.bookOpenOutline, size: 20, color: Theme.of(context).textTheme.titleMedium?.color),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("instructions"),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      quiz.quizInstruction!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const SizedBox(height: 40),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStudentInfo(BuildContext context) {
    // Access User Controller
    final userController = Get.find<UserController>();
    final user = userController.userData.value;

    if (user == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        // Avatar
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.deepBlue.withOpacity(0.1),
            border: Border.all(color: AppTheme.deepBlue.withOpacity(0.2)),
            image: (user.image != null && user.image!.isNotEmpty)
                ? DecorationImage(
                    image: NetworkImage(user.image!),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: (user.image == null || user.image!.isEmpty)
              ? Center(
                  child: Text(
                    (user.name ?? 'S').substring(0, 1).toUpperCase(),
                    style: TextStyle(
                      color: AppTheme.deepBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(width: 14),

        // Name & ID
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name ?? 'Student',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              //if (user.regId != null && user.regId!.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'ID: ${user.regId ?? '-'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailItem(BuildContext context, String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11)),
      ],
    );
  }

  Widget viewQuestion(QuestionModel question) {
    if (question.questionType == QuestionType.mcqMultipleAnswer || question.questionType == QuestionType.mcqSingleAnswer) {
      return McqQuestionQuizStart(controller: controller, question: question);
    } else if (question.questionType == QuestionType.crossWord) {
      return CrosswordQuestionQuizStart(controller: controller, question: question);
    } else if (question.questionType == QuestionType.subjective) {
      return SubjectiveQuestionQuizStart(controller: controller, question: question);
    }
    return const SizedBox();
  }

  // --- RIGHT SIDE SHEET (Overview) ---
  Widget questionsSideSheet(BuildContext sheetContext) {
    return Obx(
      () => Container(
        height: double.infinity,
        color: Theme.of(sheetContext).cardColor,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Row(
                children: [
                  Text(
                    AppHelper.translate("question_overview"),
                    style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: Icon(EvaIcons.close, color: Theme.of(sheetContext).iconTheme.color?.withOpacity(0.5)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Theme.of(sheetContext).dividerColor),

            // Grid
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(24),
                // This delegate forces exactly 5 columns
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5, // <--- SETS 5 COLUMNS
                  mainAxisSpacing: 12, // Vertical spacing between items
                  crossAxisSpacing: 12, // Horizontal spacing between items
                  childAspectRatio: 1, // 1.0 = Square items. < 1.0 = Tall, > 1.0 = Wide
                ),
                itemCount: (controller.activeQuizResult.value?.questions ?? []).length,
                itemBuilder: (context, index) {
                  final questionId = controller.activeQuizResult.value!.questions![index];
                  final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == questionId);

                  final isCurrent = controller.activePage.value == index;
                  final statusColor = getQuestionStatusColor(answer);
                  final isDark = Theme.of(sheetContext).brightness == Brightness.dark;

                  return InkWell(
                    onTap: () {
                      if (!(controller.activeQuizResult.value?.questionTimer ?? false)) {
                        controller.changePage(index);
                        Navigator.pop(sheetContext);
                      }
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      // Note: Width and Height are removed because GridView controls the size
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? Theme.of(context).primaryColor : (answer == null ? (isDark ? Colors.grey.shade800 : Colors.grey.shade100) : statusColor.withOpacity(0.1)),
                        borderRadius: BorderRadius.circular(16),
                        border: isCurrent ? null : Border.all(color: answer == null ? (isDark ? Colors.grey.shade700 : Colors.grey.shade300) : statusColor.withOpacity(0.3), width: 1),
                        boxShadow: isCurrent
                            ? [
                                BoxShadow(
                                  color: Theme.of(context).primaryColor.withOpacity(0.4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [],
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(color: isCurrent ? Colors.white : (answer == null ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600) : statusColor), fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Legend
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(sheetContext).scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: Theme.of(sheetContext).dividerColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildLegendPill(AppTheme.green, AppHelper.translate("done"), sheetContext),
                  _buildLegendPill(AppTheme.orange, AppHelper.translate("review"), sheetContext),
                  _buildLegendPill(Colors.grey.shade400, AppHelper.translate("left"), sheetContext),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendPill(Color color, String label, BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Color getQuestionStatusColor(QuizResultAnswerModel? answer) {
    if (answer == null) return Colors.grey.shade600;
    if (answer.inReview ?? false) return AppTheme.orange;
    if ((answer.mcqAnswer ?? []).isNotEmpty) return AppTheme.green;
    if ((answer.crosswordAnswer ?? []).isNotEmpty) return AppTheme.green;
    if ((answer.subjectiveAnswer ?? '') != '' || (answer.answerFile ?? '') != '') return AppTheme.green;
    return Colors.grey.shade600;
  }

  // --- BOTTOM BAR ---
  Widget buildBottomBar() {
    if ((controller.activeQuizResult.value?.questions ?? []).isEmpty || controller.quiz.value == null) {
      return const SizedBox(height: 60, child: LoadingAnimationWidget());
    }

    final activeQuestionId = controller.activeQuizResult.value!.questions![controller.activePage.value];
    final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == activeQuestionId);
    final isLastPage = controller.activePage.value + 1 >= (controller.activeQuizResult.value?.questions ?? []).length;
    final isFirstPage = controller.activePage.value == 0;
    final isReviewing = answer?.inReview ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final actionGradient = AppTheme.primaryGradient;

    return Container(
      padding: EdgeInsets.only(
        left: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 24,
        right: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 24,
        top: 12,
        // 12 adalah padding asli + padding dinamis dari system navigation bar Android
        bottom: 12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), offset: const Offset(0, -5), blurRadius: 20)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Tools (Review & Grid)
          Row(
            children: [
              _buildToolButton(
                icon: isReviewing ? EvaIcons.eye : EvaIcons.eyeOffOutline,
                isActive: isReviewing,
                activeColor: AppTheme.orange,
                onTap: controller.review,
                tooltip: AppHelper.translate("mark_for_review"),
              ),
              const SizedBox(width: 12),
              _buildToolButton(
                icon: EvaIcons.gridOutline,
                isActive: false,
                activeColor: AppTheme.deepBlue,
                onTap: () {
                  SideSheet.right(
                    context: context,
                    width: 320,
                    body: (sheetContext) => questionsSideSheet(sheetContext),
                  );
                },
                tooltip: AppHelper.translate("overview"),
              ),
            ],
          ),

          // Navigation
          Row(
            children: [
              if (!(controller.activeQuizResult.value?.questionTimer ?? false)) ...[
                if (!isFirstPage)
                  TextButton.icon(
                    onPressed: controller.previous,
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    icon: const Icon(EvaIcons.arrowIosBack, size: 18),
                    label: Text(AppHelper.translate("previous"), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(width: 8),
              ],

              // Main "Next/Finish" Button
              InkWell(
                onTap: isLastPage ? () => _showSubmitDialog() : controller.next,
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: actionGradient,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.blue.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isLastPage ? AppHelper.translate("finish") : AppHelper.translate("next"),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(isLastPage ? EvaIcons.checkmarkCircle2 : EvaIcons.arrowIosForward, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolButton({required IconData icon, required bool isActive, required Color activeColor, required VoidCallback onTap, String? tooltip}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: isActive ? activeColor.withOpacity(0.1) : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive ? activeColor.withOpacity(0.3) : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200),
              ),
            ),
            child: Icon(icon, color: isActive ? activeColor : (isDark ? Colors.grey.shade300 : Colors.grey.shade500), size: 22),
          ),
        ),
      ),
    );
  }

  Future<void> _showSubmitDialog() async {
    controller.submitAlertDialogOpen.value = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppTheme.green.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(EvaIcons.checkmarkCircle2, color: AppTheme.green),
            ),
            const SizedBox(width: 12),
            Text(
              AppHelper.translate('finish_quiz').toTitleCase(),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.titleLarge?.color),
            ),
          ],
        ),
        content: Text(
          AppHelper.translate('are_you_sure_want_finish_this_quiz').toTitleCase(),
          style: TextStyle(color: isDark ? Colors.grey.shade300 : Colors.grey.shade700, height: 1.5),
        ),
        actionsPadding: const EdgeInsets.all(20),
        actions: [
          TextButton(
            child: Text(
              AppHelper.translate('cancel').toSentenceCase(),
              style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontWeight: FontWeight.bold),
            ),
            onPressed: () => context.pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.green,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(AppHelper.translate('yes_submit').toSentenceCase()),
            onPressed: () {
              controller.submitQuiz();
              context.pop();
            },
          ),
        ],
      ),
    );
    controller.submitAlertDialogOpen.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !ResponsiveBuilder.isDesktop(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // --- APP BAR ACTIONS ---
    List<Widget> appBarActions = [
      // Timer Pill
      Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.red.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EvaIcons.clockOutline, size: 16, color: AppTheme.red),
              const SizedBox(width: 4),
              Obx(
                () => Text(
                  AppHelper.formatCountDown(
                    controller.activeQuizResult.value?.questionTimer ?? false ? controller.qDuration.value : controller.duration.value,
                  ),
                  style: const TextStyle(
                    color: AppTheme.red,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 8),

      // Details Button (Adaptive)
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          onTap: _showQuizDetails,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: isMobile ? const EdgeInsets.all(8) : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(isMobile ? 50 : 20),
              border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.infoOutline, size: 18, color: Theme.of(context).iconTheme.color),
                if (!isMobile) ...[
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("info"),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodySmall?.color),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ];

    return WillPopScope(
      onWillPop: () async => false,
      child: Obx(
        () => LoadingOverlay(
          isLoading: controller.loading.value,
          color: Theme.of(context).scaffoldBackgroundColor,
          progressIndicator: const LoadingAnimationWidget(),
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,

            // --- STANDARD APPBAR ---
            appBar: AppBar(
              backgroundColor: Theme.of(context).cardColor,
              elevation: 0,
              surfaceTintColor: Theme.of(context).cardColor,
              centerTitle: false,
              automaticallyImplyLeading: false,

              // Title: "Question X / Y"
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.deepBlue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(EvaIcons.questionMark, size: 18, color: AppTheme.deepBlue),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Q ${controller.activePage.value + 1} / ${(controller.activeQuizResult.value?.questions ?? []).length}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: Theme.of(context).textTheme.titleLarge?.color),
                      ),
                      //if (!isMobile)
                      Obx(() {
                        final question = controller.questionMap[controller.currentQuestion.value];
                        return Text(
                          QuestionModel.questionTypeText(question?.questionType) ?? '',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                        );
                      }),
                    ],
                  ),
                ],
              ),

              actions: appBarActions,

              // Bottom: Progress Bar
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: Obx(() {
                  bool isQuestionTimer = controller.activeQuizResult.value?.questionTimer ?? false;
                  int remainingSeconds = isQuestionTimer ? controller.qDuration.value : controller.duration.value;

                  // Total Seconds for Progress Calculation
                  double totalSeconds = (controller.quiz.value?.quizDuration ?? 0) * 60.0;
                  if (totalSeconds == 0) totalSeconds = 1;

                  double progressPercent;
                  if (isQuestionTimer) {
                    progressPercent = (1.0 - controller.qProgressValue.value);
                  } else {
                    progressPercent = remainingSeconds / totalSeconds;
                  }

                  // Dynamic Color Logic (Urgent if < 5 mins)
                  bool isUrgent = remainingSeconds < 300;
                  LinearGradient safeGradient = const LinearGradient(colors: [Color(0xFF2CBF6C), Color(0xFF6EDD30)]);
                  LinearGradient urgentGradient = LinearGradient(colors: [AppTheme.red, AppTheme.orange]);

                  return LinearPercentIndicator(
                    padding: EdgeInsets.zero,
                    linearGradient: isUrgent ? urgentGradient : safeGradient,
                    backgroundColor: Colors.transparent,
                    percent: progressPercent.clamp(0.0, 1.0),
                    lineHeight: 4,
                    animation: !isQuestionTimer,
                    animateFromLastPercent: !isQuestionTimer,
                  );
                }),
              ),
            ),

            // --- BODY ---
            body: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(), // <-- ADD THIS TO DISMISS KEYBOARD
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  vertical: kSpacing,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: PageView(
                      controller: controller.pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: (controller.activeQuizResult.value?.questions ?? []).map((questionId) {
                        final question = controller.questionMap[questionId];
                        if (question == null) return const Center(child: LoadingAnimationWidget());
                        return viewQuestion(question);
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),

            // --- BOTTOM NAVIGATION BAR ---
            bottomNavigationBar: buildBottomBar(),
          ),
        ),
      ),
    );
  }
}
