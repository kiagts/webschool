import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

import '../controllers/exam_monitor_controller.dart';

enum ExamQuestionStatFilter {
  all,
  mostCorrect,
  mostWrong,
  mostSkipped,
}

/// Model statistik per butir soal untuk Online Exam (setara QuizQuestionStatItem)
class ExamQuestionStatItem {
  final int number;
  final String questionId;
  final QuestionModel? question;
  final String previewSnippet;
  final double maxMark;
  final int totalAttempts;
  final int correctCount;
  final int partialCount;
  final int wrongCount;
  final int skippedCount;
  final Map<dynamic, int> optionSelectionCounts;

  ExamQuestionStatItem({
    required this.number,
    required this.questionId,
    this.question,
    required this.previewSnippet,
    required this.maxMark,
    required this.totalAttempts,
    required this.correctCount,
    required this.partialCount,
    required this.wrongCount,
    required this.skippedCount,
    required this.optionSelectionCounts,
  });

  double get correctRate => totalAttempts > 0 ? (correctCount / totalAttempts) * 100.0 : 0.0;

  double get wrongRate => totalAttempts > 0 ? ((wrongCount + partialCount) / totalAttempts) * 100.0 : 0.0;

  double get skippedRate => totalAttempts > 0 ? (skippedCount / totalAttempts) * 100.0 : 0.0;

  String get difficultyCode {
    if (totalAttempts == 0) return 'unanswered';
    if (correctRate >= 75.0) return 'easy';
    if (correctRate >= 45.0) return 'medium';
    return 'hard';
  }

  String get difficultyLabel => AppHelper.translate(difficultyCode);
}

class ExamQuestionStatisticScreen extends StatefulWidget {
  final ExamMonitorController controller;
  final String? initialClassId;
  final List<QuestionModel>? preloadedQuestions;

  const ExamQuestionStatisticScreen({
    super.key,
    required this.controller,
    this.initialClassId,
    this.preloadedQuestions,
  });

  /// Helper untuk mengekstrak teks ringkas dari QuestionModel (prompt & questionContent)
  static String extractQuestionPlainText(
    QuestionModel? question, {
    required int number,
  }) {
    if (question == null) {
      return '${AppHelper.translate('question_item')} #$number';
    }

    final parts = <String>[];
    if (question.prompt != null && question.prompt!.trim().isNotEmpty) {
      parts.add(question.prompt!.trim());
    }

    final contents = question.questionContent ?? const [];
    for (final c in contents) {
      if (c is Map && c['type'] == 'text') {
        final textData = (c['data'] ?? '').toString().trim();
        if (textData.isNotEmpty) {
          parts.add(textData);
        }
      }
    }

    if (parts.isNotEmpty) {
      final clean = parts.join(' ').replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'[*_`#~\[\]]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isNotEmpty) {
        return '${AppHelper.translate('question')} #$number: $clean';
      }
    }

    final opts = (question.mcqOptions ?? const []).map((o) => (o.text ?? '').trim()).where((s) => s.isNotEmpty).join(' / ');
    if (opts.isNotEmpty) {
      return '${AppHelper.translate('question')} #$number ($opts)';
    }

    return '${AppHelper.translate('question_item')} #$number';
  }

  @override
  State<ExamQuestionStatisticScreen> createState() => _ExamQuestionStatisticScreenState();
}

class _ExamQuestionStatisticScreenState extends State<ExamQuestionStatisticScreen> {
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  ExamQuestionStatFilter _selectedFilter = ExamQuestionStatFilter.all;
  bool _onlyFinishedSubmissions = true;
  String _selectedClassId = 'all';
  String _searchQuery = '';

  bool _isLoadingQuestions = true;
  bool _isLoadingResults = true;

  final Map<String, QuestionModel> _questionById = {};
  final List<String> _orderedQuestionIds = [];
  final Map<String, List<ExamResultModel>> _resultsByClass = {};
  final Map<String, StreamSubscription<List<ExamResultModel>>> _classSubs = {};

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => _isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get _cardBg => _isDark ? const Color(0xFF1E293B) : Colors.white;
  Color get _borderColor => _isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get _textMain => _isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get _textSub => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  Color get _indigo => const Color(0xFF6366F1);
  Color get _emerald => const Color(0xFF10B981);
  Color get _rose => const Color(0xFFF43F5E);
  Color get _amber => const Color(0xFFF59E0B);
  Color get _slate => const Color(0xFF94A3B8);

