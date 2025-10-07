import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/crossword_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:word_search_safety/word_search_safety.dart';

import '../controllers/quiz_taking_controller.dart';

class CrosswordQuestionQuizStart extends StatefulWidget {
  final QuizTakingController controller;
  final QuestionModel question;
  const CrosswordQuestionQuizStart({super.key, required this.question, required this.controller});

  @override
  State<CrosswordQuestionQuizStart> createState() => _CrosswordQuestionQuizStartState();
}

class _CrosswordQuestionQuizStartState extends State<CrosswordQuestionQuizStart> {
  final WordSearchSafety wordSearch = WordSearchSafety();
  List<String> wl = [];
  int numBoxPerRow = 5;

  late ValueNotifier<List<List<String>>> listChars;
  //late ValueNotifier<List<CrosswordAnswer>> answerList;
  late ValueNotifier<List<int>> charsDone;

  //Cross Widget
  late LineDecoration lineDecoration = const LineDecoration();
  bool transposeMatrix = false;
  Offset spacing = const Offset(5, 5);
  bool drawCrossLine = true;
  bool drawHorizontalLine = true;
  bool drawVerticalLine = true;
  List<String> hints = [];
  bool acceptReversedDirection = true;

  List<WordLine> lineList = [];
  List<Offset> selectedOffsets = [];
  Color? color;

  List<WordLine> updatedLineList = [];
  LetterOffset? startPoint;
  LetterOffset? endPoint;

  ValueNotifier<bool> isDragging = ValueNotifier(false);

  generateCrossWord() async {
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

    final WSNewPuzzle newPuzzle = wordSearch.newPuzzle(wl, ws);

    if (newPuzzle.errors!.isEmpty) {
      listChars.value = newPuzzle.puzzle!;

      await Future.delayed(const Duration(seconds: 1));
      ExamResultAnswerModel? answer = widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == widget.question.id);

      for (String word in (answer?.crosswordAnswer ?? [])) {
        drawLineForDefinedWord(word);
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // WSSolved solved = wordSearch.solvePuzzle(newPuzzle.puzzle!, wl);
      //
      // answerList.value = solved.found!.map((solve) => CrosswordAnswer(solve, numPerRow: numBoxPerRow)).toList();
    } else {
      for (var error in newPuzzle.errors!) {
        if (kDebugMode) {
          debugPrint(error);
        }
      }
    }
  }

  bool isWithinLimit(LetterOffset offset) {
    return !(offset.getSmallerOffset.dx < 0 || offset.getSmallerOffset.dx > listChars.value.length - 1 || offset.getSmallerOffset.dy < 0 || offset.getSmallerOffset.dy > listChars.value.first.length - 1);
  }

  //check if the drawn line on a horizontal track
  bool isHorizontalLine(List<LetterOffset> offsets) {
    if (offsets.isEmpty) {
      return false;
    }

    double firstY = offsets.first.getSmallerOffset.dy;

    for (LetterOffset offset in offsets) {
      if (offset.getSmallerOffset.dy != firstY) {
        return false;
      }
    }

    return true;
  }

  //check if the drawn line on a vertical track
  bool isVerticalLine(List<LetterOffset> offsets) {
    if (offsets.isEmpty) {
      return false;
    }

    double firstX = offsets.first.getSmallerOffset.dx;

    for (LetterOffset offset in offsets) {
      if (offset.getSmallerOffset.dx != firstX) {
        return false;
      }
    }
    return true;
  }

  //check if the drawn line on a 45 degree angled track
  bool isCrossLine(List<LetterOffset> offsets) {
    if (offsets.isEmpty) {
      return false;
    }

    for (int x = 0; x < offsets.length; x++) {
      if (x > 0) {
        int a = offsets[x].getSmallerOffset.dx.toInt() - offsets[x - 1].getSmallerOffset.dx.toInt();
        int b = offsets[x].getSmallerOffset.dy.toInt() - offsets[x - 1].getSmallerOffset.dy.toInt();

        if (a.abs() - b.abs() != 0) {
          return false;
        }
      }
    }

    return true;
  }

  Color generateRandomListColor() {
    Random random = Random();
    int r = random.nextInt(200) - 128; // Red component between 128 and 255
    int g = random.nextInt(200) - 128; // Green component between 128 and 255
    int b = random.nextInt(200) - 128; // Blue component between 128 and 255

    return Color.fromARGB(128, r, g, b);
  }

  Color generateRandomColor() {
    Random random = Random();
    int index = random.nextInt(lineDecoration.lineColors!.length);
    return lineDecoration.lineColors![index];
  }

  onLineDrawn(List<String> words) {
    widget.controller.selectCrosswordAnswer(crosswordAnswer: words, question: widget.question);
    if (kDebugMode) {
      debugPrint(words.toString());
    }
  }

