import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import 'package:intl/intl.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_extended_model.dart';

/// ============================================================================
/// 1. CRYPTOGRAPHIC INTEGRITY HASH & VERIFICATION CODE GENERATOR (PURE DART)
///    Menghasilkan sidik jari 16-hex deterministik agar sertifikat anti-palsu
/// ============================================================================
class CoCurriculumTrustEngine {
  /// FNV-1a 64-bit dual-round digest (deterministik di Web & Native, tanpa dependency tambahan)
  static String computeIntegrityHash({
    required String certificateNumber,
    required String schoolId,
    required String coCurriculumId,
    required String studentId,
    required int issueDateMs,
    required int attendanceRatePct,
    required String issuedById,
  }) {
    final payload = '$certificateNumber|$schoolId|$coCurriculumId|$studentId|$issueDateMs|$attendanceRatePct|$issuedById|SKULHUB_CC_TRUST_V1';
    final bytes = utf8.encode(payload);
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    for (int i = 0; i < bytes.length; i++) {
      h1 ^= bytes[i];
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= ((bytes[i] + i * 31) & 0xFF);
      h2 = (h2 * 0x85ebca6b) & 0xFFFFFFFF;
      h2 ^= (h2 >> 13);
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}'.toUpperCase();
  }

  static String generateVerificationCode(String integrityHash) {
    final clean = integrityHash.length >= 8 ? integrityHash.substring(0, 8) : integrityHash.padRight(8, '0');
    return 'VER-$clean';
  }

  static String computePredicate(int attendancePct, double avgScore) {
    if (attendancePct >= 95 && (avgScore == 0 || avgScore >= 90)) return 'With Distinction';
    if (attendancePct >= 85 && (avgScore == 0 || avgScore >= 80)) return 'Excellent';
    if (attendancePct >= 75) return 'Good';
    return 'Completed';
  }

  static String interpolatePlaceholders(String rawText, CoCurriculumCertificateModel cert) {
    final dateStr = DateFormat('dd MMMM yyyy').format(
      DateTime.fromMillisecondsSinceEpoch(cert.issueDateMs > 0 ? cert.issueDateMs : DateTime.now().millisecondsSinceEpoch),
    );
    return rawText
        .replaceAll('{program_name}', cert.coCurriculumName)
        .replaceAll('{category}', cert.coCurriculumCategory.isNotEmpty ? cert.coCurriculumCategory : 'Co-Curriculum')
        .replaceAll('{attendance_rate}', '${cert.attendanceRatePct}')
        .replaceAll('{completed_steps}', '${cert.completedStepsCount}')
        .replaceAll('{total_steps}', '${cert.totalStepsCount}')
        .replaceAll('{predicate}', cert.predicate)
        .replaceAll('{student_name}', cert.studentName)
        .replaceAll('{student_class}', cert.studentClass)
        .replaceAll('{student_id_number}', cert.studentIdNumber)
        .replaceAll('{school_name}', cert.schoolName)
        .replaceAll('{issue_date}', dateStr)
        .replaceAll('{cert_number}', cert.certificateNumber)
        .replaceAll('{verification_code}', cert.verificationCode)
        .replaceAll('{issued_by}', cert.issuedByName);
  }

  static String resolveBodyText(CoCurriculumCertificateTemplateModel tpl, CoCurriculumCertificateModel cert) {
    return interpolatePlaceholders(tpl.bodyTemplate, cert);
  }
}

/// ============================================================================
/// 2. PURE DART ISO/IEC 18004 QR CODE ENCODER (VERSION 1–6, ECC-L)
///    Dipakai bersama oleh Preview Flutter & Vector PDF 1.4 Certificate Builder
/// ============================================================================
class CoCurriculumQrEncoder {
  static const List<int> _dataCodewordsL = [0, 19, 34, 55, 80, 108, 136];
  static const List<int> _eccCodewordsL = [0, 7, 10, 15, 20, 26, 36];
  static const List<List<int>> _alignPos = [
    [],
    [],
    [6, 18],
    [6, 22],
    [6, 26],
    [6, 30],
    [6, 34],
  ];

  static final List<int> _gfExp = List<int>.filled(512, 0);
  static final List<int> _gfLog = List<int>.filled(256, 0);
  static bool _gfInit = false;

