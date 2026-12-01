import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_public_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:word_search_safety/word_search_safety.dart';

import '../controllers/competition_player_controller.dart';

class _DragSelection {
  final Offset? start;
  final Offset? end;
  const _DragSelection({this.start, this.end});
}

class CrosswordQuestionCompetitionPlayer extends StatefulWidget {
  final CompetitionPlayerController controller;
  final PublicQuestionModel question;

  const CrosswordQuestionCompetitionPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  State<CrosswordQuestionCompetitionPlayer> createState() => _CrosswordQuestionCompetitionPlayerState();
}

class _CrosswordQuestionCompetitionPlayerState extends State<CrosswordQuestionCompetitionPlayer> {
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

  final Color _primarySoft = const Color(0xFF6A82FB);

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

    final existingAnswer = widget.controller.getAnswerForQuestion(widget.question.id);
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
          if (kDebugMode) debugPrint("Error decoding layout: $e");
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
      if (shouldRestoreAnswers && existingAnswer != null && existingAnswer.crosswordAnswer.isNotEmpty) {
        List<String> savedAnswers = List<String>.from(existingAnswer.crosswordAnswer);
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
        newDisplayList.add(SolvedWordData(word: word, location: solved.found!.first, color: c));
      }
    }

    setState(() => solvedWordsDisplay = newDisplayList);
    if (syncToController) {
      if (_encodedGrid.isEmpty) _encodedGrid = jsonEncode(grid);
      widget.controller.answerCrossword(widget.question.id, userSelectedAnswers, _encodedGrid);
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
      if (userSelectedAnswers.length >= maxAllowedAnswers) {
        undoStack.removeLast();
        AppSnackbar.error(context, "Max keywords reached: $maxAllowedAnswers.");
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
    if (formedWord.isNotEmpty) addOrRemoveWord(formedWord.toLowerCase());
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
                Expanded(flex: 4, child: SingleChildScrollView(child: _buildGridAndAnswersSection())),
                const SizedBox(width: 40),
                Expanded(flex: 5, child: SingleChildScrollView(child: _buildQuestionSection())),
              ],
            ),
          );
        } else {
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? 16 : 24),
                child: _buildGridSection(),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isMobile(context) ? 16 : 24,
                  ),
                  children: [
                    _buildAnswerListSection(),
                    const SizedBox(height: 24),
                    Divider(color: Theme.of(context).dividerColor.withOpacity(0.5)),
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

  Widget _buildGridAndAnswersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [_buildGridSection(), const SizedBox(height: 20), _buildAnswerListSection()],
    );
  }

  Widget _buildGridSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("decode_matrix"),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: Colors.grey,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: userSelectedAnswers.isEmpty ? null : reset,
                    icon: const Icon(Remix.refresh_line, size: 18),
                    color: Colors.redAccent,
                  ),
                  IconButton(
                    onPressed: undoStack.isEmpty ? null : undo,
                    icon: const Icon(Remix.arrow_go_back_line, size: 18),
                    color: _primarySoft,
                  ),
                  IconButton(
                    onPressed: redoStack.isEmpty ? null : redo,
                    icon: const Icon(Remix.arrow_go_forward_line, size: 18),
                    color: _primarySoft,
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
                color: Theme.of(context).brightness == Brightness.dark ? Colors.black.withOpacity(0.2) : _primarySoft.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _primarySoft.withOpacity(0.3)),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E1E1E) : Colors.white,
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("extracted_data"),
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey),
              ),
              Text(
                AppHelper.translate(
                  "answers_out_of_max",
                  args: [userSelectedAnswers.length.toString(), maxAllowedAnswers.toString()],
                ),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                            AppHelper.translate("matrix_empty"),
                            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11),
                          ),
                        ]
                      : solvedWordsDisplay.map((data) {
                          return Material(
                            color: Colors.transparent,
                            child: ActionChip(
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                              label: Text(
                                data.word.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              backgroundColor: data.color,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              onPressed: () => deleteWord(data.word),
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                AppHelper.translate("crossword_matrix"),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6A82FB),
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Text(
              '${widget.question.mark?.toInt() ?? 10}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ViewPublicQuestionContent(question: widget.question),
        const SizedBox(height: 24),
      ],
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
      ..color = theme.dividerColor.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final Offset spacing = Offset(boxSize, boxSize);

    for (var data in solvedData) {
      final location = data.location;
      final Paint paintHighlight = Paint()
        ..color = data.color.withOpacity(0.4)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.6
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
        ..color = const Color(0xFF6A82FB).withOpacity(0.4)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = boxSize * 0.6
        ..style = PaintingStyle.stroke;
      canvas.drawLine(drag.start!, drag.end!, paintDrag);
    }

    final TextStyle textStyle = TextStyle(
      fontSize: boxSize * 0.4,
      fontWeight: FontWeight.w700,
      color: theme.brightness == Brightness.dark ? Colors.white70 : Colors.black87,
    );

    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        final rect = Rect.fromLTWH(x * spacing.dx, y * spacing.dy, spacing.dx, spacing.dy);
        canvas.drawRect(rect, paintGrid);

        final String char = grid[y][x];
        if (char.isNotEmpty) {
          _textPainter.text = TextSpan(text: char.toUpperCase(), style: textStyle);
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