  void drawLineForDefinedWord(String word) {
    List<int> getIndexForDefinedWordHorizontally = CrosswordHelper.getIndexForDefinedWordHorizontally(word: word, listChars: listChars.value);
    List<int> getIndexForDefinedWordVertically = CrosswordHelper.getIndexForDefinedWordVertically(word: word, listChars: listChars.value);
    List<int> getIndexForDefinedWordDiagonally = CrosswordHelper.getIndexForDefinedWordDiagonally(word: word, listChars: listChars.value);

    if (getIndexForDefinedWordHorizontally.isEmpty && getIndexForDefinedWordVertically.isEmpty && getIndexForDefinedWordDiagonally.isEmpty) return;

    if (getIndexForDefinedWordHorizontally.isNotEmpty) {
      startPoint = calculateOffsetForIndex(getIndexForDefinedWordHorizontally[0]);
      endPoint = calculateOffsetForIndex(getIndexForDefinedWordHorizontally[1]);
      drawWordLine();
    }

    if (getIndexForDefinedWordVertically.isNotEmpty) {
      startPoint = calculateOffsetForIndex(getIndexForDefinedWordVertically[0]);
      endPoint = calculateOffsetForIndex(getIndexForDefinedWordVertically[1]);
      drawWordLine();
    }

    if (getIndexForDefinedWordDiagonally.isNotEmpty) {
      startPoint = calculateOffsetForIndex(getIndexForDefinedWordDiagonally[0]);
      endPoint = calculateOffsetForIndex(getIndexForDefinedWordDiagonally[1]);
      drawWordLine();
    }
  }

  void drawWordLine() {
    color = generateRandomColor();
    lineList.add(WordLine(offsets: [startPoint!, endPoint!], color: color!, letters: listChars.value, acceptReversedDirection: acceptReversedDirection));
    //get the last line drawn from the list
    List<Offset> usedOffsets = lineList.last.getTotalOffsets;

    if (mounted) {
      setState(() {
        //Check if the line can be drawn on specific angles
        if (lineList.last.offsets.map((e) => e.getSmallerOffset).toSet().length > 1 &&
            (((drawHorizontalLine) ? isHorizontalLine(lineList.last.offsets) : false) || ((drawVerticalLine) ? isVerticalLine(lineList.last.offsets) : false) || ((drawCrossLine) ? isCrossLine(lineList.last.offsets) : false))) {
          //Check Duplicate Name
          List<WordLine> lineListExceptLast = [...lineList];
          lineListExceptLast.removeLast();

          String lastWord = lineList.last.word;
          String reversedLastWord = lastWord.split('').reversed.join('');

          if (lineListExceptLast.map((e) => e.word).contains(lastWord) || lineListExceptLast.map((e) => e.word).contains(reversedLastWord)) {
            startPoint = null;
            endPoint = null;
            lineList.removeLast();
            return;
          }

          selectedOffsets.addAll(usedOffsets);
          // //return a list of word
          onLineDrawn(lineList.map((e) => e.word).toList());
        } else {
          startPoint = null;
          endPoint = null;
          lineList.removeLast();
        }
      });
    }
  }

  LetterOffset calculateOffsetForIndex(int index) {
    int row = index ~/ listChars.value[0].length; // Calculate row index
    int col = index % listChars.value[0].length; // Calculate column index

    double x = col * spacing.dx; // Calculate x-coordinate based on column index and spacing
    double y = row * spacing.dy; // Calculate y-coordinate based on row index and spacing

    return LetterOffset(offset: Offset(x, y), spacing: spacing);
  }