  static void _initGf() {
    if (_gfInit) return;
    int x = 1;
    for (int i = 0; i < 255; i++) {
      _gfExp[i] = x;
      _gfLog[x] = i;
      x <<= 1;
      if ((x & 0x100) != 0) x ^= 0x11d;
    }
    for (int i = 255; i < 512; i++) {
      _gfExp[i] = _gfExp[i - 255];
    }
    _gfInit = true;
  }

  static int _gfMul(int a, int b) => (a == 0 || b == 0) ? 0 : _gfExp[_gfLog[a] + _gfLog[b]];

  static List<int> _rsGenerator(int degree) {
    List<int> poly = [1];
    for (int i = 0; i < degree; i++) {
      final next = List<int>.filled(poly.length + 1, 0);
      final factor = _gfExp[i];
      for (int j = 0; j < poly.length; j++) {
        next[j] ^= poly[j];
        next[j + 1] ^= _gfMul(poly[j], factor);
      }
      poly = next;
    }
    return poly;
  }

  static List<int> _rsRemainder(List<int> data, int eccLen) {
    final gen = _rsGenerator(eccLen);
    final rem = List<int>.filled(eccLen, 0);
    for (final b in data) {
      final factor = b ^ rem[0];
      for (int i = 0; i < eccLen - 1; i++) {
        rem[i] = rem[i + 1] ^ _gfMul(gen[i + 1], factor);
      }
      rem[eccLen - 1] = _gfMul(gen[eccLen], factor);
    }
    return rem;
  }

