import 'dart:convert';
import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:word_search_safety/word_search_safety.dart';

import '../controllers/exam_player_controller.dart';

class _DragSelection {
  final Offset? start;
  final Offset? end;
  const _DragSelection({this.start, this.end});
}

class CrosswordQuestionExamPlayer extends StatefulWidget {
  final ExamPlayerController controller;
  final QuestionModel question;

  const CrosswordQuestionExamPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  State<CrosswordQuestionExamPlayer> createState() => _CrosswordQuestionExamPlayerState();
}

class _CrosswordQuestionExamPlayerState extends State<CrosswordQuestionExamPlayer> {
  final WordSearchSafety wordSearch = WordSearchSafety();

  List<List<String>> grid = [];
  String _encodedGrid = '';
  List<String> userSelectedAnswers = [];
  int maxAllowedAnswers = 0;

  List<SolvedWordData> solvedWordsDisplay = [];

  List<List<String>> undoStack = [];
  List<List<String>> redoStack = [];

  int numBoxPerRow = 5;
  final ValueNotifier<_DragSelection> _dragNotifier = ValueNotifier<_DragSelection>(const _DragSelection());
  bool isLoaded = false;

  final List<Color> colorPalette = const [
    Color(0xFF4A90E2),
    Color(0xFF2CBF6C),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
    Color(0xFFEF4444),
    Color(0xFF6366F1),
    Color(0xFF10B981),
    Color(0xFFD97706),
  ];

  @override
  void initState() {
    super.initState();
    _initPuzzleData();
  }

