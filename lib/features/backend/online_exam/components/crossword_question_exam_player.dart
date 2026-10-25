import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
    Colors.redAccent,
    Colors.blueAccent,
    Colors.green,
    Colors.orangeAccent,
    Colors.purpleAccent,
    Colors.teal,
    Colors.pinkAccent,
    Colors.brown,
    Colors.indigoAccent,
    Colors.lime,
  ];

  @override
  void initState() {
    super.initState();
    numBoxPerRow = widget.question.crosswordGrid ?? 5;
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

    List<List<String>>? puzzleGrid;
    bool shouldRestoreAnswers = false;

    final ExamResultAnswerModel? existingAnswer = widget.controller.getAnswerForQuestion(widget.question.id);
    String? savedGridString = existingAnswer?.crosswordGrid;

    bool isGridValid = false;

    if (savedGridString != null && savedGridString.isNotEmpty) {
      if (widget.question.crosswordLayouts != null && widget.question.crosswordLayouts!.isNotEmpty) {
        if (widget.question.crosswordLayouts!.contains(savedGridString)) {
          isGridValid = true;
        } else {
          if (kDebugMode) {
            debugPrint("Safety Violation: Saved grid layout was removed by teacher. Regenerating.");
          }
          isGridValid = false;
        }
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
        if (newPuzzle.errors!.isEmpty && newPuzzle.puzzle != null) {
          puzzleGrid = newPuzzle.puzzle;
          _encodedGrid = jsonEncode(puzzleGrid);
        }
      }
    }

    if (puzzleGrid != null) {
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

  // --- History Management ---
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
      if (userSelectedAnswers.length >= maxAllowedAnswers) {
        undoStack.removeLast();
        AppSnackbar.error(context, "You can only select $maxAllowedAnswers words.");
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
        title: Text(AppHelper.translate("delete_word")),
        content: Text("Do you want to remove '${word.toUpperCase()}' from your answers?"),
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
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // --- Widget Components ---
  Widget _buildGridSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("find_words"),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: userSelectedAnswers.isEmpty ? null : reset,
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: "Reset All",
                    color: Colors.redAccent,
                  ),
                  IconButton.filledTonal(
                    onPressed: undoStack.isEmpty ? null : undo,
                    icon: const Icon(Icons.undo_rounded, size: 20),
                    tooltip: "Undo",
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                      backgroundColor: undoStack.isEmpty ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: redoStack.isEmpty ? null : redo,
                    icon: const Icon(Icons.redo_rounded, size: 20),
                    tooltip: "Redo",
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                      backgroundColor: redoStack.isEmpty ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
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
      ],
    );
  }

  Widget _buildAnswerListSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("your_answers"),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                AppHelper.translate(
                  "answers_out_of_max",
                  args: [userSelectedAnswers.length.toString(), maxAllowedAnswers.toString()],
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                data.word.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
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

  Widget _buildQuestionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
          child: Row(
            children: [
              const Icon(Icons.help_outline_rounded, size: 20),
              const SizedBox(width: 8),
              Text(
                "Questions / Clues",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Card(
          elevation: 0,
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: RepaintBoundary(
              child: ViewQuestionContent(question: widget.question),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGridAndAnswersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildGridSection(),
        const SizedBox(height: 20),
        _buildAnswerListSection(),
      ],
    );
  }

  // --- Input Handling (Zero-Rebuild Drag) ---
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 900;

        if (isDesktop) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(
                    child: _buildGridAndAnswersSection(),
                  ),
                ),
                const SizedBox(width: 40),
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    child: _buildQuestionSection(),
                  ),
                ),
              ],
            ),
          );
        } else {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(kSpacing),
                child: _buildGridSection(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildAnswerListSection(),
                    const SizedBox(height: 24),
                    Divider(color: Theme.of(context).dividerColor),
                    const SizedBox(height: 16),
                    _buildQuestionSection(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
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
      ..color = Colors.grey.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final Offset spacing = Offset(boxSize, boxSize);

    for (var data in solvedData) {
      final location = data.location;
      final Paint paintHighlight = Paint()
        ..color = data.color.withOpacity(0.4)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.7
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
        ..color = theme.colorScheme.primary.withOpacity(0.2)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.7
        ..style = PaintingStyle.stroke;

      canvas.drawLine(drag.start!, drag.end!, paintDrag);
    }

    final TextStyle textStyle = theme.textTheme.bodyLarge!.copyWith(
      fontSize: boxSize * 0.45,
      fontWeight: FontWeight.bold,
    );

    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        final rect = Rect.fromLTWH(x * spacing.dx, y * spacing.dy, spacing.dx, spacing.dy);
        canvas.drawRect(rect, paintGrid);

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
