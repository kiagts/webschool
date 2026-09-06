import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:word_search_safety/word_search_safety.dart';

import '../controllers/exam_player_controller.dart';

class CrosswordQuestionExamPlayer extends StatefulWidget {
  final ExamPlayerController controller; // Diubah
  final QuestionModel question;

  const CrosswordQuestionExamPlayer({super.key, required this.question, required this.controller});

  @override
  State<CrosswordQuestionExamPlayer> createState() => _CrosswordQuestionExamPlayerState();
}

class _CrosswordQuestionExamPlayerState extends State<CrosswordQuestionExamPlayer> {
  final WordSearchSafety wordSearch = WordSearchSafety();

  // Data State
  List<List<String>> grid = [];
  List<String> userSelectedAnswers = [];
  int maxAllowedAnswers = 0;

  // Visual State
  List<SolvedWordData> solvedWordsDisplay = [];

  // Undo/Redo History
  List<List<String>> undoStack = [];
  List<List<String>> redoStack = [];

  // UI State
  int numBoxPerRow = 5;
  Offset? dragStart;
  Offset? dragEnd;
  Offset? currentDragEnd;
  bool isLoaded = false;

  final List<Color> colorPalette = [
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

  Future<void> generateCrossWord() async {
    // Prevent setState during build error
    await Future.delayed(Duration.zero);

    List<List<String>>? puzzleGrid;

    // Flag to determine if we should keep the student's previous answers
    bool shouldRestoreAnswers = false;

    // 1. Get Saved Answer (Diubah ke ExamResultAnswerModel)
    ExamResultAnswerModel? existingAnswer = widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == widget.question.id);
    String? savedGridString = existingAnswer?.crosswordGrid;

    // 2. Safety Check
    bool isGridValid = false;

    if (savedGridString != null && savedGridString.isNotEmpty) {
      // If layouts are restricted by the teacher, verify the saved grid matches one of them.
      if (widget.question.crosswordLayouts != null && widget.question.crosswordLayouts!.isNotEmpty) {
        if (widget.question.crosswordLayouts!.contains(savedGridString)) {
          isGridValid = true;
        } else {
          if (kDebugMode) debugPrint("Safety Violation: Saved grid layout was removed by teacher. Regenerating.");
          isGridValid = false;
        }
      } else {
        // Dynamic mode (no layouts stored), assume validity if exists
        isGridValid = true;
      }
    }

    // 3. Load Grid if Valid
    if (isGridValid) {
      try {
        List<dynamic> decoded = jsonDecode(savedGridString!);
        puzzleGrid = decoded.map((row) => List<String>.from(row)).toList();
        shouldRestoreAnswers = true;
      } catch (e) {
        if (kDebugMode) debugPrint("Error decoding saved grid: $e");
        shouldRestoreAnswers = false;
      }
    }

    // 4. Fallback: Generate New Grid
    if (puzzleGrid == null) {
      shouldRestoreAnswers = false;

      // Try from Layouts
      if (widget.question.crosswordLayouts != null && widget.question.crosswordLayouts!.isNotEmpty) {
        try {
          int randomIndex = Random().nextInt(widget.question.crosswordLayouts!.length);
          String encodedGrid = widget.question.crosswordLayouts![randomIndex];
          List<dynamic> decoded = jsonDecode(encodedGrid);
          puzzleGrid = decoded.map((row) => List<String>.from(row)).toList();
        } catch (e) {
          if (kDebugMode) debugPrint("Error decoding stored layout: $e");
        }
      }

      // Try Dynamic Generation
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
        final WSNewPuzzle newPuzzle = wordSearch.newPuzzle((widget.question.crosswordAnswers ?? []).map((e) => e.toLowerCase()).toList(), ws);
        if (newPuzzle.errors!.isEmpty) {
          puzzleGrid = newPuzzle.puzzle;
        }
      }

      // Save the new grid (Disesuaikan dengan fungsi controller yang baru)
      if (puzzleGrid != null) {
        widget.controller.selectCrosswordAnswer(
          answer: [],
          grid: jsonEncode(puzzleGrid),
          question: widget.question,
        );
      }
    }

