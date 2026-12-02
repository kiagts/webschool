import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';

class FacilityCategorySummary {
  final String categoryId;
  final String categoryName;
  int count = 0;
  double totalValue = 0;
  int goodCount = 0;
  int damagedCount = 0;
  int lostCount = 0;

  FacilityCategorySummary({
    required this.categoryId,
    required this.categoryName,
  });
}

class FacilitySemesterReceiptSummary {
  final String semesterKey;
  final String academicYear;
  final int semester;
  int txCount = 0;
  int totalUnits = 0;
  double totalValue = 0;

  FacilitySemesterReceiptSummary({
    required this.semesterKey,
    required this.academicYear,
    required this.semester,
  });

  String get label =>
      FacilitySemesterHelper.formatSemesterLabel(academicYear, semester);
  String get shortLabel => FacilitySemesterHelper.formatSemesterLabel(
    academicYear,
    semester,
    shortLabel: true,
  );
}

// =============================================================================
// PURE DART ISO/IEC 18004 QR CODE ENCODER (VERSION 2 & 3, ECC-L, MASK 0)
// 100% SCANNABLE BY MOBILE CAMERA & HARDWARE QR SCANNERS — ZERO DEPENDENCIES!
// =============================================================================
class FacilityQrEncoder {
  static List<List<bool>> encode(String input) {
    final bytes = utf8.encode(input.trim().isEmpty ? 'INV-0001' : input.trim());
    final bool useV3 = bytes.length > 32;
    final int version = useV3 ? 3 : 2;
    final int size = version * 4 + 17;
    final int dataCw = useV3 ? 55 : 34;
    final int ecCw = useV3 ? 15 : 10;
    final List<int> payload = bytes.length > (dataCw - 2)
        ? bytes.sublist(0, dataCw - 2)
        : bytes;

    final List<int> bits = [];
    void pushBits(int val, int len) {
      for (int i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    pushBits(0x04, 4); // Byte mode
    pushBits(payload.length, 8);
    for (final b in payload) {
      pushBits(b, 8);
    }
    final int maxBits = dataCw * 8;
    for (int i = 0; i < 4 && bits.length < maxBits; i++) {
      bits.add(0);
    }
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    final List<int> dataBytes = [];
    for (int i = 0; i < bits.length; i += 8) {
      int v = 0;
      for (int j = 0; j < 8; j++) {
        v = (v << 1) | bits[i + j];
      }
      dataBytes.add(v);
    }
    int padToggle = 0;
    while (dataBytes.length < dataCw) {
      dataBytes.add(padToggle.isEven ? 0xEC : 0x11);
      padToggle++;
    }

    final List<int> ecBytes = _reedSolomon(dataBytes, ecCw);
    final List<int> allCodewords = [...dataBytes, ...ecBytes];

    final List<List<bool>> mat = List.generate(
      size,
      (_) => List.filled(size, false),
    );
    final List<List<bool>> isFunc = List.generate(
      size,
      (_) => List.filled(size, false),
    );

    void setFunc(int r, int c, bool dark) {
      if (r >= 0 && r < size && c >= 0 && c < size) {
        mat[r][c] = dark;
        isFunc[r][c] = true;
      }
    }

    void drawFinder(int top, int left) {
      for (int dy = -1; dy <= 7; dy++) {
        for (int dx = -1; dx <= 7; dx++) {
          final int r = top + dy, c = left + dx;
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final bool inSep = dy == -1 || dy == 7 || dx == -1 || dx == 7;
          final bool dark =
              !inSep &&
              (dy == 0 ||
                  dy == 6 ||
                  dx == 0 ||
                  dx == 6 ||
                  (dy >= 2 && dy <= 4 && dx >= 2 && dx <= 4));
          setFunc(r, c, dark);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    final int alignCenter = useV3 ? 22 : 18;
    for (int dy = -2; dy <= 2; dy++) {
      for (int dx = -2; dx <= 2; dx++) {
        final bool dark =
            dy.abs() == 2 || dx.abs() == 2 || (dy == 0 && dx == 0);
        setFunc(alignCenter + dy, alignCenter + dx, dark);
      }
    }

    for (int i = 8; i < size - 8; i++) {
      setFunc(6, i, i.isEven);
      setFunc(i, 6, i.isEven);
    }

    for (int i = 0; i <= 8; i++) {
      if (!isFunc[8][i]) setFunc(8, i, false);
      if (!isFunc[i][8]) setFunc(i, 8, false);
    }
    for (int i = 0; i < 8; i++) {
      setFunc(8, size - 1 - i, false);
      setFunc(size - 1 - i, 8, false);
    }
    setFunc(size - 8, 8, true);

    int bitIdx = 0;
    final int totalBits = allCodewords.length * 8;
    bool upward = true;
    for (int right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (int step = 0; step < size; step++) {
        final int r = upward ? (size - 1 - step) : step;
        for (int j = 0; j < 2; j++) {
          final int c = right - j;
          if (!isFunc[r][c]) {
            bool bit = false;
            if (bitIdx < totalBits) {
              bit =
                  ((allCodewords[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) == 1;
              bitIdx++;
            }
            if ((r + c) % 2 == 0) bit = !bit;
            mat[r][c] = bit;
          }
        }
      }
      upward = !upward;
    }

    const int fmt = 0x77C4;
    for (int i = 0; i <= 5; i++) {
      mat[i][8] = ((fmt >> i) & 1) == 1;
    }
    mat[7][8] = ((fmt >> 6) & 1) == 1;
    mat[8][8] = ((fmt >> 7) & 1) == 1;
    mat[8][7] = ((fmt >> 8) & 1) == 1;
    for (int i = 9; i < 15; i++) {
      mat[8][14 - i] = ((fmt >> i) & 1) == 1;
    }
    for (int i = 0; i < 8; i++) {
      mat[8][size - 1 - i] = ((fmt >> i) & 1) == 1;
    }
    for (int i = 8; i < 15; i++) {
      mat[size - 15 + i][8] = ((fmt >> i) & 1) == 1;
    }

    return mat;
  }

  static int _gfMul(int a, int b) {
    int res = 0;
    int x = a, y = b;
    for (int i = 0; i < 8; i++) {
      if ((y & 1) != 0) res ^= x;
      final bool hi = (x & 0x80) != 0;
      x = (x << 1) & 0xFF;
      if (hi) x ^= 0x1D;
      y >>= 1;
    }
    return res;
  }

  static List<int> _reedSolomon(List<int> data, int ecCount) {
    List<int> gen = [1];
    int root = 1;
    for (int i = 0; i < ecCount; i++) {
      final next = List<int>.filled(gen.length + 1, 0);
      for (int j = 0; j < gen.length; j++) {
        next[j] ^= gen[j];
        next[j + 1] ^= _gfMul(gen[j], root);
      }
      gen = next;
      root = _gfMul(root, 2);
    }

    final rem = List<int>.filled(ecCount, 0);
    for (final b in data) {
      final factor = b ^ rem[0];
      for (int i = 0; i < ecCount - 1; i++) {
        rem[i] = rem[i + 1];
      }
      rem[ecCount - 1] = 0;
      for (int i = 0; i < ecCount; i++) {
        rem[i] ^= _gfMul(gen[i + 1], factor);
      }
    }
    return rem;
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER (STIKER QR, INVENTARIS, KIR, BAST, OPNAME, DISPOSAL)
// =============================================================================
class FacilityPdfBuilder {
  static String _esc(String input) {
    final sanitized = input
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('•', '|')
        .replaceAll('…', '..')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized
        .replaceAll('\\', '\\\\')
        .replaceAll('(', '\\(')
        .replaceAll(')', '\\)');
  }

  static String _clip(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    if (maxChars <= 2) return text.substring(0, maxChars);
    return '${text.substring(0, maxChars - 2)}..';
  }

  static void _drawText(
    StringBuffer sb, {
    required String font,
    required double size,
    required double x,
    required double y,
    required String text,
  }) {
    sb.writeln(
      'BT /$font $size Tf ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_esc(text)}) Tj ET',
    );
  }

  static void _drawVectorQr(
    StringBuffer sb, {
    required String code,
    required double x,
    required double y,
    required double size,
  }) {
    final matrix = FacilityQrEncoder.encode(code);
    final int n = matrix.length;
    final double cell = size / n;
    sb.writeln('0 0 0 rg');
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          final double px = x + c * cell;
          final double py = y + (n - 1 - r) * cell;
          sb.writeln(
            '${px.toStringAsFixed(2)} ${py.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} re f',
          );
        }
      }
    }
  }

  static void _drawVectorArc(
    StringBuffer sb, {
    required double cx,
    required double cy,
    required double r,
    required double startAngle,
    required double sweepAngle,
    required double strokeWidth,
    required String rgbStroke,
  }) {
    if (sweepAngle.abs() < 0.001) return;
    sb.writeln('$rgbStroke RG ${strokeWidth.toStringAsFixed(2)} w 0 J');
    final int segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 16);
    final double segAngle = sweepAngle / segments;
    final double k = (4.0 / 3.0) * math.tan(segAngle / 4.0);
    double a1 = startAngle;
    sb.write(
      '${(cx + r * math.cos(a1)).toStringAsFixed(2)} ${(cy + r * math.sin(a1)).toStringAsFixed(2)} m ',
    );
    for (int i = 0; i < segments; i++) {
      final double a2 = a1 + segAngle;
      final double c1 = math.cos(a1), s1 = math.sin(a1);
      final double c2 = math.cos(a2), s2 = math.sin(a2);
      final double x0 = cx + r * c1, y0 = cy + r * s1;
      final double x3 = cx + r * c2, y3 = cy + r * s2;
      final double x1 = x0 - k * r * s1, y1 = y0 + k * r * c1;
      final double x2 = x3 + k * r * s2, y2 = y3 - k * r * c2;
      sb.write(
        '${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} ${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c ',
      );
      a1 = a2;
    }
    sb.writeln('S');
  }

  /// 1. Cetak Lembar Stiker QR Code Minimalis (3 kolom x 9 baris = 27 stiker/halaman A4)
  static Uint8List buildQrStickerSheetPdf({
    required String schoolName,
    required List<FacilityAssetModel> assets,
  }) {
    const double pageW = 595.28;
    const double pageH = 841.89;
    const double margin = 20.0;
    const int cols = 3;
    const int rows = 9;
    const double gapX = 8.0;
    const double gapY = 8.0;
    final double cardW = (pageW - margin * 2 - gapX * (cols - 1)) / cols;
    final double cardH = (pageH - margin * 2 - gapY * (rows - 1)) / rows;

    final List<String> pages = [];
    const int perPage = cols * rows;

    for (int start = 0; start < assets.length; start += perPage) {
      final sb = StringBuffer();
      final end = (start + perPage).clamp(0, assets.length);
      for (int i = start; i < end; i++) {
        final localIdx = i - start;
        final col = localIdx % cols;
        final row = localIdx ~/ cols;
        final a = assets[i];

        final double x = margin + col * (cardW + gapX);
        final double y = pageH - margin - (row + 1) * cardH - row * gapY;

        sb.writeln('1 1 1 rg 0.78 0.80 0.84 RG 0.5 w [2 2] 0 d');
        sb.writeln(
          '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${cardW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B [] 0 d',
        );

        final double qrSize = cardH - 16.0;
        _drawVectorQr(sb, code: a.assetCode, x: x + 8, y: y + 8, size: qrSize);

        final double tx = x + 8 + qrSize + 8;
        sb.writeln('0 0 0 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 7.6,
          x: tx,
          y: y + cardH - 20,
          text: _clip(a.name, 16),
        );
        _drawText(
          sb,
          font: 'F2',
          size: 6.8,
          x: tx,
          y: y + cardH - 32,
          text: _clip(a.assetCode, 18),
        );
        sb.writeln('0.35 0.35 0.35 rg');
        _drawText(
          sb,
          font: 'F1',
          size: 6.0,
          x: tx,
          y: y + cardH - 43,
          text: _clip('${a.effectiveAcademicYear} S${a.effectiveSemester}', 18),
        );
        _drawText(
          sb,
          font: 'F1',
          size: 6.0,
          x: tx,
          y: y + 11,
          text: _clip(schoolName, 20),
        );
      }
      pages.add(sb.toString());
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  /// 2. Cetak Daftar Inventaris Barang Modern (A4 Landscape + Semester Penerimaan)
  static Uint8List buildInventoryReportPdf({
    required String schoolName,
    String schoolAddress = '',
    String filterSummary = 'Seluruh Inventaris Sekolah',
    required String printedAt,
    required int totalAssets,
    required String totalValueFormatted,
    required int goodCount,
    required int minorDamageCount,
    required int heavyDamageCount,
    required int lostCount,
    required int availableCount,
    required int borrowedCount,
    required int maintenanceCount,
    required List<FacilityCategorySummary> categorySummaries,
    required List<FacilityAssetModel> assets,
    required String Function(String) conditionLabelFn,
    required String Function(String) statusLabelFn,
    required String Function(String) fundingLabelFn,
    required String Function(double) formatPriceFn,
  }) {
    const double pageW = 841.89;
    const double pageH = 595.28;
    const double margin = 28.0;
    final double contentW = pageW - margin * 2;
    final List<String> pages = [];

    final cols = [
      (title: 'No', width: 20.0),
      (title: 'Kode Barang', width: 62.0),
      (title: 'Kode Inventaris', width: 78.0),
      (title: 'Nama Barang & Merek', width: 130.0),
      (title: 'Kategori', width: 64.0),
      (title: 'Lokasi / Ruang', width: 70.0),
      (title: 'Semester Terima', width: 74.0),
      (title: 'Sumber Dana', width: 58.0),
      (title: 'Qty', width: 24.0),
      (title: 'B/P/R/H', width: 48.0),
      (title: 'Total Nilai', width: 74.0),
      (title: 'Kondisi', width: 44.0),
      (title: 'Status', width: 39.89),
    ];

    int idx = 0;
    bool firstPage = true;
    while (idx < assets.length || firstPage) {
      final sb = StringBuffer();
      double curY = pageH - margin;

      sb.writeln('0.96 0.97 0.99 rg 0.86 0.89 0.94 RG 0.7 w');
      sb.writeln('$margin ${curY - 52} $contentW 52 re B');
      sb.writeln('0.14 0.30 0.62 rg');
      sb.writeln('$margin ${curY - 52} 5 52 re f');
      sb.writeln('0.10 0.14 0.24 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 12.0,
        x: margin + 15,
        y: curY - 16,
        text: 'DAFTAR INVENTARIS SARANA & PRASARANA SEKOLAH',
      );
      sb.writeln('0.20 0.35 0.65 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 8.5,
        x: margin + 15,
        y: curY - 29,
        text: _clip(
          schoolName.toUpperCase() +
              (schoolAddress.trim().isNotEmpty ? '  |  $schoolAddress' : ''),
          98,
        ),
      );
      sb.writeln('0.42 0.48 0.58 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 7.4,
        x: margin + 15,
        y: curY - 42,
        text: 'Cakupan: ${_clip(filterSummary, 68)}   |   Dicetak: $printedAt',
      );

      final double pillW = 162.0;
      final double pillX = margin + contentW - pillW - 10;
      sb.writeln('0.14 0.30 0.62 rg');
      sb.writeln('${pillX.toStringAsFixed(1)} ${curY - 42} $pillW 32 re f');
      sb.writeln('0.82 0.90 1.00 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 6.6,
        x: pillX + 10,
        y: curY - 21,
        text: 'TOTAL NILAI PEROLEHAN ($totalAssets UNIT)',
      );
      sb.writeln('1 1 1 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.2,
        x: pillX + 10,
        y: curY - 34,
        text: _clip(totalValueFormatted, 22),
      );

      curY -= 62;

      if (firstPage) {
        final kpiCards = [
          (
            label: 'TOTAL UNIT',
            val: '$totalAssets',
            sub: '${assets.length} kode aset',
            rgb: '0.24 0.45 0.85',
          ),
          (
            label: 'TERSEDIA',
            val: '$availableCount',
            sub: 'Siap digunakan',
            rgb: '0.12 0.66 0.38',
          ),
          (
            label: 'DIPINJAM',
            val: '$borrowedCount',
            sub: 'Sedang keluar',
            rgb: '0.88 0.62 0.12',
          ),
          (
            label: 'RUSAK / SERVIS',
            val: '${minorDamageCount + heavyDamageCount + maintenanceCount}',
            sub: 'R:$minorDamageCount B:$heavyDamageCount S:$maintenanceCount',
            rgb: '0.85 0.36 0.32',
          ),
          (
            label: 'HILANG',
            val: '$lostCount',
            sub: 'Perlu tindak lanjut',
            rgb: '0.45 0.52 0.62',
          ),
        ];
        const double kpiGap = 8.0;
        final double kpiW =
            (contentW - kpiGap * (kpiCards.length - 1)) / kpiCards.length;
        const double kpiH = 38.0;
        for (int k = 0; k < kpiCards.length; k++) {
          final kx = margin + k * (kpiW + kpiGap);
          final ky = curY - kpiH;
          sb.writeln('1 1 1 rg 0.88 0.91 0.95 RG 0.7 w');
          sb.writeln(
            '${kx.toStringAsFixed(1)} ${ky.toStringAsFixed(1)} ${kpiW.toStringAsFixed(1)} $kpiH re B',
          );
          sb.writeln('${kpiCards[k].rgb} rg');
          sb.writeln(
            '${kx.toStringAsFixed(1)} ${(curY - 3).toStringAsFixed(1)} ${kpiW.toStringAsFixed(1)} 3 re f',
          );
          sb.writeln('0.45 0.50 0.58 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 6.3,
            x: kx + 8,
            y: curY - 12,
            text: kpiCards[k].label,
          );
          sb.writeln('0.10 0.14 0.22 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 11.0,
            x: kx + 8,
            y: curY - 24,
            text: kpiCards[k].val,
          );
          sb.writeln('0.48 0.54 0.62 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 6.2,
            x: kx + 8,
            y: curY - 33,
            text: _clip(kpiCards[k].sub, 22),
          );
        }
        curY -= (kpiH + 10);

        const double cardH = 98.0;
        const double gap = 10.0;
        const double c1W = 235.0;
        final double c2W = contentW - c1W - gap;
        final double c1y = curY - cardH;

        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.7 w');
        sb.writeln(
          '$margin ${c1y.toStringAsFixed(1)} ${c1W.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B',
        );
        sb.writeln('0.12 0.16 0.24 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 7.8,
          x: margin + 10,
          y: curY - 14,
          text: 'DISTRIBUSI KONDISI ASET',
        );

        final double cx = margin + 48;
        final double cy = c1y + (cardH - 14) / 2;
        _drawVectorArc(
          sb,
          cx: cx,
          cy: cy,
          r: 26,
          startAngle: 0,
          sweepAngle: math.pi * 2,
          strokeWidth: 8,
          rgbStroke: '0.90 0.92 0.95',
        );
        final segs = [
          (label: 'Baik', count: goodCount, rgb: '0.14 0.76 0.42'),
          (
            label: 'Rusak Ringan',
            count: minorDamageCount,
            rgb: '0.96 0.76 0.24',
          ),
          (
            label: 'Rusak Berat',
            count: heavyDamageCount,
            rgb: '0.90 0.42 0.39',
          ),
          (label: 'Hilang', count: lostCount, rgb: '0.58 0.64 0.72'),
        ];
        final totC = segs.fold(0, (a, b) => a + b.count);
        if (totC > 0) {
          double ang = math.pi / 2;
          for (final s in segs) {
            if (s.count <= 0) continue;
            final sweep = -(s.count / totC) * math.pi * 2;
            _drawVectorArc(
              sb,
              cx: cx,
              cy: cy,
              r: 26,
              startAngle: ang,
              sweepAngle: sweep,
              strokeWidth: 8,
              rgbStroke: s.rgb,
            );
            ang += sweep;
          }
        }
        final goodPct = totC > 0
            ? ((goodCount / totC) * 100).toStringAsFixed(0)
            : '0';
        sb.writeln('0.08 0.12 0.20 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 9.2,
          x: cx - 10,
          y: cy + 1,
          text: '$goodPct%',
        );
        sb.writeln('0.45 0.50 0.58 rg');
        _drawText(
          sb,
          font: 'F1',
          size: 6.0,
          x: cx - 8,
          y: cy - 7,
          text: 'Baik',
        );

        double ly = curY - 30;
        for (final s in segs) {
          sb.writeln('${s.rgb} rg');
          sb.writeln(
            '${(margin + 90).toStringAsFixed(1)} ${(ly + 1).toStringAsFixed(1)} 5.0 5.0 re f',
          );
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 6.9,
            x: margin + 99,
            y: ly + 1,
            text: '${s.label}: ${s.count}',
          );
          ly -= 14.5;
        }

        final double c2x = margin + c1W + gap;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.7 w');
        sb.writeln(
          '${c2x.toStringAsFixed(1)} ${c1y.toStringAsFixed(1)} ${c2W.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B',
        );
        sb.writeln('0.12 0.16 0.24 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 7.8,
          x: c2x + 10,
          y: curY - 14,
          text: 'REKAPITULASI PER KATEGORI BARANG',
        );

        final topCats = categorySummaries.take(5).toList();
        final int maxCat = topCats.isNotEmpty
            ? topCats.map((e) => e.count).reduce(math.max)
            : 1;
        double by = curY - 30;
        for (final c in topCats) {
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 6.9,
            x: c2x + 10,
            y: by + 1,
            text: _clip(c.categoryName, 22),
          );
          final double barX = c2x + 124;
          final double barMaxW = c2W - 242;
          final double fillW = maxCat > 0
              ? (barMaxW * (c.count / maxCat)).clamp(2.0, barMaxW)
              : 2.0;
          sb.writeln('0.91 0.93 0.96 rg');
          sb.writeln(
            '${barX.toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${barMaxW.toStringAsFixed(1)} 6.5 re f',
          );
          sb.writeln('0.24 0.45 0.85 rg');
          sb.writeln(
            '${barX.toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${fillW.toStringAsFixed(1)} 6.5 re f',
          );
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 6.7,
            x: barX + barMaxW + 8,
            y: by + 1,
            text: '${c.count} unit (${formatPriceFn(c.totalValue)})',
          );
          by -= 14.5;
        }

        curY -= (cardH + 10);
        firstPage = false;
      }

      const double headerH = 19.0;
      sb.writeln('0.11 0.20 0.38 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in cols) {
        _drawText(
          sb,
          font: 'F2',
          size: 6.4,
          x: colX + 3,
          y: curY - 12.5,
          text: col.title,
        );
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.0;
      while (idx < assets.length && curY - rowH >= margin + 26) {
        final a = assets[idx];
        if (idx.isOdd) {
          sb.writeln('0.97 0.98 1.00 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.89 0.91 0.95 RG 0.4 w');
        sb.writeln(
          '$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S',
        );

        final String nameBrand = a.brandModel.isNotEmpty
            ? '${a.name} (${a.brandModel})'
            : a.name;
        final String qtySplit =
            '${a.goodQty}/${a.borrowedQty}/${a.damagedMinorQty + a.damagedHeavyQty}/${a.lostQty}';
        final String semShort =
            '${a.effectiveAcademicYear} ${a.effectiveSemester == 2 ? "Genap" : "Ganjil"}';
        final vals = [
          '${idx + 1}',
          _clip(a.itemCode.isNotEmpty ? a.itemCode : '-', 12),
          _clip(a.assetCode, 16),
          _clip(nameBrand, 26),
          _clip(a.categoryName, 12),
          _clip(a.locationName, 14),
          _clip(semShort, 15),
          _clip(fundingLabelFn(a.fundingSource), 12),
          '${a.quantity}',
          qtySplit,
          _clip(formatPriceFn(a.acquisitionPrice * a.quantity), 14),
          _clip(conditionLabelFn(a.condition), 9),
          _clip(statusLabelFn(a.status), 8),
        ];
        sb.writeln('0.14 0.19 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(
            sb,
            font: (i == 1 || i == 2 || i == 3) ? 'F2' : 'F1',
            size: 6.2,
            x: rx + 3,
            y: curY - 11.5,
            text: vals[i],
          );
          rx += cols[i].width;
        }
        curY -= rowH;
        idx++;
      }

      if (idx >= assets.length) {
        if (curY - 96 < margin + 22) {
          pages.add(sb.toString());
          final sigSb = StringBuffer();
          curY = pageH - margin - 20;
          _drawInventoryGrandTotalAndSignatures(
            sigSb,
            margin: margin,
            contentW: contentW,
            curY: curY,
            totalAssets: totalAssets,
            totalValueFormatted: totalValueFormatted,
            printedAt: printedAt,
          );
          pages.add(sigSb.toString());
        } else {
          _drawInventoryGrandTotalAndSignatures(
            sb,
            margin: margin,
            contentW: contentW,
            curY: curY - 4,
            totalAssets: totalAssets,
            totalValueFormatted: totalValueFormatted,
            printedAt: printedAt,
          );
          pages.add(sb.toString());
        }
      } else {
        pages.add(sb.toString());
      }
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(
        fSb,
        font: 'F1',
        size: 7.0,
        x: margin,
        y: 15,
        text:
            'Daftar Inventaris SARPRAS (B=Baik, P=Dipinjam, R=Rusak, H=Hilang) - $schoolName',
      );
      _drawText(
        fSb,
        font: 'F2',
        size: 7.0,
        x: pageW - margin - 66,
        y: 15,
        text: 'Halaman ${i + 1} / ${pages.length}',
      );
      pages[i] = fSb.toString();
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  static void _drawInventoryGrandTotalAndSignatures(
    StringBuffer sb, {
    required double margin,
    required double contentW,
    required double curY,
    required int totalAssets,
    required String totalValueFormatted,
    required String printedAt,
  }) {
    sb.writeln('0.93 0.96 1.00 rg 0.72 0.80 0.94 RG 0.7 w');
    sb.writeln('$margin ${curY - 19} $contentW 19 re B');
    sb.writeln('0.11 0.20 0.38 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 7.4,
      x: margin + 8,
      y: curY - 12.5,
      text: 'TOTAL REKAPITULASI INVENTARIS: $totalAssets UNIT',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 7.6,
      x: margin + contentW - 190,
      y: curY - 12.5,
      text: 'TOTAL NILAI: $totalValueFormatted',
    );

    final double sigY = curY - 36;
    sb.writeln('0.20 0.25 0.34 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.5,
      x: margin + 40,
      y: sigY,
      text: 'Mengetahui,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 7.8,
      x: margin + 40,
      y: sigY - 11,
      text: 'Kepala Sekolah',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 7.4,
      x: margin + 40,
      y: sigY - 50,
      text: '( ................................................ )',
    );

    final double rightX = margin + contentW - 210;
    _drawText(
      sb,
      font: 'F1',
      size: 7.5,
      x: rightX,
      y: sigY,
      text: 'Dicetak pada $printedAt',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 7.8,
      x: rightX,
      y: sigY - 11,
      text: 'Waka Sarpras / Pengurus Barang',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 7.4,
      x: rightX,
      y: sigY - 50,
      text: '( ................................................ )',
    );
  }

  /// 3. Cetak Kartu Inventaris Ruangan (KIR) Modern — Terintegrasi Master Ruangan & PJ Ruangan
  static Uint8List buildRoomInventoryKirPdf({
    required String schoolName,
    String schoolAddress = '',
    required String printedAt,
    required List<FacilityAssetModel> assets,
    Map<String, FacilityRoomModel> roomLookup = const {},
    required String Function(String) fundingLabelFn,
    required String Function(double) formatPriceFn,
  }) {
    const double pageW = 841.89;
    const double pageH = 595.28;
    const double margin = 28.0;
    final double contentW = pageW - margin * 2;
    final List<String> pages = [];

    final Map<String, List<FacilityAssetModel>> grouped = {};
    for (final a in assets) {
      final room = a.locationName.trim().isNotEmpty
          ? a.locationName.trim()
          : 'Tanpa Lokasi';
      grouped.putIfAbsent(room, () => []).add(a);
    }
    final rooms = grouped.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final cols = [
      (title: 'No', width: 22.0),
      (title: 'Kode Barang', width: 70.0),
      (title: 'Kode Inventaris', width: 88.0),
      (title: 'Nama Barang & Merek', width: 162.0),
      (title: 'Kategori', width: 72.0),
      (title: 'Semester Terima', width: 76.0),
      (title: 'Dana', width: 62.0),
      (title: 'Qty', width: 28.0),
      (title: 'Baik', width: 32.0),
      (title: 'Pinjam', width: 36.0),
      (title: 'Rsk/Hlg', width: 42.0),
      (title: 'Total Nilai', width: 95.89),
    ];

    for (final room in rooms) {
      final roomAssets = grouped[room]!;
      final roomMeta = roomLookup[room.toLowerCase()];
      int roomQty = 0;
      double roomVal = 0;
      for (final a in roomAssets) {
        roomQty += a.quantity;
        roomVal += a.acquisitionPrice * a.quantity;
      }

      int idx = 0;
      while (idx < roomAssets.length) {
        final sb = StringBuffer();
        double curY = pageH - margin;

        final roomCodeInfo = roomMeta != null
            ? ' [${roomMeta.code}${roomMeta.buildingName.isNotEmpty ? " - ${roomMeta.buildingName}" : ""}]'
            : '';

        sb.writeln('0.95 0.98 0.97 rg 0.76 0.89 0.85 RG 0.8 w');
        sb.writeln('$margin ${curY - 50} $contentW 50 re B');
        sb.writeln('0.05 0.58 0.53 rg');
        sb.writeln('$margin ${curY - 50} 5 50 re f');
        sb.writeln('0.08 0.14 0.22 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 11.4,
          x: margin + 15,
          y: curY - 16,
          text: _clip(
            'KARTU INVENTARIS RUANGAN (KIR)  -  ${room.toUpperCase()}$roomCodeInfo',
            92,
          ),
        );
        sb.writeln('0.10 0.45 0.42 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.2,
          x: margin + 15,
          y: curY - 29,
          text: _clip(
            schoolName +
                (schoolAddress.trim().isNotEmpty ? '  |  $schoolAddress' : ''),
            96,
          ),
        );
        sb.writeln('0.40 0.46 0.55 rg');
        final picInfo = (roomMeta != null && roomMeta.picName.isNotEmpty)
            ? '   |   PJ Ruang: ${roomMeta.picName}'
            : '';
        _drawText(
          sb,
          font: 'F1',
          size: 7.3,
          x: margin + 15,
          y: curY - 41,
          text: _clip(
            'Total: ${roomAssets.length} jenis ($roomQty unit)   |   Nilai: ${formatPriceFn(roomVal)}$picInfo   |   $printedAt',
            112,
          ),
        );

        curY -= 60;

        const double headerH = 19.0;
        sb.writeln('0.05 0.42 0.39 rg');
        sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
        sb.writeln('1 1 1 rg');
        double colX = margin;
        for (final col in cols) {
          _drawText(
            sb,
            font: 'F2',
            size: 6.6,
            x: colX + 3,
            y: curY - 12.5,
            text: col.title,
          );
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 17.5;
        while (idx < roomAssets.length && curY - rowH >= margin + 92) {
          final a = roomAssets[idx];
          if (idx.isOdd) {
            sb.writeln('0.96 0.99 0.98 rg');
            sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
          }
          sb.writeln('0.88 0.92 0.91 RG 0.4 w');
          sb.writeln(
            '$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S',
          );

          final semShort =
              '${a.effectiveAcademicYear} ${a.effectiveSemester == 2 ? "Genap" : "Ganjil"}';
          final vals = [
            '${idx + 1}',
            _clip(a.itemCode.isNotEmpty ? a.itemCode : '-', 14),
            _clip(a.assetCode, 17),
            _clip(
              a.brandModel.isNotEmpty ? '${a.name} (${a.brandModel})' : a.name,
              31,
            ),
            _clip(a.categoryName, 14),
            _clip(semShort, 15),
            _clip(fundingLabelFn(a.fundingSource), 12),
            '${a.quantity}',
            '${a.goodQty}',
            '${a.borrowedQty}',
            '${a.totalDamagedOrLostQty}',
            _clip(formatPriceFn(a.acquisitionPrice * a.quantity), 16),
          ];
          sb.writeln('0.14 0.19 0.28 rg');
          double rx = margin;
          for (int i = 0; i < vals.length; i++) {
            _drawText(
              sb,
              font: (i == 1 || i == 2 || i == 3) ? 'F2' : 'F1',
              size: 6.4,
              x: rx + 3,
              y: curY - 11.8,
              text: vals[i],
            );
            rx += cols[i].width;
          }
          curY -= rowH;
          idx++;
        }

        if (idx >= roomAssets.length) {
          final double sigY = curY - 22;
          sb.writeln('0.20 0.25 0.34 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.5,
            x: margin + 25,
            y: sigY,
            text: 'Kepala Sekolah',
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: margin + 25,
            y: sigY - 38,
            text: '( ...................................... )',
          );

          _drawText(
            sb,
            font: 'F2',
            size: 7.5,
            x: margin + contentW / 2 - 70,
            y: sigY,
            text: 'Waka Sarpras / Pengurus Barang',
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: margin + contentW / 2 - 70,
            y: sigY - 38,
            text: '( ...................................... )',
          );

          final picSignName = (roomMeta != null && roomMeta.picName.isNotEmpty)
              ? '( ${_clip(roomMeta.picName, 32)} )'
              : '( ...................................... )';
          _drawText(
            sb,
            font: 'F2',
            size: 7.5,
            x: margin + contentW - 190,
            y: sigY,
            text: 'Penanggung Jawab Ruangan',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: margin + contentW - 190,
            y: sigY - 38,
            text: picSignName,
          );
          if (roomMeta != null && roomMeta.picNip.isNotEmpty) {
            _drawText(
              sb,
              font: 'F1',
              size: 6.8,
              x: margin + contentW - 190,
              y: sigY - 48,
              text: 'NIP/ID: ${_clip(roomMeta.picNip, 26)}',
            );
          }
        }

        pages.add(sb.toString());
      }
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(
        fSb,
        font: 'F1',
        size: 7.0,
        x: margin,
        y: 15,
        text: 'Kartu Inventaris Ruangan (KIR) - $schoolName ($printedAt)',
      );
      _drawText(
        fSb,
        font: 'F2',
        size: 7.0,
        x: pageW - margin - 66,
        y: 15,
        text: 'Halaman ${i + 1} / ${pages.length}',
      );
      pages[i] = fSb.toString();
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  /// 4. Cetak Bukti Serah Terima Peminjaman / Pengembalian Modern (A4 Portrait)
  static Uint8List buildLoanHandoverReceiptPdf({
    required String schoolName,
    String schoolAddress = '',
    required String printedAt,
    required FacilityLoanModel loan,
  }) {
    const double pageW = 595.28;
    const double pageH = 841.89;
    const double margin = 36.0;
    final double contentW = pageW - margin * 2;
    final sb = StringBuffer();
    final bool isReturned = loan.status == 'returned';
    double curY = pageH - margin;

    sb.writeln(
      isReturned
          ? '0.94 0.99 0.96 rg 0.72 0.90 0.80 RG 0.8 w'
          : '0.95 0.97 1.00 rg 0.76 0.84 0.96 RG 0.8 w',
    );
    sb.writeln('$margin ${curY - 64} $contentW 64 re B');
    sb.writeln(isReturned ? '0.09 0.64 0.36 rg' : '0.24 0.45 0.85 rg');
    sb.writeln('$margin ${curY - 64} 5 64 re f');
    sb.writeln('0.10 0.14 0.24 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 13.0,
      x: margin + 16,
      y: curY - 22,
      text: isReturned
          ? 'BUKTI PENGEMBALIAN BARANG SARPRAS'
          : 'BUKTI SERAH TERIMA PEMINJAMAN SARPRAS',
    );
    sb.writeln('0.25 0.32 0.44 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 9.0,
      x: margin + 16,
      y: curY - 37,
      text: _clip(schoolName.toUpperCase(), 62),
    );
    sb.writeln('0.45 0.50 0.58 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.8,
      x: margin + 16,
      y: curY - 50,
      text: _clip(
        (schoolAddress.trim().isNotEmpty ? '$schoolAddress  |  ' : '') +
            'Dicetak: $printedAt',
        78,
      ),
    );
    curY -= 80;

    const double boxH = 126.0;
    sb.writeln('1 1 1 rg 0.85 0.88 0.93 RG 0.8 w');
    sb.writeln('$margin ${curY - boxH} $contentW $boxH re B');

    final qrPayload = isReturned && loan.returnCode.isNotEmpty
        ? loan.returnCode
        : loan.loanCode;
    _drawVectorQr(
      sb,
      code: qrPayload,
      x: margin + 14,
      y: curY - boxH + 15,
      size: 96,
    );

    final double tx = margin + 126;
    sb.writeln(isReturned ? '0.09 0.64 0.36 rg' : '0.24 0.45 0.85 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 11.0,
      x: tx,
      y: curY - 22,
      text: 'KODE PINJAM: ${loan.loanCode}',
    );
    if (isReturned && loan.returnCode.isNotEmpty) {
      sb.writeln('0.05 0.55 0.48 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 10.0,
        x: tx,
        y: curY - 37,
        text: 'KODE KEMBALI: ${loan.returnCode}',
      );
    }
    sb.writeln('0.12 0.16 0.24 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.2,
      x: tx,
      y: curY - 56,
      text: _clip(loan.assetName, 44),
    );
    sb.writeln('0.35 0.42 0.52 rg');
    final codeLine =
        'Inventaris: ${loan.assetCode}' +
        (loan.itemCode.isNotEmpty ? '  |  Kode Barang: ${loan.itemCode}' : '');
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: tx,
      y: curY - 71,
      text: _clip(codeLine, 54),
    );
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: tx,
      y: curY - 85,
      text:
          'Jumlah Unit: ${loan.borrowedQty} unit   |   Lokasi Asal: ${_clip(loan.assetLocation.isNotEmpty ? loan.assetLocation : "-", 26)}',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: tx,
      y: curY - 99,
      text:
          'Arsip Foto: ${loan.borrowImageUrls.length} foto pinjam${isReturned ? "  |  ${loan.returnImageUrls.length} foto kembali" : ""}',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 7.4,
      x: tx,
      y: curY - 114,
      text:
          'Scan QR Code di samping untuk verifikasi cepat pengembalian/arsip.',
    );

    curY -= (boxH + 16);

    final bDate = loan.borrowedAtMs > 0
        ? DateFormat('dd MMM yyyy, HH:mm')
              .format(DateTime.fromMillisecondsSinceEpoch(loan.borrowedAtMs))
        : '-';
    final dueDate = loan.dueAtMs > 0
        ? DateFormat('dd MMM yyyy')
              .format(DateTime.fromMillisecondsSinceEpoch(loan.dueAtMs))
        : '-';
    final rDate = loan.returnedAtMs > 0
        ? DateFormat('dd MMM yyyy, HH:mm')
              .format(DateTime.fromMillisecondsSinceEpoch(loan.returnedAtMs))
        : '-';

    final details = <(String, String)>[
      ('Nama Peminjam', loan.borrowerName),
      (
        'Kontak / Peran',
        '${loan.borrowerContact.isNotEmpty ? loan.borrowerContact : "-"}${loan.borrowerRole.isNotEmpty ? " (${loan.borrowerRole})" : ""}',
      ),
      ('Keperluan Peminjaman', loan.purpose.isNotEmpty ? loan.purpose : '-'),
      ('Tanggal Peminjaman', bDate),
      ('Batas Waktu Kembali', dueDate),
      (
        'Petugas Serah Terima',
        loan.officerName.isNotEmpty ? loan.officerName : '-',
      ),
      if (isReturned) ...[
        ('Tanggal Pengembalian', rDate),
        (
          'Kondisi Kembali',
          'Baik: ${loan.returnedGoodQty}  |  R.Ringan: ${loan.returnedMinorDamageQty}  |  R.Berat: ${loan.returnedHeavyDamageQty}  |  Hilang: ${loan.returnedLostQty}',
        ),
        (
          'Petugas Penerima',
          loan.returnOfficerName.isNotEmpty
              ? loan.returnOfficerName
              : loan.officerName,
        ),
        (
          'Catatan Pengembalian',
          loan.returnNotes.isNotEmpty ? loan.returnNotes : '-',
        ),
      ],
    ];

    sb.writeln('0.11 0.20 0.38 rg');
    sb.writeln('$margin ${curY - 22} $contentW 22 re f');
    sb.writeln('1 1 1 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 8.4,
      x: margin + 10,
      y: curY - 14.5,
      text: 'RINCIAN TRANSAKSI SARANA & PRASARANA',
    );
    curY -= 22;

    for (int i = 0; i < details.length; i++) {
      const double rh = 24.0;
      if (i.isOdd) {
        sb.writeln('0.97 0.98 1.00 rg');
        sb.writeln('$margin ${curY - rh} $contentW $rh re f');
      }
      sb.writeln('0.88 0.90 0.94 RG 0.5 w');
      sb.writeln('$margin ${curY - rh} $contentW $rh re S');
      sb.writeln('0.38 0.44 0.54 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 8.0,
        x: margin + 10,
        y: curY - 15,
        text: details[i].$1,
      );
      sb.writeln('0.12 0.16 0.24 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 8.2,
        x: margin + 165,
        y: curY - 15,
        text: _clip(details[i].$2, 62),
      );
      curY -= rh;
    }

    curY -= 32;
    sb.writeln('0.18 0.23 0.32 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: margin + 35,
      y: curY,
      text: 'Peminjam / Penanggung Jawab,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.4,
      x: margin + 35,
      y: curY - 56,
      text: '( ${_clip(loan.borrowerName, 30)} )',
    );

    final double rx = margin + contentW - 195;
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: rx,
      y: curY,
      text: 'Petugas Sarana & Prasarana,',
    );
    final officerDisplay = isReturned && loan.returnOfficerName.isNotEmpty
        ? loan.returnOfficerName
        : loan.officerName;
    _drawText(
      sb,
      font: 'F2',
      size: 8.4,
      x: rx,
      y: curY - 56,
      text:
          '( ${_clip(officerDisplay.isNotEmpty ? officerDisplay : "Petugas SARPRAS", 30)} )',
    );

    sb.writeln('0.48 0.54 0.62 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.2,
      x: margin,
      y: 20,
      text: 'Dokumen Bukti Transaksi SARPRAS - $schoolName ($printedAt)',
    );

    return _compilePdf([sb.toString()], pageW: pageW, pageH: pageH);
  }

  /// 5. Cetak Berita Acara Serah Terima (BAST) Penerimaan Barang per Semester (A4 Portrait)
  static Uint8List buildReceiptBastPdf({
    required String schoolName,
    String schoolAddress = '',
    required String printedAt,
    required FacilityReceiptModel receipt,
    required String Function(String) fundingLabelFn,
    required String Function(double) formatPriceFn,
  }) {
    const double pageW = 595.28;
    const double pageH = 841.89;
    const double margin = 36.0;
    final double contentW = pageW - margin * 2;
    final sb = StringBuffer();
    double curY = pageH - margin;

    sb.writeln('0.94 0.98 0.97 rg 0.70 0.88 0.82 RG 0.8 w');
    sb.writeln('$margin ${curY - 66} $contentW 66 re B');
    sb.writeln('0.05 0.58 0.53 rg');
    sb.writeln('$margin ${curY - 66} 5 66 re f');
    sb.writeln('0.10 0.14 0.24 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 12.6,
      x: margin + 16,
      y: curY - 21,
      text: 'BERITA ACARA PENERIMAAN BARANG (BAST MASUK)',
    );
    sb.writeln('0.10 0.45 0.42 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 9.0,
      x: margin + 16,
      y: curY - 36,
      text: _clip(schoolName.toUpperCase(), 62),
    );
    sb.writeln('0.42 0.48 0.56 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.8,
      x: margin + 16,
      y: curY - 50,
      text: _clip(
        (schoolAddress.trim().isNotEmpty ? '$schoolAddress  |  ' : '') +
            'Dicetak: $printedAt',
        78,
      ),
    );
    curY -= 82;

    const double boxH = 122.0;
    sb.writeln('1 1 1 rg 0.84 0.88 0.93 RG 0.8 w');
    sb.writeln('$margin ${curY - boxH} $contentW $boxH re B');
    _drawVectorQr(
      sb,
      code: receipt.receiptCode,
      x: margin + 14,
      y: curY - boxH + 13,
      size: 94,
    );

    final double tx = margin + 124;
    sb.writeln('0.05 0.52 0.48 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.8,
      x: tx,
      y: curY - 22,
      text: 'KODE PENERIMAAN: ${receipt.receiptCode}',
    );
    sb.writeln('0.24 0.45 0.85 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 9.4,
      x: tx,
      y: curY - 37,
      text: 'PERIODE: ${receipt.semesterLabel.toUpperCase()}',
    );
    sb.writeln('0.12 0.16 0.24 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.2,
      x: tx,
      y: curY - 55,
      text: _clip(
        '${receipt.assetName}${receipt.brandModel.isNotEmpty ? " (${receipt.brandModel})" : ""}',
        44,
      ),
    );
    sb.writeln('0.36 0.42 0.52 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.1,
      x: tx,
      y: curY - 70,
      text: _clip(
        'Kode Inventaris: ${receipt.assetCode}${receipt.itemCode.isNotEmpty ? "  |  Kode Barang: ${receipt.itemCode}" : ""}',
        56,
      ),
    );
    _drawText(
      sb,
      font: 'F1',
      size: 8.1,
      x: tx,
      y: curY - 84,
      text:
          'Jumlah Diterima: ${receipt.receivedQty} ${receipt.unit}   |   Total Nilai: ${formatPriceFn(receipt.totalPrice)}',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 8.1,
      x: tx,
      y: curY - 98,
      text:
          'Jenis Transaksi: ${receipt.receiptMode == "restock" ? "Penambahan Stok (Restock)" : "Penerimaan Barang Baru"}',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 7.4,
      x: tx,
      y: curY - 112,
      text:
          'Arsip Bukti Foto: ${receipt.evidenceImageUrls.length} lampiran foto pemeriksaan.',
    );

    curY -= (boxH + 16);

    final rDate = receipt.receivedAtMs > 0
        ? DateFormat('dd MMMM yyyy')
              .format(DateTime.fromMillisecondsSinceEpoch(receipt.receivedAtMs))
        : '-';
    final details = <(String, String)>[
      (
        'Nomor BAST / Faktur / Nota',
        receipt.bastNumber.isNotEmpty ? receipt.bastNumber : '-',
      ),
      ('Tahun Ajaran & Semester', receipt.semesterLabel),
      ('Tanggal Penerimaan', rDate),
      ('Sumber Dana Pengadaan', fundingLabelFn(receipt.fundingSource)),
      (
        'Penyedia / Toko / Pengirim',
        '${receipt.supplierName.isNotEmpty ? receipt.supplierName : "-"}${receipt.supplierContact.isNotEmpty ? " (${receipt.supplierContact})" : ""}',
      ),
      (
        'Kategori & Lokasi Penempatan',
        '${receipt.categoryName.isNotEmpty ? receipt.categoryName : "-"}  |  Ruang: ${receipt.locationName.isNotEmpty ? receipt.locationName : "-"}',
      ),
      (
        'Hasil Pemeriksaan Fisik',
        'Total: ${receipt.receivedQty} ${receipt.unit}  (Kondisi Baik: ${receipt.goodQty}  |  Cacat/Rusak: ${receipt.damagedQty})',
      ),
      (
        'Harga Satuan & Total Nilai',
        '${formatPriceFn(receipt.unitPrice)} / ${receipt.unit}   =>   Total: ${formatPriceFn(receipt.totalPrice)}',
      ),
      (
        'Petugas Penerima / Pemeriksa',
        receipt.receiverName.isNotEmpty
            ? receipt.receiverName
            : receipt.createdByName,
      ),
      (
        'Catatan Pemeriksaan',
        receipt.notes.isNotEmpty
            ? receipt.notes
            : 'Barang telah diterima dan diperiksa sesuai spesifikasi.',
      ),
    ];

    sb.writeln('0.08 0.36 0.34 rg');
    sb.writeln('$margin ${curY - 22} $contentW 22 re f');
    sb.writeln('1 1 1 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 8.4,
      x: margin + 10,
      y: curY - 14.5,
      text: 'RINCIAN PEMERIKSAAN & SERAH TERIMA BARANG',
    );
    curY -= 22;

    for (int i = 0; i < details.length; i++) {
      const double rh = 23.0;
      if (i.isOdd) {
        sb.writeln('0.96 0.99 0.98 rg');
        sb.writeln('$margin ${curY - rh} $contentW $rh re f');
      }
      sb.writeln('0.87 0.90 0.93 RG 0.5 w');
      sb.writeln('$margin ${curY - rh} $contentW $rh re S');
      sb.writeln('0.36 0.42 0.50 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 7.9,
        x: margin + 10,
        y: curY - 14.5,
        text: details[i].$1,
      );
      sb.writeln('0.12 0.16 0.24 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 8.1,
        x: margin + 172,
        y: curY - 14.5,
        text: _clip(details[i].$2, 60),
      );
      curY -= rh;
    }

    curY -= 32;
    sb.writeln('0.18 0.23 0.32 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.0,
      x: margin + 12,
      y: curY,
      text: 'Yang Menyerahkan / Penyedia,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.0,
      x: margin + 12,
      y: curY - 54,
      text:
          '( ${_clip(receipt.supplierName.isNotEmpty ? receipt.supplierName : "............................", 22)} )',
    );

    _drawText(
      sb,
      font: 'F1',
      size: 8.0,
      x: margin + 190,
      y: curY,
      text: 'Mengetahui Kepala Sekolah,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.0,
      x: margin + 190,
      y: curY - 54,
      text: '( ............................ )',
    );

    final receiverDisp = receipt.receiverName.isNotEmpty
        ? receipt.receiverName
        : receipt.createdByName;
    _drawText(
      sb,
      font: 'F1',
      size: 8.0,
      x: margin + contentW - 165,
      y: curY,
      text: 'Penerima / Pengurus Barang,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.0,
      x: margin + contentW - 165,
      y: curY - 54,
      text:
          '( ${_clip(receiverDisp.isNotEmpty ? receiverDisp : "Petugas SARPRAS", 22)} )',
    );

    sb.writeln('0.48 0.54 0.62 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.2,
      x: margin,
      y: 20,
      text:
          'Dokumen BAST Penerimaan SARPRAS (${receipt.semesterShortLabel}) - $schoolName',
    );

    return _compilePdf([sb.toString()], pageW: pageW, pageH: pageH);
  }

  /// 6. Cetak Laporan Buku Penerimaan Barang per Semester (A4 Landscape)
  static Uint8List buildSemesterReceiptReportPdf({
    required String schoolName,
    String schoolAddress = '',
    required String periodTitle,
    required String printedAt,
    required List<FacilityReceiptModel> receipts,
    required String Function(String) fundingLabelFn,
    required String Function(double) formatPriceFn,
  }) {
    const double pageW = 841.89;
    const double pageH = 595.28;
    const double margin = 28.0;
    final double contentW = pageW - margin * 2;
    final List<String> pages = [];

    int totalUnits = 0;
    double totalVal = 0;
    for (final r in receipts) {
      totalUnits += r.receivedQty;
      totalVal += r.totalPrice;
    }

    final cols = [
      (title: 'No', width: 22.0),
      (title: 'Kode RCV', width: 68.0),
      (title: 'No. BAST/Nota', width: 72.0),
      (title: 'Tgl Terima', width: 54.0),
      (title: 'Semester Terima', width: 78.0),
      (title: 'Nama Barang & Kode', width: 146.0),
      (title: 'Ruang Tujuan', width: 78.0),
      (title: 'Sumber Dana', width: 66.0),
      (title: 'Penyedia / Toko', width: 72.0),
      (title: 'Qty', width: 42.0),
      (title: 'Total Nilai', width: 87.89),
    ];

    int idx = 0;
    bool firstLoop = true;
    while (idx < receipts.length || firstLoop) {
      firstLoop = false;
      final sb = StringBuffer();
      double curY = pageH - margin;

      sb.writeln('0.95 0.98 0.97 rg 0.74 0.88 0.84 RG 0.8 w');
      sb.writeln('$margin ${curY - 52} $contentW 52 re B');
      sb.writeln('0.05 0.58 0.53 rg');
      sb.writeln('$margin ${curY - 52} 5 52 re f');
      sb.writeln('0.08 0.14 0.22 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 11.8,
        x: margin + 15,
        y: curY - 16,
        text: 'LAPORAN BUKU PENERIMAAN BARANG SARPRAS PER SEMESTER',
      );
      sb.writeln('0.10 0.45 0.42 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 8.4,
        x: margin + 15,
        y: curY - 29,
        text: _clip(
          schoolName.toUpperCase() +
              (schoolAddress.trim().isNotEmpty ? '  |  $schoolAddress' : ''),
          96,
        ),
      );
      sb.writeln('0.40 0.46 0.55 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 7.4,
        x: margin + 15,
        y: curY - 42,
        text:
            'Periode: ${_clip(periodTitle, 52)}   |   Transaksi: ${receipts.length} BAST ($totalUnits unit)   |   Dicetak: $printedAt',
      );

      final double pillW = 166.0;
      final double pillX = margin + contentW - pillW - 10;
      sb.writeln('0.05 0.50 0.46 rg');
      sb.writeln('${pillX.toStringAsFixed(1)} ${curY - 42} $pillW 32 re f');
      sb.writeln('0.84 0.97 0.94 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 6.5,
        x: pillX + 10,
        y: curY - 21,
        text: 'TOTAL NILAI PENERIMAAN ($totalUnits UNIT)',
      );
      sb.writeln('1 1 1 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.0,
        x: pillX + 10,
        y: curY - 34,
        text: _clip(formatPriceFn(totalVal), 22),
      );

      curY -= 62;

      const double headerH = 19.0;
      sb.writeln('0.05 0.42 0.39 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in cols) {
        _drawText(
          sb,
          font: 'F2',
          size: 6.6,
          x: colX + 3,
          y: curY - 12.5,
          text: col.title,
        );
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (idx < receipts.length && curY - rowH >= margin + 88) {
        final r = receipts[idx];
        if (idx.isOdd) {
          sb.writeln('0.96 0.99 0.98 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.88 0.92 0.91 RG 0.4 w');
        sb.writeln(
          '$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S',
        );

        final dtStr = r.receivedAtMs > 0
            ? DateFormat('dd/MM/yyyy')
                  .format(DateTime.fromMillisecondsSinceEpoch(r.receivedAtMs))
            : '-';
        final semStr =
            '${r.academicYear} ${r.semester == 2 ? "Genap" : "Ganjil"}';
        final vals = [
          '${idx + 1}',
          _clip(r.receiptCode, 14),
          _clip(r.bastNumber.isNotEmpty ? r.bastNumber : '-', 14),
          dtStr,
          _clip(semStr, 16),
          _clip('${r.assetName} (${r.assetCode})', 28),
          _clip(r.locationName, 15),
          _clip(fundingLabelFn(r.fundingSource), 13),
          _clip(r.supplierName.isNotEmpty ? r.supplierName : '-', 14),
          _clip('${r.receivedQty} ${r.unit}', 9),
          _clip(formatPriceFn(r.totalPrice), 16),
        ];
        sb.writeln('0.14 0.19 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(
            sb,
            font: (i == 1 || i == 5 || i == 10) ? 'F2' : 'F1',
            size: 6.4,
            x: rx + 3,
            y: curY - 11.8,
            text: vals[i],
          );
          rx += cols[i].width;
        }
        curY -= rowH;
        idx++;
      }

      if (idx >= receipts.length) {
        _drawInventoryGrandTotalAndSignatures(
          sb,
          margin: margin,
          contentW: contentW,
          curY: curY - 4,
          totalAssets: totalUnits,
          totalValueFormatted: formatPriceFn(totalVal),
          printedAt: printedAt,
        );
      }

      pages.add(sb.toString());
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(
        fSb,
        font: 'F1',
        size: 7.0,
        x: margin,
        y: 15,
        text: 'Buku Penerimaan Barang SARPRAS ($periodTitle) - $schoolName',
      );
      _drawText(
        fSb,
        font: 'F2',
        size: 7.0,
        x: pageW - margin - 66,
        y: 15,
        text: 'Halaman ${i + 1} / ${pages.length}',
      );
      pages[i] = fSb.toString();
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  /// 7. Cetak Berita Acara Stock Opname / Cek Fisik Semester (A4 Landscape)
  static Uint8List buildStockOpnameBastPdf({
    required String schoolName,
    String schoolAddress = '',
    required String printedAt,
    required FacilityStockOpnameModel opname,
  }) {
    const double pageW = 841.89;
    const double pageH = 595.28;
    const double margin = 28.0;
    final double contentW = pageW - margin * 2;
    final List<String> pages = [];

    final cols = [
      (title: 'No', width: 24.0),
      (title: 'Kode Inventaris', width: 84.0),
      (title: 'Nama Barang', width: 174.0),
      (title: 'Ruangan / Lokasi', width: 92.0),
      (title: 'Stok Sistem', width: 50.0),
      (title: 'Dipinjam', width: 48.0),
      (title: 'Fisik Baik', width: 52.0),
      (title: 'R.Ringan', width: 52.0),
      (title: 'R.Berat', width: 48.0),
      (title: 'Hilang', width: 48.0),
      (title: 'Hasil Audit', width: 113.89),
    ];

    final opDate = opname.opnameDateMs > 0
        ? DateFormat('dd MMM yyyy')
              .format(DateTime.fromMillisecondsSinceEpoch(opname.opnameDateMs))
        : printedAt;
    final scopeLabel =
        opname.scopeLocation == 'all' || opname.scopeLocation.trim().isEmpty
        ? 'Seluruh Ruangan Sekolah'
        : 'Ruang: ${opname.scopeLocation}';

    int idx = 0;
    bool firstLoop = true;
    while (idx < opname.items.length || firstLoop) {
      firstLoop = false;
      final sb = StringBuffer();
      double curY = pageH - margin;

      sb.writeln('0.96 0.97 1.00 rg 0.80 0.84 0.94 RG 0.8 w');
      sb.writeln('$margin ${curY - 52} $contentW 52 re B');
      sb.writeln('0.35 0.28 0.78 rg');
      sb.writeln('$margin ${curY - 52} 5 52 re f');
      sb.writeln('0.10 0.14 0.24 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 11.8,
        x: margin + 15,
        y: curY - 16,
        text:
            'BERITA ACARA STOCK OPNAME / CEK FISIK INVENTARIS (${opname.opnameCode})',
      );
      sb.writeln('0.28 0.24 0.65 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 8.4,
        x: margin + 15,
        y: curY - 29,
        text: _clip(
          '${schoolName.toUpperCase()}  |  Periode: ${opname.semesterLabel}',
          98,
        ),
      );
      sb.writeln('0.42 0.48 0.56 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 7.3,
        x: margin + 15,
        y: curY - 42,
        text:
            'Cakupan: $scopeLabel   |   Tanggal Audit: $opDate   |   Pemeriksa: ${opname.auditorName.isNotEmpty ? opname.auditorName : "-"}   |   Selisih: ${opname.discrepancyAssetCount} aset',
      );

      curY -= 62;

      const double headerH = 19.0;
      sb.writeln('0.22 0.18 0.52 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in cols) {
        _drawText(
          sb,
          font: 'F2',
          size: 6.6,
          x: colX + 3,
          y: curY - 12.5,
          text: col.title,
        );
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (idx < opname.items.length && curY - rowH >= margin + 88) {
        final it = opname.items[idx];
        if (idx.isOdd) {
          sb.writeln('0.97 0.98 1.00 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.88 0.90 0.94 RG 0.4 w');
        sb.writeln(
          '$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S',
        );

        final statusStr = it.hasDiscrepancy
            ? 'SELISIH (${it.totalAccountedQty}/${it.systemQty})'
            : 'SESUAI';
        final vals = [
          '${idx + 1}',
          _clip(it.assetCode, 17),
          _clip(it.assetName, 34),
          _clip(it.locationName, 18),
          '${it.systemQty}',
          '${it.borrowedQty}',
          '${it.physicalGoodQty}',
          '${it.physicalMinorDamageQty}',
          '${it.physicalHeavyDamageQty}',
          '${it.physicalLostQty}',
          _clip(
            it.notes.isNotEmpty ? '$statusStr - ${it.notes}' : statusStr,
            22,
          ),
        ];
        sb.writeln('0.14 0.19 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(
            sb,
            font: (i == 1 || i == 2 || i == 10) ? 'F2' : 'F1',
            size: 6.4,
            x: rx + 3,
            y: curY - 11.8,
            text: vals[i],
          );
          rx += cols[i].width;
        }
        curY -= rowH;
        idx++;
      }

      if (idx >= opname.items.length) {
        final double sigY = curY - 24;
        sb.writeln('0.20 0.25 0.34 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 7.5,
          x: margin + 25,
          y: sigY,
          text: 'Mengetahui Kepala Sekolah',
        );
        _drawText(
          sb,
          font: 'F1',
          size: 7.2,
          x: margin + 25,
          y: sigY - 40,
          text: '( ...................................... )',
        );

        _drawText(
          sb,
          font: 'F2',
          size: 7.5,
          x: margin + contentW / 2 - 70,
          y: sigY,
          text: 'Waka Sarana & Prasarana',
        );
        _drawText(
          sb,
          font: 'F1',
          size: 7.2,
          x: margin + contentW / 2 - 70,
          y: sigY - 40,
          text: '( ...................................... )',
        );

        _drawText(
          sb,
          font: 'F2',
          size: 7.5,
          x: margin + contentW - 190,
          y: sigY,
          text: 'Tim Pemeriksa / Auditor',
        );
        _drawText(
          sb,
          font: 'F2',
          size: 7.2,
          x: margin + contentW - 190,
          y: sigY - 40,
          text:
              '( ${_clip(opname.auditorName.isNotEmpty ? opname.auditorName : "......................................", 30)} )',
        );
      }

      pages.add(sb.toString());
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(
        fSb,
        font: 'F1',
        size: 7.0,
        x: margin,
        y: 15,
        text:
            'Berita Acara Stock Opname SARPRAS (${opname.semesterShortLabel}) - $schoolName',
      );
      _drawText(
        fSb,
        font: 'F2',
        size: 7.0,
        x: pageW - margin - 66,
        y: 15,
        text: 'Halaman ${i + 1} / ${pages.length}',
      );
      pages[i] = fSb.toString();
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  /// 8. Cetak Berita Acara Penghapusan Aset Resmi / Disposal (A4 Portrait)
  static Uint8List buildDisposalBastPdf({
    required String schoolName,
    String schoolAddress = '',
    required String printedAt,
    required FacilityDisposalModel disposal,
    required String reasonLabel,
    required String methodLabel,
    required String Function(double) formatPriceFn,
  }) {
    const double pageW = 595.28;
    const double pageH = 841.89;
    const double margin = 36.0;
    final double contentW = pageW - margin * 2;
    final sb = StringBuffer();
    double curY = pageH - margin;

    sb.writeln('1.00 0.96 0.96 rg 0.92 0.76 0.76 RG 0.8 w');
    sb.writeln('$margin ${curY - 64} $contentW 64 re B');
    sb.writeln('0.82 0.28 0.26 rg');
    sb.writeln('$margin ${curY - 64} 5 64 re f');
    sb.writeln('0.14 0.12 0.16 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 12.5,
      x: margin + 16,
      y: curY - 21,
      text: 'BERITA ACARA PENGHAPUSAN BARANG MILIK SEKOLAH',
    );
    sb.writeln('0.65 0.22 0.20 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 9.0,
      x: margin + 16,
      y: curY - 36,
      text: _clip(schoolName.toUpperCase(), 62),
    );
    sb.writeln('0.45 0.48 0.54 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.8,
      x: margin + 16,
      y: curY - 50,
      text: _clip(
        (schoolAddress.trim().isNotEmpty ? '$schoolAddress  |  ' : '') +
            'Dicetak: $printedAt',
        78,
      ),
    );
    curY -= 80;

    const double boxH = 114.0;
    sb.writeln('1 1 1 rg 0.86 0.88 0.92 RG 0.8 w');
    sb.writeln('$margin ${curY - boxH} $contentW $boxH re B');
    _drawVectorQr(
      sb,
      code: disposal.disposalCode,
      x: margin + 14,
      y: curY - boxH + 11,
      size: 92,
    );

    final double tx = margin + 122;
    sb.writeln('0.78 0.25 0.23 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.8,
      x: tx,
      y: curY - 22,
      text: 'KODE PENGHAPUSAN: ${disposal.disposalCode}',
    );
    sb.writeln('0.20 0.28 0.42 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 9.2,
      x: tx,
      y: curY - 37,
      text: 'PERIODE: ${disposal.semesterLabel.toUpperCase()}',
    );
    sb.writeln('0.12 0.16 0.24 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.2,
      x: tx,
      y: curY - 55,
      text: _clip('${disposal.assetName} (${disposal.assetCode})', 44),
    );
    sb.writeln('0.38 0.44 0.52 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.1,
      x: tx,
      y: curY - 70,
      text:
          'Jumlah Dihapuskan: ${disposal.disposedQty} ${disposal.unit}   |   Nilai Dihapus: ${formatPriceFn(disposal.totalDisposedValue)}',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 8.1,
      x: tx,
      y: curY - 84,
      text: 'Alasan: $reasonLabel   |   Tindak Lanjut: $methodLabel',
    );
    _drawText(
      sb,
      font: 'F1',
      size: 7.6,
      x: tx,
      y: curY - 99,
      text:
          'No. SK / BA: ${disposal.skOrBaNumber.isNotEmpty ? disposal.skOrBaNumber : "-"}',
    );

    curY -= (boxH + 16);

    final dDate = disposal.disposedAtMs > 0
        ? DateFormat(
            'dd MMMM yyyy',
          ).format(DateTime.fromMillisecondsSinceEpoch(disposal.disposedAtMs))
        : '-';
    final details = <(String, String)>[
      (
        'Nomor SK / Berita Acara',
        disposal.skOrBaNumber.isNotEmpty ? disposal.skOrBaNumber : '-',
      ),
      ('Tanggal Penghapusan', dDate),
      ('Tahun Ajaran & Semester', disposal.semesterLabel),
      (
        'Nama & Kode Inventaris',
        '${disposal.assetName} (${disposal.assetCode})',
      ),
      (
        'Kategori & Lokasi Terakhir',
        '${disposal.categoryName.isNotEmpty ? disposal.categoryName : "-"}  |  ${disposal.locationName.isNotEmpty ? disposal.locationName : "-"}',
      ),
      (
        'Jumlah & Nilai Perolehan',
        '${disposal.disposedQty} ${disposal.unit} x ${formatPriceFn(disposal.unitPrice)} = ${formatPriceFn(disposal.totalDisposedValue)}',
      ),
      ('Alasan Penghapusan', reasonLabel),
      ('Metode Tindak Lanjut', methodLabel),
      (
        'Pejabat Penyetuju',
        disposal.approvedByName.isNotEmpty
            ? disposal.approvedByName
            : 'Kepala Sekolah',
      ),
      (
        'Catatan / Keterangan',
        disposal.notes.isNotEmpty ? disposal.notes : '-',
      ),
    ];

    sb.writeln('0.45 0.14 0.14 rg');
    sb.writeln('$margin ${curY - 22} $contentW 22 re f');
    sb.writeln('1 1 1 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 8.4,
      x: margin + 10,
      y: curY - 14.5,
      text: 'RINCIAN BERITA ACARA PENGHAPUSAN ASET',
    );
    curY -= 22;

    for (int i = 0; i < details.length; i++) {
      const double rh = 23.0;
      if (i.isOdd) {
        sb.writeln('0.99 0.97 0.97 rg');
        sb.writeln('$margin ${curY - rh} $contentW $rh re f');
      }
      sb.writeln('0.88 0.90 0.94 RG 0.5 w');
      sb.writeln('$margin ${curY - rh} $contentW $rh re S');
      sb.writeln('0.38 0.44 0.54 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 7.9,
        x: margin + 10,
        y: curY - 14.5,
        text: details[i].$1,
      );
      sb.writeln('0.12 0.16 0.24 rg');
      _drawText(
        sb,
        font: 'F1',
        size: 8.1,
        x: margin + 172,
        y: curY - 14.5,
        text: _clip(details[i].$2, 60),
      );
      curY -= rh;
    }

    curY -= 34;
    sb.writeln('0.18 0.23 0.32 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: margin + 30,
      y: curY,
      text: 'Menyetujui Kepala Sekolah,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.2,
      x: margin + 30,
      y: curY - 54,
      text:
          '( ${_clip(disposal.approvedByName.isNotEmpty ? disposal.approvedByName : "..................................", 30)} )',
    );

    final double rx = margin + contentW - 195;
    _drawText(
      sb,
      font: 'F1',
      size: 8.2,
      x: rx,
      y: curY,
      text: 'Pengurus Barang / Waka Sarpras,',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.2,
      x: rx,
      y: curY - 54,
      text:
          '( ${_clip(disposal.officerName.isNotEmpty ? disposal.officerName : "Petugas SARPRAS", 30)} )',
    );

    sb.writeln('0.48 0.54 0.62 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.2,
      x: margin,
      y: 20,
      text:
          'Dokumen Penghapusan SARPRAS (${disposal.semesterShortLabel}) - $schoolName',
    );

    return _compilePdf([sb.toString()], pageW: pageW, pageH: pageH);
  }

  static Uint8List _compilePdf(
    List<String> pageContents, {
    required double pageW,
    required double pageH,
  }) {
    final out = StringBuffer();
    final List<int> offsets = [0];

    void writeObj(int id, String body) {
      offsets.add(out.length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    out.write('%PDF-1.4\n');
    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');
    final int pageCount = pageContents.length;
    final kids = List.generate(pageCount, (i) => '${5 + i * 2} 0 R').join(' ');
    writeObj(2, '<< /Type /Pages /Kids [$kids] /Count $pageCount >>');
    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    for (int i = 0; i < pageCount; i++) {
      final int pageObjId = 5 + i * 2;
      final int contentObjId = pageObjId + 1;
      final String streamData = pageContents[i];
      writeObj(
        pageObjId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageW $pageH] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $contentObjId 0 R >>',
      );
      writeObj(
        contentObjId,
        '<< /Length ${streamData.length} >>\nstream\n$streamData\nendstream',
      );
    }

    final int xrefOffset = out.length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n');
    out.write('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF',
    );

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
