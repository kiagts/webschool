import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:word_search_safety/word_search_safety.dart';

class CrosswordHelper {
  static List<int> getIndexForDefinedWordHorizontally({required String word, required List<List<String>> listChars}) {
    bool found = false;
    int startIdx = -1;
    int endIdx = -1;

    // Horizontal search
    for (int i = 0; i < listChars.length; i++) {
      String rowString = listChars[i].join('');
      if (rowString.contains(word)) {
        startIdx = i * listChars[i].length + rowString.indexOf(word);
        endIdx = startIdx + word.length - 1;
        if (kDebugMode) {
          debugPrint('Found $word horizontally in: $rowString (Start Index: $startIdx, End Index: $endIdx)');
        }
        found = true;
        return [startIdx, endIdx];
      }
    }

    // Horizontal reverse search
    if (!found) {
      for (int i = 0; i < listChars.length; i++) {
        String rowString = listChars[i].reversed.join('');
        if (rowString.contains(word)) {
          startIdx = i * listChars[i].length + (listChars[i].length - 1 - rowString.indexOf(word));
          endIdx = startIdx - word.length + 1;
          if (kDebugMode) {
            debugPrint('Found $word horizontally reversed in: $rowString (Start Index: $startIdx, End Index: $endIdx)');
          }
          found = true;
          return [startIdx, endIdx];
        }
      }
    }

    if (!found) {
      if (kDebugMode) {
        debugPrint('Did not find $word in the 2D array.');
      }
    }

    return [];
  }

  static List<int> getIndexForDefinedWordVertically({required String word, required List<List<String>> listChars}) {
    int startIdx = -1;
    int endIdx = -1;
    bool found = false;

    // Vertical search
    for (int i = 0; i < listChars[0].length; i++) {
      String colString = '';
      for (int j = 0; j < listChars.length; j++) {
        colString += listChars[j][i];
      }
      if (colString.contains(word)) {
        startIdx = colString.indexOf(word) * listChars[i].length + i;
        endIdx = (colString.indexOf(word) + word.length - 1) * listChars[i].length + i;
        if (kDebugMode) {
          debugPrint('Found $word vertically in column $i, start $startIdx to $endIdx');
        }
        found = true;
        return [startIdx, endIdx];
      }
    }

    // Vertical reverse search
    if (!found) {
      for (int i = 0; i < listChars[0].length; i++) {
        String colString = '';
        for (int j = listChars.length - 1; j >= 0; j--) {
          colString += listChars[j][i];
        }
        if (colString.contains(word)) {
          startIdx = (listChars.length - 1 - colString.indexOf(word)) * listChars[i].length + i;
          endIdx = ((listChars.length - 1 - colString.indexOf(word)) - word.length + 1) * listChars[i].length + i;
          if (kDebugMode) {
            debugPrint('Found $word vertically reversed in column $i, start $startIdx to $endIdx');
          }
          found = true;
          return [startIdx, endIdx];
        }
      }
    }

    if (!found) {
      if (kDebugMode) {
        debugPrint('Did not find $word in the 2D array.');
      }
    }

    return [];
  }