  @override
  void initState() {
    super.initState();
    listChars = ValueNotifier<List<List<String>>>([]);
    //answerList = ValueNotifier<List<CrosswordAnswer>>([]);
    charsDone = ValueNotifier<List<int>>([]);
    lineDecoration = LineDecoration(lineColors: List.generate(100, (index) => generateRandomListColor()).toList());

    wl = widget.question.crosswordAnswers ?? [];
    numBoxPerRow = widget.question.crosswordGrid ?? 5;
    generateCrossWord();
  }

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: isDragging,
      builder: (context, value, child) {
        return ListView(
          padding: EdgeInsets.zero,
          physics: value == true ? const NeverScrollableScrollPhysics() : null,
          primary: false,
          children: [
            ViewQuestionContent(question: widget.question),

            drawCrossBox(),
            SizedBox(height: kSpacing * 2),
            //drawAnswerList(),
            //const SizedBox(height: 30),
          ],
        );
      },
    );
  }

  Widget drawCrossBox() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Calculate size based on desktop or mobile
        final double gridSize = constraints.maxWidth > 600 ? 600 : constraints.maxWidth;
        final double space = gridSize / numBoxPerRow;
        spacing = Offset(space, space);

        return Align(
          alignment: Alignment.topLeft,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (PointerDownEvent details) {
                color = generateRandomColor();
                isDragging.value = true;
                setState(() {
                  startPoint = LetterOffset(offset: details.localPosition, spacing: spacing);
                  endPoint = LetterOffset(offset: details.localPosition, spacing: spacing);
                  lineList.add(
                    WordLine(
                      offsets: [startPoint!, endPoint!],
                      color: color!,
                      letters: listChars.value,
                      acceptReversedDirection: acceptReversedDirection,
                    ),
                  );
                });
              },
              onPointerMove: (PointerMoveEvent details) {
                setState(() {
                  // Get initial positions based on user interaction on the panel
                  final dx = details.localPosition.dx - startPoint!.offset.dx;
                  final dy = details.localPosition.dy - startPoint!.offset.dy;
                  double angle = atan2(dy, dx);
                  // Round the angle to the nearest multiple of 45 degrees
                  angle = (angle / (pi / 4)).round() * (pi / 4);
                  final length = sqrt(dx * dx + dy * dy);
                  // Get the restricted coordinates using the angle
                  final restrictedDx = cos(angle) * length;
                  final restrictedDy = sin(angle) * length;

                  // Use a custom class to get suitable conversions
                  LetterOffset c = LetterOffset(
                    offset: Offset(startPoint!.offset.dx + restrictedDx, startPoint!.offset.dy + restrictedDy),
                    spacing: spacing,
                  );

                  // Line can only be drawn by touching inside the panel
                  if (isWithinLimit(c)) {
                    endPoint = c;
                    lineList.last = WordLine(
                      offsets: [startPoint!, endPoint!],
                      color: color!,
                      letters: listChars.value,
                      acceptReversedDirection: acceptReversedDirection,
                    );
                  }
                });
              },
              onPointerUp: (PointerUpEvent details) async {
                isDragging.value = false;
                // Get the last line drawn from the list
                List<Offset> usedOffsets = lineList.last.getTotalOffsets;
                setState(() {
                  // Check if the line can be drawn on specific angles
                  if (lineList.last.offsets.map((e) => e.getSmallerOffset).toSet().length > 1 &&
                      (((drawHorizontalLine) ? isHorizontalLine(lineList.last.offsets) : false) || ((drawVerticalLine) ? isVerticalLine(lineList.last.offsets) : false) || ((drawCrossLine) ? isCrossLine(lineList.last.offsets) : false))) {
                    // Check for duplicate words
                    List<WordLine> lineListExceptLast = [...lineList];
                    lineListExceptLast.removeLast();

                    String lastWord = lineList.last.word;
                    String reversedLastWord = lastWord.split('').reversed.join('');

                    if (lineListExceptLast.map((e) => e.word).contains(lastWord) || lineListExceptLast.map((e) => e.word).contains(reversedLastWord)) {
                      startPoint = null;
                      endPoint = null;
                      lineList.removeLast();
                      lineList.removeWhere((element) => element.word == lastWord || element.word == reversedLastWord);
                      onLineDrawn(lineList.map((e) => e.word).toList());
                      return;
                    }

                    if (lineList.length > (widget.question.crosswordAnswers ?? []).length) {
                      startPoint = null;
                      endPoint = null;
                      lineList.removeLast();
                      AppSnackbar.error(context, 'You are only allowed to choose ${(widget.question.crosswordAnswers ?? []).length} words');

                      return;
                    }

                    selectedOffsets.addAll(usedOffsets);
                    onLineDrawn(lineList.map((e) => e.word).toList());
                  } else {
                    startPoint = null;
                    endPoint = null;
                    lineList.removeLast();
                  }
                });
              },
              child: CustomPaint(
                painter: LinePainter(
                  lineDecoration: lineDecoration,
                  letters: listChars.value,
                  lineList: lineList,
                  textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: (20 - (numBoxPerRow - 5) * 0.8).clamp(13, 20)),
                  spacing: spacing,
                  hints: hints,
                ),
                size: Size(listChars.value.length * spacing.dx, listChars.value.first.length * spacing.dy),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CrosswordAnswer {
  bool done = false;
  int indexArray = 0;
  WSLocation wsLocation;
  List<int> answerLines = [];

  CrosswordAnswer(this.wsLocation, {required int numPerRow}) {
    indexArray = wsLocation.y * numPerRow + wsLocation.x;
  }

  void generateAnswerLine(int numPerRow) {
    answerLines = [];
    answerLines.addAll(
      List<int>.generate(wsLocation.overlap, (index) => generateIndexBasedOnAxis(wsLocation, index, numPerRow)),
    );
  }

  generateIndexBasedOnAxis(WSLocation wsLocation, int i, int numPerRow) {
    int x = wsLocation.x, y = wsLocation.y;
    if (wsLocation.orientation == WSOrientation.horizontal || wsLocation.orientation == WSOrientation.horizontalBack) {
      x = (wsLocation.orientation == WSOrientation.horizontal) ? x + i : x - i;
    } else {
      y = (wsLocation.orientation == WSOrientation.vertical) ? y + i : y - i;
    }

    return x + y * numPerRow;
  }
}