  @override
  void didUpdateWidget(covariant CrosswordQuestionExamPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.id != widget.question.id) {
      isLoaded = false;
      undoStack.clear();
      redoStack.clear();
      _initPuzzleData();
    }
  }

  void _initPuzzleData() {
    numBoxPerRow = (widget.question.crosswordGrid ?? 5).clamp(3, 20);
    maxAllowedAnswers = (widget.question.crosswordAnswers ?? []).length;
    generateCrossWord();
  }

  @override
  void dispose() {
    _dragNotifier.dispose();
    super.dispose();
  }

  Future<void> generateCrossWord() async {
    await Future.delayed(Duration.zero);
    if (!mounted) return;

    List<List<String>>? puzzleGrid;
    bool shouldRestoreAnswers = false;

    final ExamResultAnswerModel? existingAnswer = widget.controller.getAnswerForQuestion(widget.question.id);
    String? savedGridString = existingAnswer?.crosswordGrid;

    bool isGridValid = false;

    if (savedGridString != null && savedGridString.isNotEmpty) {
      if (widget.question.crosswordLayouts != null && widget.question.crosswordLayouts!.isNotEmpty) {
        isGridValid = widget.question.crosswordLayouts!.contains(savedGridString);
      } else {
        isGridValid = true;
      }
    }

    if (isGridValid) {
      try {
        List<dynamic> decoded = jsonDecode(savedGridString!);
        puzzleGrid = decoded.map((row) => List<String>.from(row)).toList();
        _encodedGrid = savedGridString;
        shouldRestoreAnswers = true;
      } catch (e) {
        if (kDebugMode) debugPrint("Error decoding saved grid: $e");
        shouldRestoreAnswers = false;
      }
    }

    if (puzzleGrid == null) {
      shouldRestoreAnswers = false;

      if (widget.question.crosswordLayouts != null && widget.question.crosswordLayouts!.isNotEmpty) {
        try {
          int randomIndex = Random().nextInt(widget.question.crosswordLayouts!.length);
          String encodedGrid = widget.question.crosswordLayouts![randomIndex];
          List<dynamic> decoded = jsonDecode(encodedGrid);
          puzzleGrid = decoded.map((row) => List<String>.from(row)).toList();
          _encodedGrid = encodedGrid;
        } catch (e) {
          if (kDebugMode) debugPrint("Error decoding stored layout: $e");
        }
      }

      if (puzzleGrid == null) {
        final WSSettings ws = WSSettings(
          width: numBoxPerRow,
          height: numBoxPerRow,
          orientations: List.from([
            WSOrientation.horizontal,
            WSOrientation.horizontalBack,
            WSOrientation.vertical,
            WSOrientation.verticalUp,
            WSOrientation.diagonal,
            WSOrientation.diagonalBack,
            WSOrientation.diagonalUp,
            WSOrientation.diagonalUpBack,
          ]),
        );
        final WSNewPuzzle newPuzzle = wordSearch.newPuzzle(
          (widget.question.crosswordAnswers ?? []).map((e) => e.toLowerCase()).toList(),
          ws,
        );
        if ((newPuzzle.errors == null || newPuzzle.errors!.isEmpty) && newPuzzle.puzzle != null) {
          puzzleGrid = newPuzzle.puzzle;
          _encodedGrid = jsonEncode(puzzleGrid);
        } else {
          puzzleGrid = List.generate(
            numBoxPerRow,
            (_) => List.generate(numBoxPerRow, (_) => 'A'),
          );
          _encodedGrid = jsonEncode(puzzleGrid);
        }
      }
    }

    if (puzzleGrid != null && mounted) {
      grid = puzzleGrid;
      if (shouldRestoreAnswers && existingAnswer?.crosswordAnswer != null) {
        List<String> savedAnswers = List<String>.from(existingAnswer!.crosswordAnswer);
        userSelectedAnswers = savedAnswers.map((e) => e.toLowerCase()).toList();
      } else {
        userSelectedAnswers = [];
      }
      isLoaded = true;
      updateSolvedLocations(syncToController: !shouldRestoreAnswers);
    }
  }

  void updateSolvedLocations({bool syncToController = true}) {
    if (!mounted) return;

    final List<SolvedWordData> newDisplayList = [];
    for (int i = 0; i < userSelectedAnswers.length; i++) {
      final String word = userSelectedAnswers[i];
      final WSSolved solved = wordSearch.solvePuzzle(grid, [word]);

      if (solved.found != null && solved.found!.isNotEmpty) {
        final Color c = colorPalette[i % colorPalette.length];
        newDisplayList.add(
          SolvedWordData(
            word: word,
            location: solved.found!.first,
            color: c,
          ),
        );
      }
    }

    setState(() {
      solvedWordsDisplay = newDisplayList;
    });

    if (syncToController) {
      if (_encodedGrid.isEmpty) _encodedGrid = jsonEncode(grid);
      widget.controller.selectCrosswordAnswer(
        answer: userSelectedAnswers,
        grid: _encodedGrid,
        question: widget.question,
      );
    }
  }

  void saveStateToHistory() {
    undoStack.add(List.from(userSelectedAnswers));
    redoStack.clear();
  }

  void addOrRemoveWord(String word) {
    final String reversedWord = word.split('').reversed.join('');
    saveStateToHistory();

    bool removed = false;
    if (userSelectedAnswers.contains(word)) {
      userSelectedAnswers.remove(word);
      removed = true;
    } else if (userSelectedAnswers.contains(reversedWord)) {
      userSelectedAnswers.remove(reversedWord);
      removed = true;
    }

    if (!removed) {
      if (maxAllowedAnswers > 0 && userSelectedAnswers.length >= maxAllowedAnswers) {
        undoStack.removeLast();
        AppSnackbar.error(
          context,
          AppHelper.translate("max_words_selection_limit", args: [maxAllowedAnswers.toString()]),
        );
        return;
      }
      userSelectedAnswers.add(word);
    }
    updateSolvedLocations();
  }

  void undo() {
    if (undoStack.isEmpty) return;
    redoStack.add(List.from(userSelectedAnswers));
    userSelectedAnswers = undoStack.removeLast();
    updateSolvedLocations();
  }

  void redo() {
    if (redoStack.isEmpty) return;
    undoStack.add(List.from(userSelectedAnswers));
    userSelectedAnswers = redoStack.removeLast();
    updateSolvedLocations();
  }

  void reset() {
    if (userSelectedAnswers.isEmpty) return;
    saveStateToHistory();
    userSelectedAnswers.clear();
    updateSolvedLocations();
  }

  void deleteWord(String word) {
    saveStateToHistory();
    userSelectedAnswers.remove(word);
    updateSolvedLocations();
  }

  void showDeleteConfirmDialog(String word) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate("delete_word"),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          AppHelper.translate("remove_word_confirmation", args: [word.toUpperCase()]),
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(AppHelper.translate("cancel")),
          ),
          TextButton(
            onPressed: () {
              deleteWord(word);
              Navigator.of(dialogCtx).pop();
            },
            child: Text(
              AppHelper.translate("delete_label"),
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    EvaIcons.gridOutline,
                    size: 16,
                    color: AppTheme.primaryGradient.colors.first,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("find_words"),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: userSelectedAnswers.isEmpty ? null : reset,
                    icon: const Icon(Icons.refresh_rounded, size: 19),
                    tooltip: AppHelper.translate("reset_all"),
                    color: Colors.redAccent,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    onPressed: undoStack.isEmpty ? null : undo,
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    tooltip: AppHelper.translate("undo_label"),
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(6),
                      minimumSize: const Size(34, 34),
                      backgroundColor: undoStack.isEmpty ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    onPressed: redoStack.isEmpty ? null : redo,
                    icon: const Icon(Icons.redo_rounded, size: 18),
                    tooltip: AppHelper.translate("redo_label"),
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(6),
                      minimumSize: const Size(34, 34),
                      backgroundColor: redoStack.isEmpty ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 440),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08),
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double availableSize = constraints.maxWidth;
                    final double boxSize = availableSize / numBoxPerRow;

                    return RepaintBoundary(
                      child: RawGestureDetector(
                        gestures: {
                          EagerPanGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerPanGestureRecognizer>(
                            () => EagerPanGestureRecognizer(),
                            (EagerPanGestureRecognizer instance) {
                              instance.onStart = (details) => onPanStart(details, boxSize);
                              instance.onUpdate = (details) => onPanUpdate(details, boxSize);
                              instance.onEnd = (details) => onPanEnd(details, boxSize);
                            },
                          ),
                        },
                        child: CustomPaint(
                          size: Size(availableSize, availableSize),
                          painter: CrosswordExamPainter(
                            grid: grid,
                            solvedData: solvedWordsDisplay,
                            dragListenable: _dragNotifier,
                            boxSize: boxSize,
                            theme: Theme.of(context),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnswerListSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.07),
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("your_answers"),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primaryGradient.colors.first.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  AppHelper.translate(
                    "answers_out_of_max",
                    args: [userSelectedAnswers.length.toString(), maxAllowedAnswers.toString()],
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryGradient.colors.first,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: solvedWordsDisplay.isEmpty
                      ? [
                          Text(
                            AppHelper.translate("no_words_selected"),
                            style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
                          ),
                        ]
                      : solvedWordsDisplay.map((data) {
                          return Material(
                            color: Colors.transparent,
                            child: ActionChip(
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              visualDensity: VisualDensity.compact,
                              label: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    data.word.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.close_rounded, size: 13, color: Colors.white70),
                                ],
                              ),
                              backgroundColor: data.color,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              onPressed: () => showDeleteConfirmDialog(data.word),
                            ),
                          );
                        }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2.0, bottom: 10.0),
          child: Row(
            children: [
              Icon(
                EvaIcons.questionMarkCircleOutline,
                size: 17,
                color: AppTheme.primaryGradient.colors.first,
              ),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("questions_clues"),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.07),
            ),
          ),
          child: RepaintBoundary(
            child: ViewQuestionContent(question: widget.question),
          ),
        ),
      ],
    );
  }

  Widget _buildGridAndAnswersSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildGridSection(isDark),
        const SizedBox(height: 16),
        _buildAnswerListSection(isDark),
      ],
    );
  }

  void onPanStart(DragStartDetails details, double boxSize) {
    _dragNotifier.value = _DragSelection(
      start: details.localPosition,
      end: details.localPosition,
    );
  }

  void onPanUpdate(DragUpdateDetails details, double boxSize) {
    final current = _dragNotifier.value;
    if (current.start == null) return;
    _dragNotifier.value = _DragSelection(
      start: current.start,
      end: details.localPosition,
    );
  }

  void onPanEnd(DragEndDetails details, double boxSize) {
    final current = _dragNotifier.value;
    final Offset? dragStart = current.start;
    final Offset? currentDragEnd = current.end;
    _dragNotifier.value = const _DragSelection();

    if (dragStart == null || currentDragEnd == null) return;

    final int startX = (dragStart.dx / boxSize).floor();
    final int startY = (dragStart.dy / boxSize).floor();
    final int endX = (currentDragEnd.dx / boxSize).floor();
    final int endY = (currentDragEnd.dy / boxSize).floor();

    if (startX < 0 || startX >= numBoxPerRow || startY < 0 || startY >= numBoxPerRow) return;
    if (endX < 0 || endX >= numBoxPerRow || endY < 0 || endY >= numBoxPerRow) return;

    final String formedWord = _getWordFromCoordinates(startX, startY, endX, endY);
    if (formedWord.isNotEmpty) {
      addOrRemoveWord(formedWord.toLowerCase());
    }
  }

  String _getWordFromCoordinates(int startX, int startY, int endX, int endY) {
    final int dx = endX - startX;
    final int dy = endY - startY;
    final int stepX = dx == 0 ? 0 : (dx > 0 ? 1 : -1);
    final int stepY = dy == 0 ? 0 : (dy > 0 ? 1 : -1);

    if (dx != 0 && dy != 0 && dx.abs() != dy.abs()) return "";

    final StringBuffer word = StringBuffer();
    int x = startX;
    int y = startY;
    final int length = max(dx.abs(), dy.abs()) + 1;

    for (int i = 0; i < length; i++) {
      word.write(grid[y][x]);
      x += stepX;
      y += stepY;
    }
    return word.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (!isLoaded) return const Center(child: LoadingAnimationWidget());
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 860;

        if (isDesktop) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: _buildGridAndAnswersSection(isDark),
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: _buildQuestionSection(isDark),
                  ),
                ),
              ],
            ),
          );
        } else {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuestionSection(isDark),
                const SizedBox(height: 20),
                _buildGridSection(isDark),
                const SizedBox(height: 16),
                _buildAnswerListSection(isDark),
              ],
            ),
          );
        }
      },
    );
  }
}