  static List<int> getIndexForDefinedWordDiagonally({required String word, required List<List<String>> listChars}) {
    int startIdx = -1;
    int endIdx = -1;
    bool found = false;

    // Diagonal search (top-left to right-bottom)
    if (!found) {
      for (int i = 0; i < listChars.length; i++) {
        for (int j = 0; j < listChars[i].length; j++) {
          // Check diagonal starting from (i, j)
          String diagonalString = '';
          int x = i;
          int y = j;
          while (x < listChars.length && y < listChars[x].length) {
            diagonalString += listChars[x][y];
            if (diagonalString.contains(word)) {
              startIdx = (x - word.length + 1) * listChars[x].length + (y - word.length + 1);
              endIdx = (x) * listChars[x].length + y;
              if (kDebugMode) {
                debugPrint('Found $word diagonally top-left to right-bottom, start $startIdx to $endIdx');
              }
              found = true;
              return [startIdx, endIdx];
            }
            x++;
            y++;
          }
          if (found) {
            break;
          }
        }
        if (found) {
          break;
        }
      }
    }

    // Diagonal search (top-right to left-bottom)
    if (!found) {
      for (int i = 0; i < listChars.length; i++) {
        for (int j = listChars[i].length - 1; j >= 0; j--) {
          // Check diagonal starting from (i, j)
          String diagonalString = '';
          int x = i;
          int y = j;
          while (x < listChars.length && y >= 0) {
            diagonalString += listChars[x][y];
            if (diagonalString.contains(word)) {
              startIdx = (x - word.length + 1) * listChars[x].length + (y + word.length - 1);
              endIdx = (x) * listChars[x].length + y;
              if (kDebugMode) {
                debugPrint('Found $word diagonally top-right to left-bottom, start $startIdx to $endIdx');
              }
              found = true;
              return [startIdx, endIdx];
            }
            x++;
            y--;
          }
          if (found) {
            break;
          }
        }
        if (found) {
          break;
        }
      }
    }

    // Diagonal search (bottom-left to top-right)
    if (!found) {
      for (int i = listChars.length - 1; i >= 0; i--) {
        for (int j = 0; j < listChars[i].length; j++) {
          // Check diagonal starting from (i, j)
          String diagonalString = '';
          int x = i;
          int y = j;
          while (x >= 0 && y < listChars[x].length) {
            diagonalString += listChars[x][y];
            if (diagonalString.contains(word)) {
              startIdx = (x + word.length - 1) * listChars[x].length + (y - word.length + 1);
              endIdx = (x) * listChars[x].length + y;
              if (kDebugMode) {
                debugPrint('Found $word diagonally bottom-left to top-right, start $startIdx to $endIdx');
              }
              found = true;
              return [startIdx, endIdx];
            }
            x--;
            y++;
          }
          if (found) {
            break;
          }
        }
        if (found) {
          break;
        }
      }
    }

    // Diagonal search (bottom-right to top-left)
    if (!found) {
      for (int i = listChars.length - 1; i >= 0; i--) {
        for (int j = listChars[i].length - 1; j >= 0; j--) {
          // Check diagonal starting from (i, j)
          String diagonalString = '';
          int x = i;
          int y = j;
          while (x >= 0 && y >= 0) {
            diagonalString += listChars[x][y];
            if (diagonalString.contains(word)) {
              startIdx = (x + word.length - 1) * listChars[x].length + (y + word.length - 1);
              endIdx = (x) * listChars[x].length + y;
              if (kDebugMode) {
                debugPrint('Found $word diagonally bottom-right to top-left, start $startIdx to $endIdx');
              }
              found = true;
              return [startIdx, endIdx];
            }
            x--;
            y--;
          }
          if (found) {
            break;
          }
        }
        if (found) {
          break;
        }
      }
    }

    if (!found) {
      if (kDebugMode) {
        debugPrint('Did not find $word in the 2D array.');
      }
    }

    return [];
  }

  static Future<List<List<String>>> generatePuzzleFromWords(List<String> words, int numBoxPerRow) async {
    final WordSearchSafety wordSearch = WordSearchSafety();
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
      // Ensure deterministic generation by setting a fixed random seed
      preferOverlap: true,
    );

    final WSNewPuzzle newPuzzle = wordSearch.newPuzzle(words, ws);

    if (newPuzzle.errors!.isEmpty && newPuzzle.puzzle != null) {
      if (kDebugMode) {
        debugPrint('Generated puzzle for words: $words');
        debugPrint('Puzzle grid: ${newPuzzle.puzzle}');
      }
      return newPuzzle.puzzle!;
    } else {
      if (kDebugMode) {
        debugPrint('Failed to generate puzzle. Errors: ${newPuzzle.errors}');
      }
      // Return an empty grid as a fallback
      return List.generate(numBoxPerRow, (_) => List.generate(numBoxPerRow, (_) => ''));
    }
  }
}

extension TransposeMatrixExtension on List<List<String>> {
  List<List<String>> transpose() {
    if (isEmpty || this[0].isEmpty) {
      throw ArgumentError("List must not be empty.");
    }

    int rows = length;
    int cols = this[0].length;

    // Initialize the transposed list with empty lists
    List<List<String>> transposedList = List.generate(cols, (_) => []);

    for (int i = 0; i < rows; i++) {
      if (this[i].length != cols) {
        throw ArgumentError("Input list must have consistent row lengths.");
      }
      for (int j = 0; j < cols; j++) {
        transposedList[j].add(this[i][j]);
      }
    }

    return transposedList;
  }
}

class LetterOffset {
  final Offset spacing;
  final Offset offset;

  LetterOffset({
    required this.offset,
    required this.spacing,
  });

  // Get the smaller converted offsets ex:(0,0.. 0,1)
  Offset get getSmallerOffset {
    return Offset((offset.dx ~/ spacing.dx).toDouble(), (offset.dy ~/ spacing.dy).toDouble());
  }

  // Get the bigger offsets by filtering the spacing horizontally and vertically ex:(0,0..0,30) when spacing set to 30
  Offset get getBiggerOffset {
    Offset smallOffset = getSmallerOffset;
    return Offset(smallOffset.dx * spacing.dx + spacing.dx / 2, smallOffset.dy * spacing.dy + spacing.dy / 2);
  }
}

class LineDecoration {
  final List<Color>? lineColors;
  final Color? incorrectColor;
  final Color? correctColor;
  final double? strokeWidth;
  final StrokeCap? strokeCap;