  /// Kelas yang berhak dilihat oleh Guru Mapel (`hasAcademicRights`) atau Admin/Principal (`isAdmin`)
  List<dynamic> get _allowedClasses {
    final all = widget.controller.monitoredClasses;
    if (widget.controller.isAdmin) return all;
    return all.where((c) => widget.controller.hasAcademicRights(c.id ?? '')).toList();
  }

  bool get _hasAccess => widget.controller.isAdmin || _allowedClasses.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final allowed = _allowedClasses;
    if (widget.initialClassId != null && allowed.any((c) => c.id == widget.initialClassId)) {
      _selectedClassId = widget.initialClassId!;
    } else if (allowed.length == 1) {
      _selectedClassId = allowed.first.id ?? 'all';
    } else {
      _selectedClassId = 'all';
    }

    _initializeData();
  }

  Future<void> _initializeData() async {
    if (!_hasAccess) {
      if (mounted) {
        setState(() {
          _isLoadingQuestions = false;
          _isLoadingResults = false;
        });
      }
      return;
    }

    // 1. Muat daftar QuestionModel dari Firestore (dbRefs.questionRef)
    await _loadExamQuestionsFromFirestore();

    // 2. Berlangganan stream hasil ujian untuk setiap kelas yang diampu
    final classes = _allowedClasses;
    if (classes.isEmpty) {
      if (mounted) setState(() => _isLoadingResults = false);
      return;
    }

    int loadedClassCount = 0;
    for (final cls in classes) {
      final String cid = cls.id ?? '';
      if (cid.isEmpty) continue;

      final sub = widget.controller
          .streamClassExamResults(cid)
          .listen(
            (results) async {
              _resultsByClass[cid] = results;
              loadedClassCount++;

              // Jika ada questionId pada ExamResultModel yang belum terambil (misal random pool), ambil dari Firestore
              final Set<String> missingIds = {};
              for (final r in results) {
                for (final qItem in r.questions) {
                  final String qId = qItem is String ? qItem : (qItem is Map ? (qItem['id'] ?? qItem['questionId'] ?? '').toString() : '');
                  if (qId.isNotEmpty && !_questionById.containsKey(qId)) {
                    missingIds.add(qId);
                  }
                  if (qId.isNotEmpty && !_orderedQuestionIds.contains(qId)) {
                    _orderedQuestionIds.add(qId);
                  }
                }
                for (final ans in r.answers) {
                  if (ans.questionId.isNotEmpty && !_questionById.containsKey(ans.questionId)) {
                    missingIds.add(ans.questionId);
                  }
                  if (ans.questionId.isNotEmpty && !_orderedQuestionIds.contains(ans.questionId)) {
                    _orderedQuestionIds.add(ans.questionId);
                  }
                }
              }

              if (missingIds.isNotEmpty) {
                try {
                  final extraQuestions = await FirebaseService.getItemsByListId<QuestionModel>(
                    collectionRef: _dbRefs.questionRef,
                    listIds: missingIds.toList(),
                    fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
                  );
                  for (final q in extraQuestions) {
                    if (q.id.isNotEmpty) {
                      _questionById[q.id] = q;
                    }
                  }
                } catch (e) {
                  debugPrint('Error fetching extra exam questions: $e');
                }
              }

              if (mounted) {
                setState(() {
                  if (loadedClassCount >= 1) {
                    _isLoadingResults = false;
                  }
                });
              }
            },
            onError: (_) {
              if (mounted) setState(() => _isLoadingResults = false);
            },
          );
      _classSubs[cid] = sub;
    }
  }

  Future<void> _loadExamQuestionsFromFirestore() async {
    try {
      if (widget.preloadedQuestions != null && widget.preloadedQuestions!.isNotEmpty) {
        for (final q in widget.preloadedQuestions!) {
          if (q.id.isNotEmpty) {
            _questionById[q.id] = q;
            if (!_orderedQuestionIds.contains(q.id)) {
              _orderedQuestionIds.add(q.id);
            }
          }
        }
      }

      final rawExamQuestions = widget.controller.exam.value?.questions ?? const [];
      final List<String> idsToFetch = [];

      for (final item in rawExamQuestions) {
        if (item is QuestionModel) {
          if (item.id.isNotEmpty) {
            _questionById[item.id] = item;
            if (!_orderedQuestionIds.contains(item.id)) {
              _orderedQuestionIds.add(item.id);
            }
          }
        } else if (item is String && item.trim().isNotEmpty) {
          final id = item.trim();
          if (!_orderedQuestionIds.contains(id)) {
            _orderedQuestionIds.add(id);
          }
          if (!_questionById.containsKey(id)) {
            idsToFetch.add(id);
          }
        } else if (item is Map) {
          final id = (item['id'] ?? item['questionId'] ?? '').toString().trim();
          if (id.isNotEmpty) {
            if (!_orderedQuestionIds.contains(id)) {
              _orderedQuestionIds.add(id);
            }
            if (!_questionById.containsKey(id)) {
              idsToFetch.add(id);
            }
          }
        }
      }

      if (idsToFetch.isNotEmpty) {
        final fetchedQuestions = await FirebaseService.getItemsByListId<QuestionModel>(
          collectionRef: _dbRefs.questionRef,
          listIds: idsToFetch,
          fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
        );
        for (final q in fetchedQuestions) {
          if (q.id.isNotEmpty) {
            _questionById[q.id] = q;
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading exam questions from Firestore: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingQuestions = false);
      }
    }
  }

  @override
  void dispose() {
    for (final sub in _classSubs.values) {
      sub.cancel();
    }
    _classSubs.clear();
    super.dispose();
  }

  List<ExamResultModel> get _activeResults {
    final List<ExamResultModel> combined = [];
    if (_selectedClassId == 'all') {
      for (final cls in _allowedClasses) {
        final cid = cls.id ?? '';
        final list = _resultsByClass[cid];
        if (list != null) combined.addAll(list);
      }
    } else {
      final list = _resultsByClass[_selectedClassId];
      if (list != null) combined.addAll(list);
    }

    if (_onlyFinishedSubmissions) {
      return combined
          .where(
            (r) => r.status == ExamResultStatus.submitted || r.status == ExamResultStatus.auto_submitted,
          )
          .toList();
    }

    return combined.where((r) => r.status != ExamResultStatus.pending).toList();
  }

  /// Menghitung statistik per butir soal dari hasil ujian (`ExamResultModel`)
  /// beserta distribusi opsi jawaban (`optionSelectionCounts`) dari `QuestionModel`.
  List<ExamQuestionStatItem> _computeExamQuestionStatistics() {
    final results = _activeResults;
    if (_orderedQuestionIds.isEmpty) return const [];

    final List<ExamQuestionStatItem> statItems = [];

    for (int idx = 0; idx < _orderedQuestionIds.length; idx++) {
      final qId = _orderedQuestionIds[idx];
      final qModel = _questionById[qId];

      int attemptsCount = 0;
      int correct = 0;
      int partial = 0;
      int wrong = 0;
      int skipped = 0;
      double detectedMaxMark = (qModel?.mark ?? 1).toDouble();
      final Map<dynamic, int> optionCounts = {};

      if (qModel != null) {
        for (final opt in (qModel.mcqOptions ?? const [])) {
          optionCounts[opt.id] = 0;
        }
      }

      for (final res in results) {
        final bool assignedToStudent =
            res.questions.isEmpty ||
            res.questions.any((item) {
              if (item is String) return item == qId;
              if (item is Map) {
                return (item['id'] ?? item['questionId']) == qId;
              }
              return false;
            }) ||
            res.answers.any((a) => a.questionId == qId);

        if (!assignedToStudent) continue;
        attemptsCount++;

        ExamResultAnswerModel? ans;
        for (final a in res.answers) {
          if (a.questionId == qId) {
            ans = a;
            break;
          }
        }

        if (ans != null && ans.maxMark > 0) {
          detectedMaxMark = ans.maxMark;
        }

        final bool hasAnswered = ans != null && (ans.mcqAnswer.isNotEmpty || ans.subjectiveAnswer.trim().isNotEmpty || ans.answerFile.trim().isNotEmpty || ans.crosswordAnswer.isNotEmpty);

        if (!hasAnswered) {
          skipped++;
          continue;
        }

        for (final picked in ans.mcqAnswer) {
          optionCounts[picked] = (optionCounts[picked] ?? 0) + 1;
        }

        if (ans.isCorrect || (ans.maxMark > 0 && ans.mark >= ans.maxMark)) {
          correct++;
        } else if (ans.mark > 0 && ans.mark < ans.maxMark) {
          partial++;
        } else {
          wrong++;
        }
      }

      final String snippet = ExamQuestionStatisticScreen.extractQuestionPlainText(
        qModel,
        number: idx + 1,
      );

      statItems.add(
        ExamQuestionStatItem(
          number: idx + 1,
          questionId: qId,
          question: qModel,
          previewSnippet: snippet,
          maxMark: detectedMaxMark,
          totalAttempts: attemptsCount,
          correctCount: correct,
          partialCount: partial,
          wrongCount: wrong,
          skippedCount: skipped,
          optionSelectionCounts: optionCounts,
        ),
      );
    }

    return statItems;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final exam = widget.controller.exam.value;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: _cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Remix.arrow_left_line, color: _textMain, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('exam_question_item_analysis'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _textMain,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            if (exam != null)
              Text(
                exam.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _textSub,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(
                () => _onlyFinishedSubmissions = !_onlyFinishedSubmissions,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _onlyFinishedSubmissions ? _indigo.withOpacity(0.1) : _scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _onlyFinishedSubmissions ? _indigo.withOpacity(0.35) : _borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _onlyFinishedSubmissions ? Remix.filter_3_fill : Remix.filter_3_line,
                      size: 13,
                      color: _onlyFinishedSubmissions ? _indigo : _textSub,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _onlyFinishedSubmissions ? AppHelper.translate('finished_only') : AppHelper.translate('all_participants'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _onlyFinishedSubmissions ? _indigo : _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderColor),
        ),
      ),
      body: !_hasAccess
          ? _buildUnauthorizedState()
          : (_isLoadingQuestions || _isLoadingResults)
          ? const Center(child: LoadingAnimationWidget())
          : Builder(
              builder: (context) {
                final allStats = _computeExamQuestionStatistics();
                final filteredStats = _getFilteredAndSortedStats(allStats);

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            16,
                            16,
                            40,
                          ),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              if (_allowedClasses.length > 1) ...[
                                _buildClassFilterBar(),
                                const SizedBox(height: 12),
                              ],
                              if (allStats.isEmpty)
                                _buildEmptyState()
                              else ...[
                                _buildAnalyticsHeroCard(
                                  allStats,
                                  isDesktop,
                                ),
                                const SizedBox(height: 12),
                                _buildTopHighlightsRow(allStats, isDesktop),
                                const SizedBox(height: 16),
                                _buildFilterAndSearchBar(allStats.length),
                                const SizedBox(height: 14),
                                ...List.generate(
                                  filteredStats.length,
                                  (idx) => _buildQuestionStatCard(
                                    filteredStats[idx],
                                    displayOrder: idx + 1,
                                  ),
                                ),
                              ],
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildClassFilterBar() {
    final classes = _allowedClasses;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                '${AppHelper.translate('all_assigned_classes')} (${classes.length})',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: _selectedClassId == 'all' ? FontWeight.w600 : FontWeight.w500,
                  color: _selectedClassId == 'all' ? Colors.white : _textSub,
                ),
              ),
              selected: _selectedClassId == 'all',
              selectedColor: _indigo,
              backgroundColor: _cardBg,
              side: BorderSide(
                color: _selectedClassId == 'all' ? _indigo : _borderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _selectedClassId = 'all'),
            ),
          ),
          ...classes.map((cls) {
            final String cid = cls.id ?? '';
            final String cname = cls.name ?? AppHelper.translate('classroom');
            final bool selected = _selectedClassId == cid;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  cname,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? Colors.white : _textSub,
                  ),
                ),
                selected: selected,
                selectedColor: _indigo,
                backgroundColor: _cardBg,
                side: BorderSide(color: selected ? _indigo : _borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _selectedClassId = cid),
              ),
            );
          }),
        ],
      ),
    );
  }

  List<ExamQuestionStatItem> _getFilteredAndSortedStats(
    List<ExamQuestionStatItem> allStats,
  ) {
    var list = allStats.where((item) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      final extractedText = item.previewSnippet.toLowerCase();
      final optionsText = (item.question?.mcqOptions ?? const []).map((o) => (o.text ?? '').toLowerCase()).join(' ');
      return extractedText.contains(q) || optionsText.contains(q) || item.questionId.toLowerCase().contains(q);
    }).toList();

    switch (_selectedFilter) {
      case ExamQuestionStatFilter.all:
        list.sort((a, b) => a.number.compareTo(b.number));
        break;
      case ExamQuestionStatFilter.mostCorrect:
        list.sort((a, b) {
          final cmp = b.correctCount.compareTo(a.correctCount);
          return cmp != 0 ? cmp : b.correctRate.compareTo(a.correctRate);
        });
        break;
      case ExamQuestionStatFilter.mostWrong:
        list.sort((a, b) {
          final bWrong = b.wrongCount + b.partialCount;
          final aWrong = a.wrongCount + a.partialCount;
          final cmp = bWrong.compareTo(aWrong);
          return cmp != 0 ? cmp : b.wrongRate.compareTo(a.wrongRate);
        });
        break;
      case ExamQuestionStatFilter.mostSkipped:
        list.sort((a, b) {
          final cmp = b.skippedCount.compareTo(a.skippedCount);
          return cmp != 0 ? cmp : b.skippedRate.compareTo(a.skippedRate);
        });
        break;
    }
    return list;
  }

  // ── 1. CATCHY & USER-FRIENDLY ANALYTICS CARD (SAMA DENGAN QUIZ STATISTIC) ──
  Widget _buildAnalyticsHeroCard(
    List<ExamQuestionStatItem> stats,
    bool isDesktop,
  ) {
    int totalCorrect = 0;
    int totalWrong = 0;
    int totalSkipped = 0;

    int easyCount = 0;
    int mediumCount = 0;
    int hardCount = 0;

    for (final s in stats) {
      totalCorrect += s.correctCount;
      totalWrong += (s.wrongCount + s.partialCount);
      totalSkipped += s.skippedCount;

      if (s.difficultyCode == 'easy') {
        easyCount++;
      } else if (s.difficultyCode == 'medium') {
        mediumCount++;
      } else if (s.difficultyCode == 'hard') {
        hardCount++;
      }
    }

    final grandTotal = math.max(1, totalCorrect + totalWrong + totalSkipped);
    final overallAccuracy = (totalCorrect / grandTotal) * 100.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.donut_chart_line, size: 16, color: _indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${AppHelper.translate('question_accuracy_and_difficulty_summary')} (${_activeResults.length} ${AppHelper.translate('participants')})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              Text(
                '${stats.length} ${AppHelper.translate('items')}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 5,
                  child: _buildDonutAndAnswerBreakdown(
                    overallAccuracy: overallAccuracy,
                    totalCorrect: totalCorrect,
                    totalWrong: totalWrong,
                    totalSkipped: totalSkipped,
                  ),
                ),
                Container(
                  width: 1,
                  height: 84,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  color: _borderColor,
                ),
                Expanded(
                  flex: 5,
                  child: _buildDifficultyDistributionGraph(
                    totalQuestions: stats.length,
                    easyCount: easyCount,
                    mediumCount: mediumCount,
                    hardCount: hardCount,
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDonutAndAnswerBreakdown(
                  overallAccuracy: overallAccuracy,
                  totalCorrect: totalCorrect,
                  totalWrong: totalWrong,
                  totalSkipped: totalSkipped,
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 12),
                _buildDifficultyDistributionGraph(
                  totalQuestions: stats.length,
                  easyCount: easyCount,
                  mediumCount: mediumCount,
                  hardCount: hardCount,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDonutAndAnswerBreakdown({
    required double overallAccuracy,
    required int totalCorrect,
    required int totalWrong,
    required int totalSkipped,
  }) {
    final total = math.max(1, totalCorrect + totalWrong + totalSkipped);
    return Row(
      children: [
        SizedBox(
          width: 72,
          height: 72,
          child: CustomPaint(
            painter: _ExamQuestionDonutPainter(
              correctFrac: totalCorrect / total,
              wrongFrac: totalWrong / total,
              skippedFrac: totalSkipped / total,
              emerald: _emerald,
              rose: _rose,
              slate: _slate.withOpacity(0.35),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${overallAccuracy.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                  Text(
                    AppHelper.translate('accuracy'),
                    style: TextStyle(
                      fontSize: 8.5,
                      color: _textSub,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('participant_response_distribution'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSub,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: [
                      if (totalCorrect > 0)
                        Expanded(
                          flex: totalCorrect,
                          child: Container(color: _emerald),
                        ),
                      if (totalWrong > 0)
                        Expanded(
                          flex: totalWrong,
                          child: Container(color: _rose),
                        ),
                      if (totalSkipped > 0 || total == 0)
                        Expanded(
                          flex: math.max(1, totalSkipped),
                          child: Container(color: _slate.withOpacity(0.4)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _buildMiniStatLine(
                    AppHelper.translate('correct'),
                    '$totalCorrect',
                    _emerald,
                  ),
                  _buildMiniStatLine(
                    AppHelper.translate('wrong'),
                    '$totalWrong',
                    _rose,
                  ),
                  _buildMiniStatLine(
                    AppHelper.translate('skipped'),
                    '$totalSkipped',
                    _slate,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyDistributionGraph({
    required int totalQuestions,
    required int easyCount,
    required int mediumCount,
    required int hardCount,
  }) {
    final safeMax = math.max(1, totalQuestions);
    final items = [
      {
        'label': AppHelper.translate('easy_gte_75'),
        'count': easyCount,
        'color': _emerald,
      },
      {
        'label': AppHelper.translate('medium_45_74'),
        'count': mediumCount,
        'color': _amber,
      },
      {
        'label': AppHelper.translate('hard_lt_45'),
        'count': hardCount,
        'color': _rose,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('question_difficulty_composition'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
          ),
        ),
        const SizedBox(height: 8),
        ...items.map((item) {
          final cnt = item['count'] as int;
          final color = item['color'] as Color;
          final ratio = (cnt / safeMax).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    item['label'] as String,
                    style: TextStyle(fontSize: 10.5, color: _textSub),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 5.5,
                      backgroundColor: _borderColor.withOpacity(0.5),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 48,
                  child: Text(
                    '$cnt ${AppHelper.translate('questions_unit')}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMiniStatLine(String label, String val, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label: ',
          style: TextStyle(fontSize: 11, color: _textSub),
        ),
        Text(
          val,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textMain,
          ),
        ),
      ],
    );
  }

  // ── 2. THREE HIGHLIGHT CARDS (SHOWING QUESTION PREVIEW) ───────────────────
  Widget _buildTopHighlightsRow(
    List<ExamQuestionStatItem> stats,
    bool isDesktop,
  ) {
    final byCorrect = [...stats]..sort((a, b) => b.correctCount.compareTo(a.correctCount));
    final byWrong = [...stats]
      ..sort(
        (a, b) => (b.wrongCount + b.partialCount).compareTo(
          a.wrongCount + a.partialCount,
        ),
      );
    final bySkipped = [...stats]..sort((a, b) => b.skippedCount.compareTo(a.skippedCount));

    final topCorrect = byCorrect.first;
    final topWrong = byWrong.first;
    final topSkipped = bySkipped.first;

    final cards = [
      _buildHighlightCard(
        title: AppHelper.translate('most_answered_correctly'),
        questionPreview: topCorrect.previewSnippet,
        metricText: '${topCorrect.correctCount}/${topCorrect.totalAttempts} ${AppHelper.translate('correct').toLowerCase()} (${topCorrect.correctRate.toStringAsFixed(0)}%)',
        icon: Remix.checkbox_circle_line,
        color: _emerald,
        isSelected: _selectedFilter == ExamQuestionStatFilter.mostCorrect,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == ExamQuestionStatFilter.mostCorrect ? ExamQuestionStatFilter.all : ExamQuestionStatFilter.mostCorrect;
        }),
      ),
      _buildHighlightCard(
        title: AppHelper.translate('most_answered_wrongly'),
        questionPreview: topWrong.previewSnippet,
        metricText: '${topWrong.wrongCount + topWrong.partialCount}/${topWrong.totalAttempts} ${AppHelper.translate('wrong').toLowerCase()} (${topWrong.wrongRate.toStringAsFixed(0)}%)',
        icon: Remix.close_circle_line,
        color: _rose,
        isSelected: _selectedFilter == ExamQuestionStatFilter.mostWrong,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == ExamQuestionStatFilter.mostWrong ? ExamQuestionStatFilter.all : ExamQuestionStatFilter.mostWrong;
        }),
      ),
      _buildHighlightCard(
        title: AppHelper.translate('most_skipped_or_blank'),
        questionPreview: topSkipped.previewSnippet,
        metricText: '${topSkipped.skippedCount}/${topSkipped.totalAttempts} ${AppHelper.translate('skipped').toLowerCase()} (${topSkipped.skippedRate.toStringAsFixed(0)}%)',
        icon: Remix.skip_forward_line,
        color: _amber,
        isSelected: _selectedFilter == ExamQuestionStatFilter.mostSkipped,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == ExamQuestionStatFilter.mostSkipped ? ExamQuestionStatFilter.all : ExamQuestionStatFilter.mostSkipped;
        }),
      ),
    ];

    if (isDesktop) {
      return Row(
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 10),
          Expanded(child: cards[1]),
          const SizedBox(width: 10),
          Expanded(child: cards[2]),
        ],
      );
    }

    return Column(
      children: [
        cards[0],
        const SizedBox(height: 8),
        cards[1],
        const SizedBox(height: 8),
        cards[2],
      ],
    );
  }

  Widget _buildHighlightCard({
    required String title,
    required String questionPreview,
    required String metricText,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : _borderColor,
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _textMain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        metricText,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    questionPreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: _textSub),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 3. FILTER CHIPS & SEARCH BAR ──────────────────────────────────────────
  Widget _buildFilterAndSearchBar(int totalQuestions) {
    final filters = [
      {
        'val': ExamQuestionStatFilter.all,
        'label': '${AppHelper.translate('all_questions')} ($totalQuestions)',
      },
      {
        'val': ExamQuestionStatFilter.mostCorrect,
        'label': AppHelper.translate('most_correct'),
      },
      {
        'val': ExamQuestionStatFilter.mostWrong,
        'label': AppHelper.translate('most_wrong'),
      },
      {
        'val': ExamQuestionStatFilter.mostSkipped,
        'label': AppHelper.translate('most_skipped'),
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 38,
          child: TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            style: TextStyle(fontSize: 12, color: _textMain),
            decoration: InputDecoration(
              hintText: AppHelper.translate('search_question_or_option_hint'),
              hintStyle: TextStyle(fontSize: 12, color: _textSub),
              prefixIcon: Icon(Remix.search_line, size: 15, color: _textSub),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _indigo),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: filters.map((f) {
              final val = f['val'] as ExamQuestionStatFilter;
              final selected = _selectedFilter == val;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    f['label'] as String,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? Colors.white : _textSub,
                    ),
                  ),
                  selected: selected,
                  selectedColor: _indigo,
                  backgroundColor: _cardBg,
                  side: BorderSide(color: selected ? _indigo : _borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedFilter = val),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ── 4. MINIMALIST QUESTION BREAKDOWN CARD (MENAMPILKAN QUESTION CONTENT & OPTIONS) ──
  Widget _buildQuestionStatCard(
    ExamQuestionStatItem stat, {
    required int displayOrder,
  }) {
    final q = stat.question;
    final total = math.max(1, stat.totalAttempts);
    final cRatio = (stat.correctCount / total).clamp(0.0, 1.0);
    final wRatio = ((stat.wrongCount + stat.partialCount) / total).clamp(0.0, 1.0);
    final sRatio = (stat.skippedCount / total).clamp(0.0, 1.0);

    Color diffColor = _emerald;
    if (stat.difficultyCode == 'medium') diffColor = _amber;
    if (stat.difficultyCode == 'hard') diffColor = _rose;
    if (stat.difficultyCode == 'unanswered') diffColor = _textSub;

    final String qTypeLabel = q != null
        ? (QuestionModel.questionTypeText(q.questionType) ??
              q.questionType
                  .toString()
                  .split('.')
                  .last
                  .replaceAllMapped(
                    RegExp(r'([A-Z])'),
                    (match) => ' ${match.group(0)}',
                  )
                  .trim()
                  .capitalizeFirst ??
              AppHelper.translate('question'))
        : '${AppHelper.translate('question_item')} #${stat.number}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Clean Minimalist Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        '#$displayOrder',
                        style: TextStyle(
                          color: _textMain,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$qTypeLabel  •  ${stat.maxMark.toStringAsFixed(0)} ${AppHelper.translate('points')}  •  ${AppHelper.translate('appeared')} ${stat.totalAttempts}x',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSub,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      stat.difficultyLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: diffColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 5,
                    child: Row(
                      children: [
                        if (cRatio > 0)
                          Expanded(
                            flex: math.max(1, (cRatio * 1000).round()),
                            child: Container(color: _emerald),
                          ),
                        if (wRatio > 0)
                          Expanded(
                            flex: math.max(1, (wRatio * 1000).round()),
                            child: Container(color: _rose),
                          ),
                        if (sRatio > 0)
                          Expanded(
                            flex: math.max(1, (sRatio * 1000).round()),
                            child: Container(color: _slate.withOpacity(0.35)),
                          ),
                        if (stat.totalAttempts == 0) Expanded(child: Container(color: _borderColor)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _buildSimpleStatText(
                      '${AppHelper.translate('correct')} ${stat.correctCount} (${stat.correctRate.toStringAsFixed(0)}%)',
                      _emerald,
                    ),
                    _buildSimpleStatText(
                      '${AppHelper.translate('wrong')} ${stat.wrongCount + stat.partialCount} (${stat.wrongRate.toStringAsFixed(0)}%)',
                      _rose,
                    ),
                    _buildSimpleStatText(
                      '${AppHelper.translate('skipped')} ${stat.skippedCount} (${stat.skippedRate.toStringAsFixed(0)}%)',
                      _textSub,
                    ),
                  ],
                ),
              ],
            ),
          ),

          Divider(height: 1, color: _borderColor),

          // Question Content & Options (Identik dengan QuizQuestionStatisticScreen)
          Padding(
            padding: const EdgeInsets.all(16),
            child: q != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ViewQuestionContent(question: q),
                      const SizedBox(height: 14),
                      Divider(color: _borderColor, height: 1),
                      const SizedBox(height: 14),
                      if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) _buildMcqOptionsWithStats(stat, q),
                      if (q.questionType == QuestionType.crossWord) _buildCrosswordAnswerInfo(q),
                      if (q.questionType == QuestionType.subjective) _buildSubjectiveAnswerInfo(q),
                      if (q.explanation != null && q.explanation!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Divider(color: _borderColor, height: 1),
                        const SizedBox(height: 12),
                        Text(
                          AppHelper.translate('explanation').toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _textSub,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: MarkdownBody(
                            data: q.explanation!,
                            styleSheet: MarkdownStyleSheet(
                              p: TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                color: _textMain,
                              ),
                            ),
                            builders: {
                              'latex': LatexElementBuilder(),
                            },
                            extensionSet: md.ExtensionSet(
                              [LatexBlockSyntax()],
                              [LatexInlineSyntax()],
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Text(
                    stat.previewSnippet,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _textMain,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleStatText(String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _textSub,
          ),
        ),
      ],
    );
  }

  Widget _buildMcqOptionsWithStats(
    ExamQuestionStatItem stat,
    QuestionModel question,
  ) {
    final total = math.max(1, stat.totalAttempts);
    final options = question.mcqOptions ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(options.length, (idx) {
        final o = options[idx];
        final String letter = String.fromCharCode(65 + idx);
        final bool isCorrectOption = (question.mcqAnswers ?? []).contains(o.id);
        final int pickCount = stat.optionSelectionCounts[o.id] ?? 0;
        final double pickPct = (pickCount / total) * 100.0;

        final Color borderColor = isCorrectOption ? _emerald.withOpacity(0.5) : _borderColor;
        final Color bgColor = isCorrectOption ? _emerald.withOpacity(0.04) : _scaffoldBg;
        final IconData icon = isCorrectOption ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line;
        final Color iconColor = isCorrectOption ? _emerald : _textSub;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2.0),
                    child: Icon(icon, size: 16, color: iconColor),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$letter.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isCorrectOption ? _emerald : _textSub,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MarkdownBody(
                      data: o.text ?? '',
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: _textMain,
                          fontWeight: isCorrectOption ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                      builders: {
                        'latex': LatexElementBuilder(),
                      },
                      extensionSet: md.ExtensionSet(
                        [LatexBlockSyntax()],
                        [LatexInlineSyntax()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$pickCount (${pickPct.toStringAsFixed(0)}%)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isCorrectOption ? _emerald : _textSub,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (pickPct / 100.0).clamp(0.0, 1.0),
                  minHeight: 3.5,
                  backgroundColor: _borderColor.withOpacity(0.6),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isCorrectOption ? _emerald : _indigo.withOpacity(0.75),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildCrosswordAnswerInfo(QuestionModel question) {
    if ((question.crosswordAnswers ?? []).isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('correct_answers').toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: (question.crosswordAnswers ?? []).map((e) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _emerald.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _emerald.withOpacity(0.25)),
              ),
              child: Text(
                e,
                style: TextStyle(
                  color: _emerald,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSubjectiveAnswerInfo(QuestionModel question) {
    if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('possible_key_points').toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            (question.subjectivePossibleAnswers ?? []).join('\n• '),
            style: TextStyle(
              color: _textMain,
              height: 1.5,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnauthorizedState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Remix.lock_2_line, size: 42, color: _rose),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('question_statistics_access_restricted'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('question_statistics_access_restricted_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _textSub),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Remix.questionnaire_line, size: 42, color: _textSub),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('no_exam_question_data_yet'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('exam_question_statistics_will_appear_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _textSub),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExamQuestionDonutPainter extends CustomPainter {
  final double correctFrac;
  final double wrongFrac;
  final double skippedFrac;
  final Color emerald;
  final Color rose;
  final Color slate;

  _ExamQuestionDonutPainter({
    required this.correctFrac,
    required this.wrongFrac,
    required this.skippedFrac,
    required this.emerald,
    required this.rose,
    required this.slate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    const strokeW = 7.5;

    final bgPaint = Paint()
      ..color = slate.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, bgPaint);

    double startAngle = -math.pi / 2;
    final segments = [
      MapEntry(correctFrac, emerald),
      MapEntry(wrongFrac, rose),
      MapEntry(skippedFrac, slate),
    ];

    for (final seg in segments) {
      if (seg.key <= 0.001) continue;
      final sweep = seg.key.clamp(0.0, 1.0) * 2 * math.pi;
      final paint = Paint()
        ..color = seg.value
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _ExamQuestionDonutPainter oldDelegate) {
    return oldDelegate.correctFrac != correctFrac || oldDelegate.wrongFrac != wrongFrac || oldDelegate.skippedFrac != skippedFrac;
  }
}
