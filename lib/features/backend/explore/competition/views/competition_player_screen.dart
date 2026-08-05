import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/competition_player_controller.dart';

class CompetitionPlayerScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionPlayerScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionPlayerScreen> createState() => _CompetitionPlayerScreenState();
}

class _CompetitionPlayerScreenState extends State<CompetitionPlayerScreen> {
  late final CompetitionPlayerController controller;

  final Color _primarySoft = const Color(0xFF6A82FB);
  final Color _redSoft = const Color(0xFFE56A63);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);

  // 🔹 Penambahan _textMain untuk mengatasi error
  Color get _textMain => Theme.of(context).colorScheme.onSurface;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionPlayerController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: widget.stageId,
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionPlayerController>(tag: widget.stageId);
    super.dispose();
  }

  String _formatTime(int totalSeconds) {
    int m = totalSeconds ~/ 60;
    int s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.questions.isEmpty) {
          return Center(
            child: Text('No questions deployed for this sector.', style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
          );
        }

        final currentQ = controller.questions[controller.currentIndex.value];

        return SafeArea(
          child: Column(
            children: [
              // 🔹 HUD HEADER
              _buildTacticalHUD(),

              // 🔹 QUESTION AREA
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Container(
                      margin: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _borderColor),
                        boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.all(32),
                              sliver: SliverList(
                                delegate: SliverChildListDelegate([
                                  // Question Type & Score Info
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                        child: Text(
                                          PublicQuestionModel.questionTypeText(currentQ.questionType) ?? 'Question',
                                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primarySoft, letterSpacing: 0.5),
                                        ),
                                      ),
                                      Text(
                                        '${currentQ.mark?.toInt() ?? 10} PTS',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 24),

                                  // Prompt / Question Text
                                  Text(
                                    currentQ.prompt ?? '',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.6, color: _isDark ? Colors.white : Colors.black87),
                                  ),
                                  const SizedBox(height: 40),

                                  // Answers Options
                                  _buildAnswerOptions(currentQ),
                                ]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 🔹 NAVIGATION CONTROLS
              _buildNavigationFooter(),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildTacticalHUD() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          // Abort Button
          InkWell(
            onTap: () => _showAbortWarning(context),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _redSoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
              child: Icon(Remix.close_line, color: _redSoft, size: 18),
            ),
          ),
          const SizedBox(width: 20),

          // Progress
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'DATA FRAGMENT',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 1.0),
                    ),
                    Text('${controller.currentIndex.value + 1} / ${controller.questions.length}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (controller.currentIndex.value + 1) / controller.questions.length,
                    minHeight: 4,
                    backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                    valueColor: AlwaysStoppedAnimation<Color>(_primarySoft),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),

          // Timer Neon
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _isDark ? Colors.black.withOpacity(0.3) : _primarySoft.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _primarySoft.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Icon(Remix.timer_line, size: 14, color: _primarySoft),
                const SizedBox(width: 6),
                Obx(
                  () => Text(
                    _formatTime(controller.timeRemaining.value),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _primarySoft, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerOptions(PublicQuestionModel question) {
    if (question.questionType == QuestionType.mcqSingleAnswer || question.questionType == QuestionType.mcqMultipleAnswer) {
      final options = question.mcqOptions ?? [];

      return Column(
        children: options.map((opt) {
          final isMultiple = question.questionType == QuestionType.mcqMultipleAnswer;
          final currentAns = controller.userAnswers[question.id];

          bool isSelected = false;
          if (isMultiple && currentAns is List) {
            isSelected = currentAns.contains(opt.id);
          } else if (!isMultiple && currentAns is String) {
            isSelected = currentAns == opt.id;
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: InkWell(
              onTap: () {
                if (isMultiple) {
                  controller.answerMultipleMcq(question.id, opt.id!);
                } else {
                  controller.answerSingleMcq(question.id, opt.id!);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: isSelected ? _primarySoft.withOpacity(0.08) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? _primarySoft.withOpacity(0.5) : _borderColor, width: 1.5),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: isMultiple ? BoxShape.rectangle : BoxShape.circle,
                        borderRadius: isMultiple ? BorderRadius.circular(4) : null,
                        color: isSelected ? _primarySoft : Colors.transparent,
                        border: Border.all(color: isSelected ? _primarySoft : Theme.of(context).dividerColor),
                      ),
                      child: isSelected ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        opt.text ?? '',
                        style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: _isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      );
    } else if (question.questionType == QuestionType.subjective) {
      return TextField(
        maxLines: 5,
        onChanged: (val) => controller.answerSubjective(question.id, val),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Enter your findings here...',
          hintStyle: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
          filled: true,
          fillColor: _isDark ? Colors.black.withOpacity(0.2) : _primarySoft.withOpacity(0.03),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
          ),
        ),
      );
    }

    return Text('Interface for ${PublicQuestionModel.questionTypeText(question.questionType)} is not supported yet.', style: const TextStyle(fontSize: 12, color: Colors.grey));
  }

  Widget _buildNavigationFooter() {
    final bool isFirst = controller.currentIndex.value == 0;
    final bool isLast = controller.currentIndex.value == controller.questions.length - 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: _cardBg,
        border: Border(top: BorderSide(color: _borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Prev Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
                foregroundColor: _primarySoft,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: _borderColor),
                ),
              ),
              onPressed: isFirst ? null : controller.previousQuestion,
              child: const Row(
                children: [
                  Icon(Remix.arrow_left_s_line, size: 16),
                  SizedBox(width: 6),
                  Text('PREV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                ],
              ),
            ),

            // Next / Submit Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isLast ? _primarySoft : (_isDark ? const Color(0xFF1E1E1E) : Colors.white),
                foregroundColor: isLast ? Colors.white : _primarySoft,
                elevation: isLast ? 4 : 0,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: isLast ? Colors.transparent : _borderColor),
                ),
              ),
              onPressed: () {
                if (isLast) {
                  _showSubmitWarning(context);
                } else {
                  controller.nextQuestion();
                }
              },
              child: Row(
                children: [
                  Text(isLast ? 'TRANSMIT' : 'NEXT', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                  const SizedBox(width: 6),
                  Icon(isLast ? Remix.send_plane_fill : Remix.arrow_right_s_line, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAbortWarning(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _redSoft.withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.error_warning_line, color: _redSoft, size: 40),
                const SizedBox(height: 16),
                const Text('ABORT MISSION?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  'All unsaved progress will be lost. Are you sure you want to disconnect?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textMain,
                          side: BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => ctx.pop(),
                        child: const Text('CANCEL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _redSoft,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          ctx.pop();
                          context.pop();
                        },
                        child: const Text('DISCONNECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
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

  void _showSubmitWarning(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _primarySoft.withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.radar_line, color: _primarySoft, size: 40),
                const SizedBox(height: 16),
                const Text('TRANSMIT DATA?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  'Ensure all fragments are answered. Once transmitted, you cannot return to this terminal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textMain,
                          side: BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => ctx.pop(),
                        child: const Text('REVIEW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Obx(
                        () => ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primarySoft,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: controller.isSubmitting.value
                              ? null
                              : () {
                                  ctx.pop();
                                  controller.submitExam(context);
                                },
                          child: controller.isSubmitting.value ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('CONFIRM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                      ),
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
}