  const LineDecoration({
    this.lineColors = const [Colors.blue],
    this.incorrectColor,
    this.correctColor,
    this.strokeWidth = 20,
    this.strokeCap = StrokeCap.round,
  });
}

class LinePainter extends CustomPainter {
  final List<WordLine> lineList;
  final List<List<String>> letters;
  final Offset spacing;
  final List<String> hints;
  final Color? correctColor;
  final TextStyle? textStyle;
  final LineDecoration? lineDecoration;

  LinePainter({
    this.textStyle = const TextStyle(color: Colors.black, fontSize: 16),
    this.lineDecoration = const LineDecoration(),
    required this.letters,
    required this.lineList,
    required this.spacing,
    required this.hints,
    this.correctColor = Colors.green,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = lineDecoration!.strokeWidth!
      ..isAntiAlias = true
      ..strokeCap = lineDecoration!.strokeCap!;

    // Paint lines on the grid
    for (var points in lineList) {
      // Set the line color
      paint.color = points.color;
      for (int i = 0; i < points.offsets.length - 1; i++) {
        canvas.drawLine(points.offsets[i].getBiggerOffset, points.offsets[i + 1].getBiggerOffset, paint);
      }
    }

    // Paint texts on the grid
    for (int i = 0; i < letters.length; i++) {
      for (int j = 0; j < letters.first.length; j++) {
        double x = j.toDouble() * spacing.dx + spacing.dx / 2;
        double y = i.toDouble() * spacing.dy + spacing.dy / 2;

        // Draw letters
        TextPainter painter = TextPainter(
          text: TextSpan(
            text: letters[i][j].toUpperCase(),
            style: textStyle,
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        );
        painter.layout();
        painter.paint(canvas, Offset(x - painter.width / 2, y - painter.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(LinePainter oldDelegate) => true;
}

class WordLine extends ChangeNotifier {
  final List<List<String>> letters;
  final List<LetterOffset> offsets;
  final bool acceptReversedDirection;
  Color color;

  int xSign = 0;
  int ySign = 0;

  WordLine({
    required this.offsets,
    required this.color,
    required this.letters,
    this.acceptReversedDirection = false,
  });

  // Get all the offsets that fell in a drawn line
  List<Offset> get getTotalOffsets {
    Offset firstOffset = offsets.first.getSmallerOffset;
    Offset lastOffset = offsets.last.getSmallerOffset;

    if (firstOffset == lastOffset) {
      return [firstOffset, lastOffset];
    } else if (firstOffset.dx == lastOffset.dx) {
      // xSign indicates the draw direction when the line is horizontal
      xSign = (lastOffset.dy - firstOffset.dy) ~/ (firstOffset.dy - lastOffset.dy).abs();
      return List.generate((firstOffset.dy - lastOffset.dy).abs().toInt() + 1, (index) => Offset(firstOffset.dx, firstOffset.dy + index * xSign));
    } else if (firstOffset.dy == lastOffset.dy) {
      // ySign indicates the draw direction when the line is vertical
      ySign = (lastOffset.dx - firstOffset.dx) ~/ (firstOffset.dx - lastOffset.dx).abs();
      return List.generate((firstOffset.dx - lastOffset.dx).abs().toInt() + 1, (index) => Offset(firstOffset.dx + index * ySign, firstOffset.dy));
    } else {
      // xSign and ySign both indicate the draw direction when the line is cross towards 4 corners
      ySign = (lastOffset.dy - firstOffset.dy) ~/ (firstOffset.dy - lastOffset.dy).abs();
      xSign = (lastOffset.dx - firstOffset.dx) ~/ (firstOffset.dx - lastOffset.dx).abs();
      return List.generate((firstOffset.dy - lastOffset.dy).abs().toInt() + 1, (index) => Offset(firstOffset.dx + index * xSign, firstOffset.dy + index * ySign));
    }
  }

  // Set the line color
  set setColor(Color c) {
    color = c;
    notifyListeners();
  }

  // Return the Word based on the selected letters
  String get word {
    List<Offset> totalOffsets = getTotalOffsets;
    String word = totalOffsets
        .map((e) {
          int x = e.dx.toInt();
          int y = e.dy.toInt();

          if (x >= letters.length) {
            x = letters.length - 1;
          }
          if (x < 0) {
            x = 0;
          }
          if (y >= letters.first.length) {
            y = letters.first.length - 1;
          }
          if (y < 0) {
            y = 0;
          }

          return letters[y][x];
        })
        .toList()
        .join();
    // Identifies if the line can be drawn on a reversed direction or not.
    if (acceptReversedDirection) {
      return word;
    } else {
      return xSign + ySign < 0 ? word.split('').reversed.join() : word;
    }
  }
}