    // 5. Apply State
    if (puzzleGrid != null) {
      if (mounted) {
        setState(() {
          grid = puzzleGrid!;
          isLoaded = true;
        });
      }

      if (shouldRestoreAnswers && existingAnswer?.crosswordAnswer != null) {
        List<String> savedAnswers = List<String>.from(existingAnswer!.crosswordAnswer);
        userSelectedAnswers = savedAnswers.map((e) => e.toLowerCase()).toList();
      } else {
        userSelectedAnswers = [];
        widget.controller.selectCrosswordAnswer(
          answer: [],
          grid: jsonEncode(grid),
          question: widget.question,
        );
      }

      updateSolvedLocations();
    }
  }

  void updateSolvedLocations() {
    if (!mounted) return;

    List<SolvedWordData> newDisplayList = [];
    for (int i = 0; i < userSelectedAnswers.length; i++) {
      String word = userSelectedAnswers[i];
      final WSSolved solved = wordSearch.solvePuzzle(grid, [word]);

      if (solved.found != null && solved.found!.isNotEmpty) {
        Color c = colorPalette[i % colorPalette.length];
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

    // Simpan jawaban dan grid state saat ini
    widget.controller.selectCrosswordAnswer(
      answer: userSelectedAnswers,
      grid: jsonEncode(grid),
      question: widget.question,
    );
  }

  // --- History Management ---

  void saveStateToHistory() {
    undoStack.add(List.from(userSelectedAnswers));
    redoStack.clear();
  }

  void addOrRemoveWord(String word) {
    String reversedWord = word.split('').reversed.join('');
    saveStateToHistory();

    setState(() {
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
    });
  }

  void undo() {
    if (undoStack.isEmpty) return;
    setState(() {
      redoStack.add(List.from(userSelectedAnswers));
      userSelectedAnswers = undoStack.removeLast();
      updateSolvedLocations();
    });
  }

  void redo() {
    if (redoStack.isEmpty) return;
    setState(() {
      undoStack.add(List.from(userSelectedAnswers));
      userSelectedAnswers = redoStack.removeLast();
      updateSolvedLocations();
    });
  }

  void reset() {
    if (userSelectedAnswers.isEmpty) return;
    saveStateToHistory();
    setState(() {
      userSelectedAnswers.clear();
      updateSolvedLocations();
    });
  }

  void deleteWord(String word) {
    saveStateToHistory();
    setState(() {
      userSelectedAnswers.remove(word);
      updateSolvedLocations();
    });
  }

  void showDeleteConfirmDialog(String word) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate("delete_word")),
        content: Text("Do you want to remove '${word.toUpperCase()}' from your answers?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate("cancel")),
          ),
          TextButton(
            onPressed: () {
              deleteWord(word);
              Navigator.pop(context);
            },
            child: Text(AppHelper.translate("delete_label"), style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // --- Widget Components ---

  // 1. Grid + Controls (The interactive part)
  Widget _buildGridSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Controls Toolbar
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

        // The Grid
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
                  double availableSize = constraints.maxWidth;
                  double boxSize = availableSize / numBoxPerRow;

                  return RawGestureDetector(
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
                        // Diubah ke CrosswordExamPainter
                        grid: grid,
                        solvedData: solvedWordsDisplay,
                        dragStart: dragStart,
                        dragEnd: currentDragEnd,
                        boxSize: boxSize,
                        theme: Theme.of(context),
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

  // 2. Answer List (The Chips)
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
                AppHelper.translate("answers_out_of_max", args: [userSelectedAnswers.length.toString(), maxAllowedAnswers.toString()]),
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
                      ? [Text(AppHelper.translate("no_words_selected"), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12))]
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

  // 3. Questions / Clues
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
            child: ViewQuestionContent(question: widget.question),
          ),
        ),
      ],
    );
  }

  // 4. Combined Wrapper for Desktop only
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

  // --- Input Handling ---

  void onPanStart(DragStartDetails details, double boxSize) {
    setState(() {
      dragStart = details.localPosition;
      currentDragEnd = details.localPosition;
    });
  }

  void onPanUpdate(DragUpdateDetails details, double boxSize) {
    setState(() {
      currentDragEnd = details.localPosition;
    });
  }

  void onPanEnd(DragEndDetails details, double boxSize) {
    if (dragStart == null || currentDragEnd == null) return;

    int startX = (dragStart!.dx / boxSize).floor();
    int startY = (dragStart!.dy / boxSize).floor();
    int endX = (currentDragEnd!.dx / boxSize).floor();
    int endY = (currentDragEnd!.dy / boxSize).floor();

    if (startX < 0 || startX >= numBoxPerRow || startY < 0 || startY >= numBoxPerRow) return;
    if (endX < 0 || endX >= numBoxPerRow || endY < 0 || endY >= numBoxPerRow) return;

    String formedWord = _getWordFromCoordinates(startX, startY, endX, endY);
    if (formedWord.isNotEmpty) {
      addOrRemoveWord(formedWord.toLowerCase());
    }

    setState(() {
      dragStart = null;
      currentDragEnd = null;
    });
  }

  String _getWordFromCoordinates(int startX, int startY, int endX, int endY) {
    int dx = endX - startX;
    int dy = endY - startY;
    int stepX = dx == 0 ? 0 : (dx > 0 ? 1 : -1);
    int stepY = dy == 0 ? 0 : (dy > 0 ? 1 : -1);

    if (dx != 0 && dy != 0 && dx.abs() != dy.abs()) return "";

    String word = "";
    int x = startX;
    int y = startY;
    int length = max(dx.abs(), dy.abs()) + 1;

    for (int i = 0; i < length; i++) {
      word += grid[y][x];
      x += stepX;
      y += stepY;
    }
    return word;
  }

  @override
  Widget build(BuildContext context) {
    if (!isLoaded) return const Center(child: LoadingAnimationWidget());

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 900;

        if (isDesktop) {
          // Desktop Layout (Side-by-side, independent scroll)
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
          // Mobile Layout (Fixed Grid Top, Scrollable List Bottom)
          return Column(
            children: [
              // 1. FIXED TOP: Grid & Controls
              Padding(
                padding: const EdgeInsets.all(kSpacing),
                child: _buildGridSection(),
              ),

              // 2. SCROLLABLE BOTTOM: Answers + Questions
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildAnswerListSection(), // Answers are now here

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

// Diubah nama CustomPainter-nya untuk menyesuaikan Exam
class CrosswordExamPainter extends CustomPainter {
  final List<List<String>> grid;
  final List<SolvedWordData> solvedData;
  final Offset? dragStart;
  final Offset? dragEnd;
  final double boxSize;
  final ThemeData theme;

  CrosswordExamPainter({
    required this.grid,
    required this.solvedData,
    required this.boxSize,
    required this.theme,
    this.dragStart,
    this.dragEnd,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Grid Lines
    final Paint paintGrid = Paint()
      ..color = Colors.grey.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final Offset spacing = Offset(boxSize, boxSize);

    // 2. Draw Highlights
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

    // 3. Draw Current Drag
    if (dragStart != null && dragEnd != null) {
      final Paint paintDrag = Paint()
        ..color = theme.colorScheme.primary.withOpacity(0.2)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.7
        ..style = PaintingStyle.stroke;

      canvas.drawLine(dragStart!, dragEnd!, paintDrag);
    }

    // 4. Draw Letters
    TextStyle textStyle = theme.textTheme.bodyLarge!.copyWith(
      fontSize: boxSize * 0.45,
      fontWeight: FontWeight.bold,
    );

    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        final rect = Rect.fromLTWH(x * spacing.dx, y * spacing.dy, spacing.dx, spacing.dy);
        canvas.drawRect(rect, paintGrid);

        String char = grid[y][x];
        if (char.isNotEmpty) {
          final textSpan = TextSpan(
            text: char.toUpperCase(),
            style: textStyle,
          );
          final textPainter = TextPainter(
            text: textSpan,
            textDirection: TextDirection.ltr,
          );
          textPainter.layout();

          final offset = Offset(
            rect.left + (rect.width - textPainter.width) / 2,
            rect.top + (rect.height - textPainter.height) / 2,
          );
          textPainter.paint(canvas, offset);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CrosswordExamPainter oldDelegate) {
    return oldDelegate.solvedData != solvedData || oldDelegate.dragEnd != dragEnd || oldDelegate.grid != grid;
  }
}

class EagerPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void rejectGesture(int pointer) {
    acceptGesture(pointer);
  }
}