class SolvedWordData {
  final String word;
  final WSLocation location;
  final Color color;
  SolvedWordData({required this.word, required this.location, required this.color});
}

class CrosswordExamPainter extends CustomPainter {
  final List<List<String>> grid;
  final List<SolvedWordData> solvedData;
  final ValueListenable<_DragSelection> dragListenable;
  final double boxSize;
  final ThemeData theme;

  final TextPainter _textPainter = TextPainter(textDirection: TextDirection.ltr);

  CrosswordExamPainter({
    required this.grid,
    required this.solvedData,
    required this.dragListenable,
    required this.boxSize,
    required this.theme,
  }) : super(repaint: dragListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paintGrid = Paint()
      ..color = theme.dividerColor.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final Offset spacing = Offset(boxSize, boxSize);

    for (var data in solvedData) {
      final location = data.location;
      final Paint paintHighlight = Paint()
        ..color = data.color.withOpacity(0.38)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.68
        ..style = PaintingStyle.stroke;

      int startX = location.x;
      int startY = location.y;
      int endX = startX;
      int endY = startY;
      int length = location.overlap - 1;

      switch (location.orientation) {
        case WSOrientation.horizontal:
          endX += length;
          break;
        case WSOrientation.horizontalBack:
          endX -= length;
          break;
        case WSOrientation.vertical:
          endY += length;
          break;
        case WSOrientation.verticalUp:
          endY -= length;
          break;
        case WSOrientation.diagonal:
          endX += length;
          endY += length;
          break;
        case WSOrientation.diagonalUp:
          endX += length;
          endY -= length;
          break;
        case WSOrientation.diagonalBack:
          endX -= length;
          endY += length;
          break;
        case WSOrientation.diagonalUpBack:
          endX -= length;
          endY -= length;
          break;
      }

      final p1 = Offset((startX * spacing.dx) + (spacing.dx / 2), (startY * spacing.dy) + (spacing.dy / 2));
      final p2 = Offset((endX * spacing.dx) + (spacing.dx / 2), (endY * spacing.dy) + (spacing.dy / 2));

      canvas.drawLine(p1, p2, paintHighlight);
    }

    final drag = dragListenable.value;
    if (drag.start != null && drag.end != null) {
      final Paint paintDrag = Paint()
        ..color = theme.colorScheme.primary.withOpacity(0.24)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.68
        ..style = PaintingStyle.stroke;

      canvas.drawLine(drag.start!, drag.end!, paintDrag);
    }

    final TextStyle textStyle = theme.textTheme.bodyLarge!.copyWith(
      fontSize: boxSize * 0.44,
      fontWeight: FontWeight.w700,
    );

    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        final rect = Rect.fromLTWH(x * spacing.dx, y * spacing.dy, spacing.dx, spacing.dy);
        canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(1.5), const Radius.circular(6)), paintGrid);

        final String char = grid[y][x];
        if (char.isNotEmpty) {
          _textPainter.text = TextSpan(
            text: char.toUpperCase(),
            style: textStyle,
          );
          _textPainter.layout();

          final offset = Offset(
            rect.left + (rect.width - _textPainter.width) / 2,
            rect.top + (rect.height - _textPainter.height) / 2,
          );
          _textPainter.paint(canvas, offset);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CrosswordExamPainter oldDelegate) {
    return oldDelegate.solvedData != solvedData || oldDelegate.dragListenable != dragListenable || oldDelegate.grid != grid || oldDelegate.boxSize != boxSize;
  }
}

class EagerPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void rejectGesture(int pointer) {
    acceptGesture(pointer);
  }
}