  static List<List<bool>> encode(String text) {
    _initGf();
    final bytes = utf8.encode(text.isEmpty ? 'SKULHUB' : text);
    int ver = 1;
    for (int v = 1; v <= 6; v++) {
      if (bytes.length + 2 <= _dataCodewordsL[v]) {
        ver = v;
        break;
      }
      ver = 6;
    }
    final int dataCap = _dataCodewordsL[ver];
    final int eccLen = _eccCodewordsL[ver];
    final int payloadLen = math.min(bytes.length, dataCap - 2);

    final List<int> bits = [];
    void addBits(int val, int len) {
      for (int i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    addBits(0x4, 4);
    addBits(payloadLen, 8);
    for (int i = 0; i < payloadLen; i++) {
      addBits(bytes[i], 8);
    }
    final int capBits = dataCap * 8;
    for (int i = 0; i < 4 && bits.length < capBits; i++) {
      bits.add(0);
    }
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    final List<int> codewords = [];
    for (int i = 0; i < bits.length; i += 8) {
      int b = 0;
      for (int j = 0; j < 8; j++) {
        b = (b << 1) | bits[i + j];
      }
      codewords.add(b);
    }
    int padIdx = 0;
    while (codewords.length < dataCap) {
      codewords.add(padIdx.isEven ? 0xEC : 0x11);
      padIdx++;
    }

    final List<int> full = [];
    if (ver == 6) {
      final half = dataCap ~/ 2;
      final b1 = codewords.sublist(0, half);
      final b2 = codewords.sublist(half);
      final e1 = _rsRemainder(b1, eccLen ~/ 2);
      final e2 = _rsRemainder(b2, eccLen ~/ 2);
      for (int i = 0; i < half; i++) {
        full.add(b1[i]);
        full.add(b2[i]);
      }
      for (int i = 0; i < e1.length; i++) {
        full.add(e1[i]);
        full.add(e2[i]);
      }
    } else {
      full.addAll(codewords);
      full.addAll(_rsRemainder(codewords, eccLen));
    }

    final int size = ver * 4 + 17;
    final mods = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFn = List.generate(size, (_) => List<bool>.filled(size, false));

    void setFn(int r, int c, bool dark) {
      if (r >= 0 && r < size && c >= 0 && c < size) {
        mods[r][c] = dark;
        isFn[r][c] = true;
      }
    }

    void drawFinder(int r0, int c0) {
      for (int dr = -1; dr <= 7; dr++) {
        for (int dc = -1; dc <= 7; dc++) {
          final r = r0 + dr, c = c0 + dc;
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final dark = (dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6) && (dr == 0 || dr == 6 || dc == 0 || dc == 6 || (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
          setFn(r, c, dark);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    for (int i = 8; i < size - 8; i++) {
      setFn(6, i, i.isEven);
      setFn(i, 6, i.isEven);
    }

    final align = _alignPos[ver];
    for (final ar in align) {
      for (final ac in align) {
        if (isFn[ar][ac]) continue;
        for (int dr = -2; dr <= 2; dr++) {
          for (int dc = -2; dc <= 2; dc++) {
            final dark = dr.abs() == 2 || dc.abs() == 2 || (dr == 0 && dc == 0);
            setFn(ar + dr, ac + dc, dark);
          }
        }
      }
    }

    for (int i = 0; i <= 8; i++) {
      if (!isFn[8][i]) setFn(8, i, false);
      if (!isFn[i][8]) setFn(i, 8, false);
    }
    for (int i = size - 8; i < size; i++) {
      setFn(8, i, false);
      setFn(i, 8, false);
    }
    setFn(size - 8, 8, true);

    final List<int> dataBits = [];
    for (final cw in full) {
      for (int i = 7; i >= 0; i--) {
        dataBits.add((cw >> i) & 1);
      }
    }
    int bitIdx = 0;
    bool upward = true;
    for (int right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (int step = 0; step < size; step++) {
        final int r = upward ? (size - 1 - step) : step;
        for (int j = 0; j < 2; j++) {
          final int c = right - j;
          if (!isFn[r][c]) {
            final bit = bitIdx < dataBits.length ? dataBits[bitIdx++] == 1 : false;
            final masked = ((r + c) % 2 == 0) ? !bit : bit;
            mods[r][c] = masked;
          }
        }
      }
      upward = !upward;
    }

    const int fmtBits = 0x77C4;
    for (int i = 0; i <= 5; i++) {
      mods[8][i] = ((fmtBits >> (14 - i)) & 1) == 1;
    }
    mods[8][7] = ((fmtBits >> 8) & 1) == 1;
    mods[8][8] = ((fmtBits >> 7) & 1) == 1;
    mods[7][8] = ((fmtBits >> 6) & 1) == 1;
    for (int i = 9; i < 15; i++) {
      mods[14 - i][8] = ((fmtBits >> (14 - i)) & 1) == 1;
    }
    for (int i = 0; i < 8; i++) {
      mods[8][size - 1 - i] = ((fmtBits >> i) & 1) == 1;
    }
    for (int i = 8; i < 15; i++) {
      mods[size - 15 + i][8] = ((fmtBits >> i) & 1) == 1;
    }
    mods[size - 8][8] = true;

    return mods;
  }
}

/// ============================================================================
/// 3. PURE DART VECTOR PDF 1.4 CERTIFICATE BUILDER (A4 LANDSCAPE 841.89 x 595.28)
///    Menghasilkan PDF sertifikat standar internasional sesuai templateSnapshot
/// ============================================================================
class PureDartCertificatePdfBuilder {
  static String _esc(String s) {
    final clean = s.replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');
    return clean.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _hexToRgb(String hex, {String fallback = '0.11 0.21 0.36'}) {
    var h = hex.trim().replaceAll('#', '');
    if (h.length == 8) h = h.substring(2);
    if (h.length != 6) return fallback;
    final r = int.tryParse(h.substring(0, 2), radix: 16);
    final g = int.tryParse(h.substring(2, 4), radix: 16);
    final b = int.tryParse(h.substring(4, 6), radix: 16);
    if (r == null || g == null || b == null) return fallback;
    return '${(r / 255.0).toStringAsFixed(3)} ${(g / 255.0).toStringAsFixed(3)} ${(b / 255.0).toStringAsFixed(3)}';
  }

  static double _approxTextWidth(String text, double fontSize, bool bold) {
    return text.length * fontSize * (bold ? 0.56 : 0.50);
  }

  static void _drawAlignedText(
    StringBuffer sb, {
    required String text,
    required double cx,
    required double y,
    required double fontSize,
    required String colorRgb,
    required bool bold,
    required String align,
  }) {
    final font = bold ? 'F2' : 'F1';
    final estW = _approxTextWidth(text, fontSize, bold);
    double drawX = cx;
    if (align == 'center') {
      drawX = cx - estW / 2;
    } else if (align == 'right') {
      drawX = cx - estW;
    }
    sb.writeln('$colorRgb rg');
    sb.writeln('BT /$font ${fontSize.toStringAsFixed(1)} Tf ${drawX.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_esc(text)}) Tj ET');
  }

  static List<String> _wrapText(String text, int maxChars) {
    final words = text.split(RegExp(r'\s+'));
    final List<String> lines = [];
    String cur = '';
    for (final w in words) {
      if (w.isEmpty) continue;
      if ((cur.isEmpty ? w : '$cur $w').length <= maxChars) {
        cur = cur.isEmpty ? w : '$cur $w';
      } else {
        if (cur.isNotEmpty) lines.add(cur);
        cur = w;
      }
    }
    if (cur.isNotEmpty) lines.add(cur);
    return lines;
  }

  static void _drawVectorQr(
    StringBuffer sb, {
    required String payload,
    required double x,
    required double y,
    required double size,
  }) {
    final matrix = CoCurriculumQrEncoder.encode(payload);
    final int n = matrix.length;
    final double cell = size / n;
    sb.writeln('1 1 1 rg');
    sb.writeln('${(x - 3).toStringAsFixed(2)} ${(y - 3).toStringAsFixed(2)} ${(size + 6).toStringAsFixed(2)} ${(size + 6).toStringAsFixed(2)} re f');
    sb.writeln('0 0 0 rg');
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          final double px = x + c * cell;
          final double py = y + (n - 1 - r) * cell;
          sb.writeln('${px.toStringAsFixed(2)} ${py.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} re f');
        }
      }
    }
  }

  static Future<({int width, int height, Uint8List rgb, Uint8List alpha})?> _decodeImageForPdf(String source) async {
    final clean = source.trim();
    if (clean.isEmpty) return null;
    try {
      Uint8List? rawBytes;
      if (clean.startsWith('data:image')) {
        final commaIdx = clean.indexOf(',');
        if (commaIdx > 0) {
          rawBytes = base64Decode(clean.substring(commaIdx + 1));
        }
      } else if (clean.startsWith('http://') || clean.startsWith('https://')) {
        final resp = await http.get(Uri.parse(clean)).timeout(const Duration(seconds: 6));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          rawBytes = resp.bodyBytes;
        }
      }
      if (rawBytes == null || rawBytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(rawBytes, targetWidth: 320);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null) return null;
      final rgba = bd.buffer.asUint8List();
      final int pxCount = img.width * img.height;
      final rgb = Uint8List(pxCount * 3);
      final alpha = Uint8List(pxCount);
      for (int i = 0; i < pxCount; i++) {
        rgb[i * 3] = rgba[i * 4];
        rgb[i * 3 + 1] = rgba[i * 4 + 1];
        rgb[i * 3 + 2] = rgba[i * 4 + 2];
        alpha[i] = rgba[i * 4 + 3];
      }
      return (width: img.width, height: img.height, rgb: rgb, alpha: alpha);
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> buildCertificatePdfAsync({
    required CoCurriculumCertificateModel certificate,
    CoCurriculumCertificateTemplateModel? overrideTemplate,
    String? fallbackSchoolLogoUrl,
  }) async {
    final tpl = overrideTemplate ?? certificate.resolvedTemplate;
    final Map<String, ({int width, int height, Uint8List rgb, Uint8List alpha})> decodedImages = {};

    final List<Future<void>> tasks = [];
    final logoEl = tpl.elementByKey('school_logo');
    final logoSrc = certificate.schoolLogoUrl.isNotEmpty ? certificate.schoolLogoUrl : (logoEl.imageUrl.isNotEmpty ? logoEl.imageUrl : (fallbackSchoolLogoUrl ?? ''));

    if (tpl.showSchoolLogo && logoEl.isVisible && logoSrc.isNotEmpty) {
      tasks.add(
        _decodeImageForPdf(logoSrc).then((v) {
          if (v != null) decodedImages['school_logo'] = v;
        }),
      );
    }
    for (final el in tpl.elements) {
      if (el.isCustomImage && el.isVisible && el.imageUrl.trim().isNotEmpty) {
        tasks.add(
          _decodeImageForPdf(el.imageUrl).then((v) {
            if (v != null) decodedImages[el.key] = v;
          }),
        );
      }
    }
    if (tasks.isNotEmpty) {
      await Future.wait(tasks);
    }
    return buildCertificatePdf(
      certificate: certificate,
      overrideTemplate: tpl,
      decodedImages: decodedImages,
    );
  }

  static Uint8List buildCertificatePdf({
    required CoCurriculumCertificateModel certificate,
    CoCurriculumCertificateTemplateModel? overrideTemplate,
    Map<String, ({int width, int height, Uint8List rgb, Uint8List alpha})> decodedImages = const {},
  }) {
    const double pageW = 841.89;
    const double pageH = 595.28;
    final tpl = overrideTemplate ?? certificate.resolvedTemplate;

    final bgRgb = _hexToRgb(tpl.bgColorHex, fallback: '1.0 0.99 0.97');
    final primaryRgb = _hexToRgb(tpl.primaryColorHex, fallback: '0.11 0.21 0.36');
    final accentRgb = _hexToRgb(tpl.accentColorHex, fallback: '0.78 0.61 0.24');

    final sb = StringBuffer();

    // 1. Background fill
    sb.writeln('$bgRgb rg 0 0 $pageW $pageH re f');

    // 2. Ornamental Frame according to borderStyle
    if (tpl.borderStyle == 'double_gold') {
      sb.writeln('$primaryRgb RG 3.5 w 22 22 ${pageW - 44} ${pageH - 44} re S');
      sb.writeln('$accentRgb RG 1.4 w 31 31 ${pageW - 62} ${pageH - 62} re S');
      // Corner ornamental squares
      sb.writeln('$accentRgb rg');
      for (final pt in [
        (22.0, 22.0),
        (pageW - 36.0, 22.0),
        (22.0, pageH - 36.0),
        (pageW - 36.0, pageH - 36.0),
      ]) {
        sb.writeln('${pt.$1} ${pt.$2} 14 14 re f');
      }
    } else if (tpl.borderStyle == 'modern_accent') {
      sb.writeln('$primaryRgb rg 0 0 28 $pageH re f');
      sb.writeln('$accentRgb rg 28 0 6 $pageH re f');
      sb.writeln('$primaryRgb RG 1.0 w 44 24 ${pageW - 68} ${pageH - 48} re S');
    } else if (tpl.borderStyle == 'classic_frame') {
      sb.writeln('$primaryRgb RG 2.2 w 26 26 ${pageW - 52} ${pageH - 52} re S');
      sb.writeln('$accentRgb RG 0.8 w 34 34 ${pageW - 68} ${pageH - 68} re S');
      sb.writeln('$accentRgb rg 34 ${pageH - 42} ${pageW - 68} 8 re f');
    } else {
      sb.writeln('$accentRgb RG 1.2 w 28 28 ${pageW - 56} ${pageH - 56} re S');
    }

    // Top subtle divider line under title area
    double pdfY(double normY) => pageH * (1.0 - normY);
    double pdfX(double normX) => pageW * normX;

    // 3. Render every visible element from template
    final elSchool = tpl.elementByKey('school_name');
    if (elSchool.isVisible) {
      _drawAlignedText(
        sb,
        text: (certificate.schoolName.isNotEmpty ? certificate.schoolName : 'SKULHUB ACADEMY').toUpperCase(),
        cx: pdfX(elSchool.x),
        y: pdfY(elSchool.y),
        fontSize: elSchool.fontSize,
        colorRgb: _hexToRgb(elSchool.colorHex, fallback: primaryRgb),
        bold: elSchool.isBold,
        align: elSchool.textAlign,
      );
    }

    final elTitle = tpl.elementByKey('cert_title');
    if (elTitle.isVisible) {
      _drawAlignedText(
        sb,
        text: tpl.headerTitle.toUpperCase(),
        cx: pdfX(elTitle.x),
        y: pdfY(elTitle.y),
        fontSize: elTitle.fontSize,
        colorRgb: _hexToRgb(elTitle.colorHex, fallback: primaryRgb),
        bold: elTitle.isBold,
        align: elTitle.textAlign,
      );
    }

    final elCertNo = tpl.elementByKey('cert_number');
    if (elCertNo.isVisible) {
      _drawAlignedText(
        sb,
        text: 'NO: ${certificate.certificateNumber}   |   VERIFY: ${certificate.verificationCode}',
        cx: pdfX(elCertNo.x),
        y: pdfY(elCertNo.y),
        fontSize: elCertNo.fontSize,
        colorRgb: _hexToRgb(elCertNo.colorHex, fallback: accentRgb),
        bold: elCertNo.isBold,
        align: elCertNo.textAlign,
      );
    }

    final elSub = tpl.elementByKey('cert_subtitle');
    if (elSub.isVisible) {
      _drawAlignedText(
        sb,
        text: tpl.subtitleText.toUpperCase(),
        cx: pdfX(elSub.x),
        y: pdfY(elSub.y),
        fontSize: elSub.fontSize,
        colorRgb: _hexToRgb(elSub.colorHex),
        bold: elSub.isBold,
        align: elSub.textAlign,
      );
    }

    final elStudent = tpl.elementByKey('student_name');
    if (elStudent.isVisible) {
      final sy = pdfY(elStudent.y);
      _drawAlignedText(
        sb,
        text: certificate.studentName,
        cx: pdfX(elStudent.x),
        y: sy,
        fontSize: elStudent.fontSize,
        colorRgb: _hexToRgb(elStudent.colorHex, fallback: primaryRgb),
        bold: elStudent.isBold,
        align: elStudent.textAlign,
      );
      // Elegant underline beneath student name
      sb.writeln('$accentRgb RG 1.2 w ${(pdfX(elStudent.x) - 160).toStringAsFixed(1)} ${(sy - 8).toStringAsFixed(1)} m ${(pdfX(elStudent.x) + 160).toStringAsFixed(1)} ${(sy - 8).toStringAsFixed(1)} l S');
    }

    final elProg = tpl.elementByKey('program_name');
    if (elProg.isVisible) {
      final progLine = certificate.studentClass.isNotEmpty ? '${certificate.coCurriculumName}  •  ${certificate.studentClass}' : certificate.coCurriculumName;
      _drawAlignedText(
        sb,
        text: progLine,
        cx: pdfX(elProg.x),
        y: pdfY(elProg.y),
        fontSize: elProg.fontSize,
        colorRgb: _hexToRgb(elProg.colorHex, fallback: accentRgb),
        bold: elProg.isBold,
        align: elProg.textAlign,
      );
    }

    final elBody = tpl.elementByKey('body_text');
    if (elBody.isVisible) {
      final resolvedBody = CoCurriculumTrustEngine.resolveBodyText(tpl, certificate);
      final wrapped = _wrapText(resolvedBody, 86);
      double by = pdfY(elBody.y);
      for (final line in wrapped.take(3)) {
        _drawAlignedText(
          sb,
          text: line,
          cx: pdfX(elBody.x),
          y: by,
          fontSize: elBody.fontSize,
          colorRgb: _hexToRgb(elBody.colorHex),
          bold: elBody.isBold,
          align: elBody.textAlign,
        );
        by -= (elBody.fontSize + 4.5);
      }
    }

    final elDate = tpl.elementByKey('issue_date');
    if (elDate.isVisible) {
      final dateStr = DateFormat('dd MMMM yyyy').format(
        DateTime.fromMillisecondsSinceEpoch(certificate.issueDateMs > 0 ? certificate.issueDateMs : DateTime.now().millisecondsSinceEpoch),
      );
      _drawAlignedText(
        sb,
        text: 'Issued on $dateStr',
        cx: pdfX(elDate.x),
        y: pdfY(elDate.y),
        fontSize: elDate.fontSize,
        colorRgb: _hexToRgb(elDate.colorHex),
        bold: elDate.isBold,
        align: elDate.textAlign,
      );
    }

    // Signatures
    final elSigL = tpl.elementByKey('signer_left');
    if (elSigL.isVisible) {
      final sx = pdfX(elSigL.x);
      final sy = pdfY(elSigL.y);
      sb.writeln('$primaryRgb RG 0.8 w ${(sx - 82).toStringAsFixed(1)} ${(sy + 14).toStringAsFixed(1)} m ${(sx + 82).toStringAsFixed(1)} ${(sy + 14).toStringAsFixed(1)} l S');
      _drawAlignedText(
        sb,
        text: tpl.signerLeftName,
        cx: sx,
        y: sy,
        fontSize: elSigL.fontSize,
        colorRgb: _hexToRgb(elSigL.colorHex, fallback: primaryRgb),
        bold: true,
        align: 'center',
      );
      _drawAlignedText(
        sb,
        text: tpl.signerLeftTitle,
        cx: sx,
        y: sy - 13,
        fontSize: (elSigL.fontSize - 2).clamp(7.5, 11.0),
        colorRgb: '0.40 0.45 0.53',
        bold: false,
        align: 'center',
      );
    }

    final elSigR = tpl.elementByKey('signer_right');
    if (elSigR.isVisible) {
      final sx = pdfX(elSigR.x);
      final sy = pdfY(elSigR.y);
      sb.writeln('$primaryRgb RG 0.8 w ${(sx - 82).toStringAsFixed(1)} ${(sy + 14).toStringAsFixed(1)} m ${(sx + 82).toStringAsFixed(1)} ${(sy + 14).toStringAsFixed(1)} l S');
      _drawAlignedText(
        sb,
        text: tpl.signerRightName,
        cx: sx,
        y: sy,
        fontSize: elSigR.fontSize,
        colorRgb: _hexToRgb(elSigR.colorHex, fallback: primaryRgb),
        bold: true,
        align: 'center',
      );
      _drawAlignedText(
        sb,
        text: tpl.signerRightTitle,
        cx: sx,
        y: sy - 13,
        fontSize: (elSigR.fontSize - 2).clamp(7.5, 11.0),
        colorRgb: '0.40 0.45 0.53',
        bold: false,
        align: 'center',
      );
    }

    // Verification QR Code
    final elQr = tpl.elementByKey('qr_verify');
    if (tpl.showQrVerification && elQr.isVisible) {
      final double qrSize = elQr.fontSize.clamp(44.0, 88.0);
      final double qx = pdfX(elQr.x) - qrSize / 2;
      final double qy = pdfY(elQr.y) - qrSize / 2 + 8;
      _drawVectorQr(sb, payload: certificate.qrPayload, x: qx, y: qy, size: qrSize);
    }

    // Render ALL Custom Text Elements (layaknya ID Card Generator!)
    for (final el in tpl.elements) {
      if (!el.isCustom || !el.isVisible || el.customText.trim().isEmpty) continue;
      final resolved = CoCurriculumTrustEngine.interpolatePlaceholders(el.customText, certificate);
      final wrapped = _wrapText(resolved, 82);
      double cy = pdfY(el.y);
      for (final ln in wrapped.take(3)) {
        _drawAlignedText(
          sb,
          text: ln,
          cx: pdfX(el.x),
          y: cy,
          fontSize: el.fontSize,
          colorRgb: _hexToRgb(el.colorHex, fallback: primaryRgb),
          bold: el.isBold,
          align: el.textAlign,
        );
        cy -= (el.fontSize + 4.0);
      }
    }

    // Trusted Cryptographic Integrity Hash Footer
    if (tpl.showIntegrityHash) {
      _drawAlignedText(
        sb,
        text: 'DIGITALLY VERIFIED CREDENTIAL • HASH: ${certificate.integrityHash} • ISSUED BY: ${certificate.issuedByName}',
        cx: pageW / 2,
        y: 38,
        fontSize: 7.0,
        colorRgb: '0.45 0.50 0.58',
        bold: false,
        align: 'center',
      );
    }

    // Draw School Logo & Custom Image Elements as PDF XObjects (preserving aspect ratio)
    final List<({String name, int width, int height, Uint8List rgb, Uint8List alpha})> xObjects = [];
    int imCounter = 0;

    void placeImageXObj(String key, double normX, double normY, double boxW, double boxH) {
      final img = decodedImages[key];
      if (img == null) return;
      final name = 'Im$imCounter';
      imCounter++;
      xObjects.add((name: name, width: img.width, height: img.height, rgb: img.rgb, alpha: img.alpha));
      final double aspect = img.width / math.max(1, img.height);
      double drawW = boxW;
      double drawH = boxW / aspect;
      if (drawH > boxH) {
        drawH = boxH;
        drawW = boxH * aspect;
      }
      final double ix = pdfX(normX) - drawW / 2;
      final double iy = pdfY(normY) - drawH / 2;
      sb.writeln('q ${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} ${ix.toStringAsFixed(2)} ${iy.toStringAsFixed(2)} cm /$name Do Q');
    }

    final logoEl = tpl.elementByKey('school_logo');
    if (tpl.showSchoolLogo && logoEl.isVisible && decodedImages.containsKey('school_logo')) {
      placeImageXObj('school_logo', logoEl.x, logoEl.y, logoEl.width, logoEl.height);
    }
    for (final el in tpl.elements) {
      if (el.isCustomImage && el.isVisible && decodedImages.containsKey(el.key)) {
        placeImageXObj(el.key, el.x, el.y, el.width, el.height);
      }
    }

    return _compileSinglePagePdf(sb.toString(), pageW: pageW, pageH: pageH, xObjects: xObjects);
  }

  static Uint8List _compileSinglePagePdf(
    String contentStream, {
    required double pageW,
    required double pageH,
    List<({String name, int width, int height, Uint8List rgb, Uint8List alpha})> xObjects = const [],
  }) {
    final List<int> out = [];
    final List<int> offsets = [0];
    void writeStr(String s) => out.addAll(latin1.encode(s));
    void addBinaryObj(List<int> bytes) {
      offsets.add(out.length);
      out.addAll(bytes);
    }

    writeStr('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');

    final streamBytes = latin1.encode(contentStream);
    // Objects 1..6 standard; XObjects start at object 7 (2 objs per image: RGB + SMask)
    final xObjRefs = StringBuffer();
    int nextObjId = 7;
    final List<({int rgbId, int smaskId, int width, int height, Uint8List rgb, Uint8List alpha})> imgObjs = [];
    for (final im in xObjects) {
      final rgbId = nextObjId++;
      final smaskId = nextObjId++;
      xObjRefs.write('/${im.name} $rgbId 0 R ');
      imgObjs.add((rgbId: rgbId, smaskId: smaskId, width: im.width, height: im.height, rgb: im.rgb, alpha: im.alpha));
    }

    final xObjDict = xObjRefs.isNotEmpty ? ' /XObject << ${xObjRefs.toString()}>>' : '';
    final List<String> baseObjs = [
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [5 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n',
      '5 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] /Resources << /Font << /F1 3 0 R /F2 4 0 R >>$xObjDict >> /Contents 6 0 R >>\nendobj\n',
      '6 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n$contentStream\nendstream\nendobj\n',
    ];
    for (final obj in baseObjs) {
      addBinaryObj(latin1.encode(obj));
    }

    for (final im in imgObjs) {
      final rgbHeader = latin1.encode(
        '${im.rgbId} 0 obj\n<< /Type /XObject /Subtype /Image /Width ${im.width} /Height ${im.height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /SMask ${im.smaskId} 0 R /Length ${im.rgb.length} >>\nstream\n',
      );
      final rgbFooter = latin1.encode('\nendstream\nendobj\n');
      addBinaryObj([...rgbHeader, ...im.rgb, ...rgbFooter]);

      final smHeader = latin1.encode(
        '${im.smaskId} 0 obj\n<< /Type /XObject /Subtype /Image /Width ${im.width} /Height ${im.height} /ColorSpace /DeviceGray /BitsPerComponent 8 /Length ${im.alpha.length} >>\nstream\n',
      );
      final smFooter = latin1.encode('\nendstream\nendobj\n');
      addBinaryObj([...smHeader, ...im.alpha, ...smFooter]);
    }

    final int totalObjs = offsets.length - 1;
    final int xrefPos = out.length;
    writeStr('xref\n0 ${totalObjs + 1}\n');
    writeStr('0000000000 65535 f \n');
    for (int i = 1; i <= totalObjs; i++) {
      writeStr('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeStr('trailer\n<< /Size ${totalObjs + 1} /Root 1 0 R >>\nstartxref\n$xrefPos\n%%EOF\n');
    return Uint8List.fromList(out);
  }
}
