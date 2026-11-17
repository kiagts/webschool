class IdCardElement {
  double x;
  double y;
  double w;
  double h;
  double fontSize;
  double rotation;

  double borderRadius;
  double borderWidth;
  String borderColorHex;
  String colorHex;
  String bgColorHex;

  String textAlign;
  String label;
  String elementTitle;
  bool isVisible;
  bool isBold;
  bool isItalic;

  int zIndex;
  String imageUrl;

  /// Jenis bentuk vektor / kode:
  /// '' (bukan shape), 'rectangle', 'circle', 'pill', 'line', 'qr', 'barcode'
  String shapeType;

  /// Jenis kode untuk elemen QR/Barcode: 'qr' (QR Code 2D) atau 'barcode' (Code-128 1D)
  String codeType;

  /// Template sumber data dinamis untuk QR Code / Barcode:
  /// Contoh: '{user_id}', '{student_id}', '{name}', '{class_name}', '{student_id} - {name}'
  String codeData;

  IdCardElement({
    this.x = 0,
    this.y = 0,
    this.w = 100,
    this.h = 50,
    this.fontSize = 10,
    this.rotation = 0,
    this.borderRadius = 0,
    this.borderWidth = 0,
    this.borderColorHex = '#000000',
    this.colorHex = '#000000',
    this.bgColorHex = '',
    this.textAlign = 'left',
    this.label = '',
    this.elementTitle = '',
    this.isVisible = true,
    this.isBold = true,
    this.isItalic = false,
    this.zIndex = 1,
    this.imageUrl = '',
    this.shapeType = '',
    this.codeType = 'qr',
    this.codeData = '{user_id}',
  });

  factory IdCardElement.fromMap(Map<String, dynamic>? map) {
    if (map == null) return IdCardElement();
    double parseD(dynamic v, double fallback) {
      if (v is num) return v.toDouble();
      if (v != null) return double.tryParse(v.toString()) ?? fallback;
      return fallback;
    }

    int parseI(dynamic v, int fallback) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v != null) return int.tryParse(v.toString()) ?? fallback;
      return fallback;
    }

    final String rawShapeType = map['shapeType']?.toString() ?? '';
    final String rawCodeType = map['codeType']?.toString() ?? (rawShapeType == 'barcode' ? 'barcode' : 'qr');
    final String rawCodeData = map['codeData']?.toString() ?? (map['label']?.toString().trim().isNotEmpty == true && (rawShapeType == 'qr' || rawShapeType == 'barcode') ? map['label'].toString() : '{user_id}');

    return IdCardElement(
      x: parseD(map['x'], 0),
      y: parseD(map['y'], 0),
      w: parseD(map['w'], 100),
      h: parseD(map['h'], 50),
      fontSize: parseD(map['fontSize'], 10),
      rotation: parseD(map['rotation'], 0),
      borderRadius: parseD(map['borderRadius'], 0),
      borderWidth: parseD(map['borderWidth'], 0),
      borderColorHex: map['borderColorHex']?.toString() ?? '#000000',
      colorHex: map['colorHex']?.toString() ?? '#000000',
      bgColorHex: map['bgColorHex']?.toString() ?? '',
      textAlign: map['textAlign']?.toString() ?? 'left',
      label: map['label']?.toString() ?? '',
      elementTitle: map['elementTitle']?.toString() ?? '',
      isVisible: map['isVisible'] ?? true,
      isBold: map['isBold'] ?? true,
      isItalic: map['isItalic'] ?? false,
      zIndex: parseI(map['zIndex'], 1),
      imageUrl: map['imageUrl']?.toString() ?? '',
      shapeType: rawShapeType,
      codeType: rawCodeType,
      codeData: rawCodeData,
    );
  }

  Map<String, dynamic> toMap() => {
    'x': x,
    'y': y,
    'w': w,
    'h': h,
    'fontSize': fontSize,
    'rotation': rotation,
    'borderRadius': borderRadius,
    'borderWidth': borderWidth,
    'borderColorHex': borderColorHex,
    'colorHex': colorHex,
    if (bgColorHex.isNotEmpty) 'bgColorHex': bgColorHex,
    'textAlign': textAlign,
    'label': label,
    if (elementTitle.isNotEmpty) 'elementTitle': elementTitle,
    'isVisible': isVisible,
    'isBold': isBold,
    'isItalic': isItalic,
    'zIndex': zIndex,
    'imageUrl': imageUrl,
    if (shapeType.isNotEmpty) 'shapeType': shapeType,
    if (codeType.isNotEmpty && codeType != 'qr') 'codeType': codeType,
    if (codeData.isNotEmpty && codeData != '{user_id}') 'codeData': codeData,
  };

  IdCardElement clone() => IdCardElement.fromMap(toMap());
}

class IdCardLayoutModel {
  String backgroundUrl;
  String cardBgColorHex;
  String headerBannerColorHex;
  double headerBannerHeight;
  String accentBarColorHex;

  IdCardElement photo;
  IdCardElement qrCode;
  IdCardElement name;
  IdCardElement nisn;
  IdCardElement className;
  IdCardElement schoolLogo;
  IdCardElement schoolName;
  List<IdCardElement> customLabels;
  List<IdCardElement> customImages;
  List<IdCardElement> customShapes;

  IdCardLayoutModel({
    required this.backgroundUrl,
    this.cardBgColorHex = '#FFFFFF',
    this.headerBannerColorHex = '',
    this.headerBannerHeight = 0.0,
    this.accentBarColorHex = '',
    required this.photo,
    required this.qrCode,
    required this.name,
    required this.nisn,
    required this.className,
    required this.schoolLogo,
    required this.schoolName,
    List<IdCardElement>? customLabels,
    List<IdCardElement>? customImages,
    List<IdCardElement>? customShapes,
  }) : customLabels = customLabels ?? [],
       customImages = customImages ?? [],
       customShapes = customShapes ?? [];

  factory IdCardLayoutModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return IdCardLayoutModel.defaultFrontVertical();
    return IdCardLayoutModel(
      backgroundUrl: map['backgroundUrl']?.toString() ?? '',
      cardBgColorHex: map['cardBgColorHex']?.toString() ?? '#FFFFFF',
      headerBannerColorHex: map['headerBannerColorHex']?.toString() ?? '',
      headerBannerHeight: (map['headerBannerHeight'] is num) ? (map['headerBannerHeight'] as num).toDouble() : (double.tryParse(map['headerBannerHeight']?.toString() ?? '') ?? 0.0),
      accentBarColorHex: map['accentBarColorHex']?.toString() ?? '',
      photo: IdCardElement.fromMap(
        map['photo'] is Map ? Map<String, dynamic>.from(map['photo'] as Map) : null,
      ),
      qrCode: IdCardElement.fromMap(
        map['qrCode'] is Map ? Map<String, dynamic>.from(map['qrCode'] as Map) : null,
      ),
      name: IdCardElement.fromMap(
        map['name'] is Map ? Map<String, dynamic>.from(map['name'] as Map) : null,
      ),
      nisn: IdCardElement.fromMap(
        map['nisn'] is Map ? Map<String, dynamic>.from(map['nisn'] as Map) : null,
      ),
      className: IdCardElement.fromMap(
        map['className'] is Map ? Map<String, dynamic>.from(map['className'] as Map) : null,
      ),
      schoolLogo: IdCardElement.fromMap(
        map['schoolLogo'] is Map ? Map<String, dynamic>.from(map['schoolLogo'] as Map) : null,
      ),
      schoolName: IdCardElement.fromMap(
        map['schoolName'] is Map ? Map<String, dynamic>.from(map['schoolName'] as Map) : null,
      ),
      customLabels: map['customLabels'] is List
          ? List<IdCardElement>.from(
              (map['customLabels'] as List).map(
                (x) => IdCardElement.fromMap(
                  x is Map ? Map<String, dynamic>.from(x) : null,
                ),
              ),
            )
          : [],
      customImages: map['customImages'] is List
          ? List<IdCardElement>.from(
              (map['customImages'] as List).map(
                (x) => IdCardElement.fromMap(
                  x is Map ? Map<String, dynamic>.from(x) : null,
                ),
              ),
            )
          : [],
      customShapes: map['customShapes'] is List
          ? List<IdCardElement>.from(
              (map['customShapes'] as List).map(
                (x) => IdCardElement.fromMap(
                  x is Map ? Map<String, dynamic>.from(x) : null,
                ),
              ),
            )
          : [],
    );
  }

  Map<String, dynamic> toMap() => {
    'backgroundUrl': backgroundUrl,
    'cardBgColorHex': cardBgColorHex,
    if (headerBannerColorHex.isNotEmpty) 'headerBannerColorHex': headerBannerColorHex,
    if (headerBannerHeight > 0) 'headerBannerHeight': headerBannerHeight,
    if (accentBarColorHex.isNotEmpty) 'accentBarColorHex': accentBarColorHex,
    'photo': photo.toMap(),
    'qrCode': qrCode.toMap(),
    'name': name.toMap(),
    'nisn': nisn.toMap(),
    'className': className.toMap(),
    'schoolLogo': schoolLogo.toMap(),
    'schoolName': schoolName.toMap(),
    'customLabels': customLabels.map((x) => x.toMap()).toList(),
    'customImages': customImages.map((x) => x.toMap()).toList(),
    'customShapes': customShapes.map((x) => x.toMap()).toList(),
  };

  IdCardLayoutModel clone() => IdCardLayoutModel.fromMap(toMap());

  // ===========================================================================
  // 1. MODERN INDIGO BENTO STUDENT ID (VERTICAL & HORIZONTAL)
  // ===========================================================================
  factory IdCardLayoutModel.defaultFrontVertical() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#0F172A',
      headerBannerHeight: 72,
      accentBarColorHex: '#4F46E5',
      customShapes: [
        IdCardElement(
          elementTitle: 'Top Right Indigo Glow',
          shapeType: 'circle',
          x: 98,
          y: -26,
          w: 82,
          h: 82,
          colorHex: '#1E1B4B',
          borderWidth: 0,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Top Right Electric Orb',
          shapeType: 'circle',
          x: 122,
          y: 16,
          w: 44,
          h: 44,
          colorHex: '#4F46E5',
          borderWidth: 0,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Header Accent Strip',
          shapeType: 'pill',
          x: 0,
          y: 70,
          w: 153,
          h: 3.5,
          colorHex: '#6366F1',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Header Role Pill',
          shapeType: 'pill',
          x: 38,
          y: 27,
          w: 94,
          h: 11.5,
          colorHex: '#312E81',
          borderColorHex: '#818CF8',
          borderWidth: 0.6,
          borderRadius: 6,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Main Bento Card Surface',
          shapeType: 'rectangle',
          x: 9,
          y: 82,
          w: 135,
          h: 150,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 12,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Photo Outer Frame Halo',
          shapeType: 'rectangle',
          x: 47.5,
          y: 44.5,
          w: 58,
          h: 71,
          colorHex: '#FFFFFF',
          borderColorHex: '#C7D2FE',
          borderWidth: 1.2,
          borderRadius: 11,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Bento Data Container',
          shapeType: 'rectangle',
          x: 16,
          y: 136,
          w: 121,
          h: 36,
          colorHex: '#F8FAFC',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.7,
          borderRadius: 8,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Bento Accent Indicator',
          shapeType: 'pill',
          x: 16,
          y: 141,
          w: 3.2,
          h: 26,
          colorHex: '#4F46E5',
          borderRadius: 2,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Bottom QR Verification Dock',
          shapeType: 'rectangle',
          x: 16,
          y: 177,
          w: 121,
          h: 48,
          colorHex: '#EEF2FF',
          borderColorHex: '#C7D2FE',
          borderWidth: 0.7,
          borderRadius: 9,
          zIndex: 2,
        ),
      ],
      schoolLogo: IdCardElement(x: 10, y: 11, w: 23, h: 23, zIndex: 4),
      schoolName: IdCardElement(
        x: 38,
        y: 11,
        w: 105,
        h: 14,
        fontSize: 7.4,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      photo: IdCardElement(
        x: 50.5,
        y: 47.5,
        w: 52,
        h: 65,
        borderRadius: 9,
        borderWidth: 1.2,
        borderColorHex: '#4F46E5',
        zIndex: 5,
      ),
      name: IdCardElement(
        x: 14,
        y: 118,
        w: 125,
        h: 15,
        fontSize: 9.0,
        colorHex: '#0F172A',
        textAlign: 'center',
        isBold: true,
        zIndex: 5,
      ),
      nisn: IdCardElement(
        x: 52,
        y: 141,
        w: 80,
        h: 12,
        fontSize: 7.3,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 5,
      ),
      className: IdCardElement(
        x: 52,
        y: 155,
        w: 80,
        h: 12,
        fontSize: 7.1,
        colorHex: '#475569',
        textAlign: 'left',
        isBold: false,
        zIndex: 5,
      ),
      qrCode: IdCardElement(
        x: 92,
        y: 181,
        w: 40,
        h: 40,
        colorHex: '#0F172A',
        bgColorHex: '#FFFFFF',
        borderRadius: 5,
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 5,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Card Type Badge',
          x: 43,
          y: 29.5,
          w: 84,
          h: 9,
          fontSize: 5.4,
          colorHex: '#E0E7FF',
          textAlign: 'left',
          label: 'STUDENT IDENTITY CARD',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'ID Prefix Label',
          x: 23,
          y: 141,
          w: 27,
          h: 12,
          fontSize: 6.6,
          colorHex: '#4F46E5',
          textAlign: 'left',
          label: 'NISN',
          isBold: true,
          zIndex: 5,
        ),
        IdCardElement(
          elementTitle: 'Class Prefix Label',
          x: 23,
          y: 155,
          w: 27,
          h: 12,
          fontSize: 6.6,
          colorHex: '#64748B',
          textAlign: 'left',
          label: 'KELAS',
          isBold: true,
          zIndex: 5,
        ),
        IdCardElement(
          elementTitle: 'QR Verification Title',
          x: 22,
          y: 187,
          w: 66,
          h: 12,
          fontSize: 6.2,
          colorHex: '#312E81',
          textAlign: 'left',
          label: 'VERIFIED ID PASS',
          isBold: true,
          zIndex: 5,
        ),
        IdCardElement(
          elementTitle: 'Academic Year Caption',
          x: 22,
          y: 199,
          w: 66,
          h: 18,
          fontSize: 5.8,
          colorHex: '#4F46E5',
          textAlign: 'left',
          label: 'VALID: {academic_year}\nSCAN QR ACCESS',
          isBold: false,
          zIndex: 5,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultBackVertical() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#0F172A',
      headerBannerHeight: 36,
      accentBarColorHex: '#4F46E5',
      customShapes: [
        IdCardElement(
          elementTitle: 'Back Top Circle Accent',
          shapeType: 'circle',
          x: 116,
          y: -16,
          w: 48,
          h: 48,
          colorHex: '#312E81',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Header Bottom Line',
          shapeType: 'pill',
          x: 0,
          y: 34.5,
          w: 153,
          h: 2.5,
          colorHex: '#6366F1',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Rules Bento Card',
          shapeType: 'rectangle',
          x: 10,
          y: 44,
          w: 133,
          h: 118,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 10,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Rules Header Accent Pill',
          shapeType: 'pill',
          x: 18,
          y: 52,
          w: 36,
          h: 3,
          colorHex: '#4F46E5',
          borderRadius: 2,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'QR Verification Dock',
          shapeType: 'rectangle',
          x: 10,
          y: 168,
          w: 133,
          h: 62,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 10,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(isVisible: false),
      schoolName: IdCardElement(isVisible: false),
      photo: IdCardElement(isVisible: false),
      name: IdCardElement(isVisible: false),
      nisn: IdCardElement(isVisible: false),
      className: IdCardElement(isVisible: false),
      qrCode: IdCardElement(
        x: 92,
        y: 176,
        w: 44,
        h: 44,
        colorHex: '#0F172A',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 3,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Back Header Title',
          x: 12,
          y: 12,
          w: 129,
          h: 14,
          fontSize: 7.2,
          colorHex: '#FFFFFF',
          textAlign: 'center',
          label: 'KETENTUAN KARTU IDENTITAS',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Card Rules Body',
          x: 18,
          y: 60,
          w: 117,
          h: 96,
          fontSize: 6.7,
          colorHex: '#334155',
          textAlign: 'left',
          label: '1. Kartu ini merupakan identitas resmi selama berada di lingkungan {school_name}.\n2. Wajib dibawa setiap hari untuk presensi QR & layanan akademik.\n3. Apabila ditemukan, mohon dikembalikan ke bagian administrasi sekolah.',
          isBold: false,
          isItalic: false,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Back QR Info Label',
          x: 18,
          y: 182,
          w: 68,
          h: 34,
          fontSize: 6.2,
          colorHex: '#475569',
          textAlign: 'left',
          label: 'DIGITAL VERIFICATION\nID: {student_id}\nTA: {academic_year}',
          isBold: true,
          zIndex: 3,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultFrontHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#0F172A',
      headerBannerHeight: 44,
      accentBarColorHex: '#4F46E5',
      customShapes: [
        IdCardElement(
          elementTitle: 'Header Right Indigo Circle',
          shapeType: 'circle',
          x: 188,
          y: -24,
          w: 74,
          h: 74,
          colorHex: '#1E1B4B',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Header Secondary Orb',
          shapeType: 'circle',
          x: 214,
          y: 10,
          w: 38,
          h: 38,
          colorHex: '#4F46E5',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Header Accent Line',
          shapeType: 'pill',
          x: 0,
          y: 42.5,
          w: 244,
          h: 2.5,
          colorHex: '#6366F1',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Header Badge Pill',
          shapeType: 'pill',
          x: 42,
          y: 24,
          w: 122,
          h: 12,
          colorHex: '#312E81',
          borderColorHex: '#818CF8',
          borderWidth: 0.5,
          borderRadius: 6,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Photo Backdrop Card',
          shapeType: 'rectangle',
          x: 11,
          y: 50,
          w: 56,
          h: 74,
          colorHex: '#FFFFFF',
          borderColorHex: '#C7D2FE',
          borderWidth: 1.0,
          borderRadius: 9,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Data Bento Box',
          shapeType: 'rectangle',
          x: 73,
          y: 72,
          w: 105,
          h: 38,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 8,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Data Left Pill',
          shapeType: 'pill',
          x: 73,
          y: 77,
          w: 3.2,
          h: 28,
          colorHex: '#4F46E5',
          borderRadius: 2,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Right QR Bento Dock',
          shapeType: 'rectangle',
          x: 184,
          y: 52,
          w: 50,
          h: 82,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(x: 12, y: 10, w: 24, h: 24, zIndex: 3),
      schoolName: IdCardElement(
        x: 42,
        y: 9,
        w: 188,
        h: 14,
        fontSize: 8.3,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 13,
        y: 52,
        w: 52,
        h: 70,
        borderRadius: 8,
        borderWidth: 1.2,
        borderColorHex: '#4F46E5',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 73,
        y: 52,
        w: 105,
        h: 16,
        fontSize: 9.4,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 109,
        y: 77,
        w: 65,
        h: 12,
        fontSize: 7.4,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 109,
        y: 92,
        w: 65,
        h: 12,
        fontSize: 7.2,
        colorHex: '#475569',
        textAlign: 'left',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 188,
        y: 57,
        w: 42,
        h: 42,
        colorHex: '#0F172A',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Card Title Subtitle',
          x: 47,
          y: 26.5,
          w: 112,
          h: 10,
          fontSize: 5.6,
          colorHex: '#E0E7FF',
          textAlign: 'left',
          label: 'OFFICIAL STUDENT ID CARD',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'ID Prefix Label',
          x: 80,
          y: 77,
          w: 27,
          h: 12,
          fontSize: 6.8,
          colorHex: '#4F46E5',
          textAlign: 'left',
          label: 'NISN',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Class Prefix Label',
          x: 80,
          y: 92,
          w: 27,
          h: 12,
          fontSize: 6.8,
          colorHex: '#64748B',
          textAlign: 'left',
          label: 'KELAS',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Valid Year Footer',
          x: 73,
          y: 116,
          w: 105,
          h: 12,
          fontSize: 6.2,
          colorHex: '#64748B',
          textAlign: 'left',
          label: 'TAHUN AJARAN: {academic_year}',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'QR Scan Caption',
          x: 186,
          y: 105,
          w: 46,
          h: 22,
          fontSize: 5.6,
          colorHex: '#4F46E5',
          textAlign: 'center',
          label: 'VERIFIED\nQR PASS',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultBackHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#0F172A',
      headerBannerHeight: 30,
      accentBarColorHex: '#4F46E5',
      customShapes: [
        IdCardElement(
          elementTitle: 'Back Header Accent Line',
          shapeType: 'pill',
          x: 0,
          y: 28.5,
          w: 244,
          h: 2.0,
          colorHex: '#6366F1',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Rules Box Frame',
          shapeType: 'rectangle',
          x: 12,
          y: 38,
          w: 162,
          h: 98,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'QR Frame Box',
          shapeType: 'rectangle',
          x: 180,
          y: 38,
          w: 52,
          h: 98,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(isVisible: false),
      schoolName: IdCardElement(isVisible: false),
      photo: IdCardElement(isVisible: false),
      name: IdCardElement(isVisible: false),
      nisn: IdCardElement(isVisible: false),
      className: IdCardElement(isVisible: false),
      qrCode: IdCardElement(
        x: 185,
        y: 48,
        w: 42,
        h: 42,
        colorHex: '#0F172A',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 3,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Back Header Title',
          x: 14,
          y: 9,
          w: 216,
          h: 14,
          fontSize: 7.4,
          colorHex: '#FFFFFF',
          textAlign: 'left',
          label: 'TATA TERTIB & KETENTUAN KARTU IDENTITAS',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Card Rules Body',
          x: 20,
          y: 46,
          w: 146,
          h: 82,
          fontSize: 6.8,
          colorHex: '#334155',
          textAlign: 'left',
          label: '1. Kartu ini wajib dibawa setiap hari sekolah.\n2. Digunakan untuk presensi QR & layanan akademik di {school_name}.\n3. Jika ditemukan mohon dikembalikan ke pihak administrasi sekolah.',
          isBold: false,
          isItalic: false,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Back QR Footer Caption',
          x: 182,
          y: 98,
          w: 48,
          h: 28,
          fontSize: 5.6,
          colorHex: '#475569',
          textAlign: 'center',
          label: 'ID: {student_id}\n{academic_year}',
          isBold: true,
          zIndex: 3,
        ),
      ],
      customImages: [],
    );
  }

  // ===========================================================================
  // 2. MODERN ASYMMETRIC SPLIT EXAM PASS (EMERALD CYBER-CLEAN)
  // ===========================================================================
  factory IdCardLayoutModel.examFrontHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '',
      headerBannerHeight: 0,
      accentBarColorHex: '#10B981',
      customShapes: [
        IdCardElement(
          elementTitle: 'Left Emerald Sidebar Panel',
          shapeType: 'rectangle',
          x: 0,
          y: 0,
          w: 74,
          h: 148,
          colorHex: '#064E3B',
          borderRadius: 0,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Sidebar Glow Circle',
          shapeType: 'circle',
          x: -18,
          y: -18,
          w: 60,
          h: 60,
          colorHex: '#047857',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Sidebar Verified Pill',
          shapeType: 'pill',
          x: 9,
          y: 118,
          w: 56,
          h: 13,
          colorHex: '#047857',
          borderColorHex: '#34D399',
          borderWidth: 0.6,
          borderRadius: 6.5,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Top Exam Badge Pill',
          shapeType: 'pill',
          x: 82,
          y: 10,
          w: 152,
          h: 18,
          colorHex: '#ECFDF5',
          borderColorHex: '#6EE7B7',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Exam Data Container',
          shapeType: 'rectangle',
          x: 82,
          y: 68,
          w: 102,
          h: 40,
          colorHex: '#FFFFFF',
          borderColorHex: '#D1FAE5',
          borderWidth: 0.9,
          borderRadius: 8,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Exam Data Accent Bar',
          shapeType: 'pill',
          x: 82,
          y: 74,
          w: 3.2,
          h: 28,
          colorHex: '#059669',
          borderRadius: 2,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Exam QR Box',
          shapeType: 'rectangle',
          x: 188,
          y: 68,
          w: 46,
          h: 64,
          colorHex: '#FFFFFF',
          borderColorHex: '#D1FAE5',
          borderWidth: 0.9,
          borderRadius: 8,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(x: 25, y: 10, w: 24, h: 24, zIndex: 3),
      schoolName: IdCardElement(
        x: 82,
        y: 32,
        w: 152,
        h: 13,
        fontSize: 7.4,
        colorHex: '#047857',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 13,
        y: 42,
        w: 48,
        h: 66,
        borderRadius: 8,
        borderWidth: 1.5,
        borderColorHex: '#34D399',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 82,
        y: 47,
        w: 152,
        h: 16,
        fontSize: 9.6,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 124,
        y: 74,
        w: 56,
        h: 12,
        fontSize: 7.4,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 124,
        y: 90,
        w: 56,
        h: 12,
        fontSize: 7.3,
        colorHex: '#334155',
        textAlign: 'left',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 191,
        y: 72,
        w: 40,
        h: 40,
        colorHex: '#064E3B',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Exam Banner Subtitle',
          x: 88,
          y: 14.5,
          w: 140,
          h: 11,
          fontSize: 6.3,
          colorHex: '#047857',
          textAlign: 'center',
          label: 'KARTU PESERTA UJIAN  |  {academic_year}',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Exam ID Prefix',
          x: 88,
          y: 74,
          w: 34,
          h: 12,
          fontSize: 6.6,
          colorHex: '#059669',
          textAlign: 'left',
          label: 'NO. UJIAN',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Exam Room Prefix',
          x: 88,
          y: 90,
          w: 34,
          h: 12,
          fontSize: 6.6,
          colorHex: '#64748B',
          textAlign: 'left',
          label: 'RUANG/KLS',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Exam Footer Note',
          x: 82,
          y: 114,
          w: 102,
          h: 22,
          fontSize: 6.0,
          colorHex: '#64748B',
          textAlign: 'left',
          label: 'Wajib dibawa selama pelaksanaan ujian berlangsung.',
          isBold: false,
          isItalic: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Sidebar Verified Tag',
          x: 11,
          y: 120.5,
          w: 52,
          h: 10,
          fontSize: 5.4,
          colorHex: '#A7F3D0',
          textAlign: 'center',
          label: 'EXAM VERIFIED',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'QR Scan Tag',
          x: 189,
          y: 116,
          w: 44,
          h: 12,
          fontSize: 5.3,
          colorHex: '#047857',
          textAlign: 'center',
          label: 'SCAN PASS',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.examBackHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#064E3B',
      headerBannerHeight: 30,
      accentBarColorHex: '#10B981',
      customShapes: [
        IdCardElement(
          elementTitle: 'Header Bottom Emerald Strip',
          shapeType: 'pill',
          x: 0,
          y: 28.5,
          w: 244,
          h: 2.0,
          colorHex: '#10B981',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Exam Rules Box',
          shapeType: 'rectangle',
          x: 12,
          y: 38,
          w: 162,
          h: 98,
          colorHex: '#FFFFFF',
          borderColorHex: '#A7F3D0',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Exam Back QR Box',
          shapeType: 'rectangle',
          x: 180,
          y: 38,
          w: 52,
          h: 98,
          colorHex: '#ECFDF5',
          borderColorHex: '#A7F3D0',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(isVisible: false),
      schoolName: IdCardElement(isVisible: false),
      photo: IdCardElement(isVisible: false),
      name: IdCardElement(isVisible: false),
      nisn: IdCardElement(isVisible: false),
      className: IdCardElement(isVisible: false),
      qrCode: IdCardElement(
        x: 185,
        y: 48,
        w: 42,
        h: 42,
        colorHex: '#064E3B',
        bgColorHex: '#FFFFFF',
        borderRadius: 5,
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 3,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Exam Back Title',
          x: 14,
          y: 9,
          w: 216,
          h: 14,
          fontSize: 7.4,
          colorHex: '#FFFFFF',
          textAlign: 'left',
          label: 'TATA TERTIB PESERTA UJIAN  |  {academic_year}',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Exam Rules List',
          x: 18,
          y: 46,
          w: 150,
          h: 84,
          fontSize: 6.8,
          colorHex: '#334155',
          textAlign: 'left',
          label: '1. Peserta wajib hadir 15 menit sebelum ujian dimulai.\n2. Menunjukkan Kartu Peserta Ujian kepada pengawas ruang.\n3. Dilarang membawa perangkat komunikasi atau catatan tanpa izin.',
          isBold: false,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Exam Back QR Caption',
          x: 182,
          y: 98,
          w: 48,
          h: 28,
          fontSize: 5.6,
          colorHex: '#065F46',
          textAlign: 'center',
          label: 'EXAM PASS\n{student_id}',
          isBold: true,
          zIndex: 3,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.examFrontVertical() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#064E3B',
      headerBannerHeight: 68,
      accentBarColorHex: '#10B981',
      customShapes: [
        IdCardElement(
          elementTitle: 'Header Circle Accent',
          shapeType: 'circle',
          x: 104,
          y: -20,
          w: 68,
          h: 68,
          colorHex: '#047857',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Exam Header Pill Badge',
          shapeType: 'pill',
          x: 38,
          y: 27,
          w: 98,
          h: 12,
          colorHex: '#047857',
          borderColorHex: '#34D399',
          borderWidth: 0.6,
          borderRadius: 6,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Photo Backdrop Box',
          shapeType: 'rectangle',
          x: 48,
          y: 46,
          w: 57,
          h: 69,
          colorHex: '#FFFFFF',
          borderColorHex: '#A7F3D0',
          borderWidth: 1.0,
          borderRadius: 10,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Exam Data Frame',
          shapeType: 'rectangle',
          x: 12,
          y: 138,
          w: 129,
          h: 36,
          colorHex: '#FFFFFF',
          borderColorHex: '#A7F3D0',
          borderWidth: 0.8,
          borderRadius: 8,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Exam Data Left Strip',
          shapeType: 'pill',
          x: 12,
          y: 143,
          w: 3.2,
          h: 26,
          colorHex: '#10B981',
          borderRadius: 2,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Exam QR Dock',
          shapeType: 'rectangle',
          x: 12,
          y: 180,
          w: 129,
          h: 48,
          colorHex: '#ECFDF5',
          borderColorHex: '#A7F3D0',
          borderWidth: 0.7,
          borderRadius: 9,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(x: 10, y: 11, w: 23, h: 23, zIndex: 3),
      schoolName: IdCardElement(
        x: 38,
        y: 11,
        w: 104,
        h: 14,
        fontSize: 7.3,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 51,
        y: 49,
        w: 51,
        h: 63,
        borderRadius: 8,
        borderWidth: 1.4,
        borderColorHex: '#10B981',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 10,
        y: 119,
        w: 133,
        h: 15,
        fontSize: 9.0,
        colorHex: '#0F172A',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 52,
        y: 143,
        w: 84,
        h: 12,
        fontSize: 7.2,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 52,
        y: 157,
        w: 84,
        h: 12,
        fontSize: 7.1,
        colorHex: '#334155',
        textAlign: 'left',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 94,
        y: 184,
        w: 40,
        h: 40,
        colorHex: '#064E3B',
        bgColorHex: '#FFFFFF',
        borderRadius: 5,
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Exam Banner Subtitle',
          x: 43,
          y: 29.5,
          w: 88,
          h: 9,
          fontSize: 5.5,
          colorHex: '#A7F3D0',
          textAlign: 'left',
          label: 'KARTU PESERTA UJIAN',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Exam ID Prefix',
          x: 19,
          y: 143,
          w: 30,
          h: 12,
          fontSize: 6.6,
          colorHex: '#047857',
          textAlign: 'left',
          label: 'NO.ID',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Exam Room Prefix',
          x: 19,
          y: 157,
          w: 30,
          h: 12,
          fontSize: 6.6,
          colorHex: '#047857',
          textAlign: 'left',
          label: 'RUANG',
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'Exam Pass Status Text',
          x: 18,
          y: 192,
          w: 70,
          h: 24,
          fontSize: 6.0,
          colorHex: '#065F46',
          textAlign: 'left',
          label: 'EXAM PASS VERIFIED\nTA: {academic_year}',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.examBackVertical() {
    return IdCardLayoutModel.defaultBackVertical()
      ..headerBannerColorHex = '#064E3B'
      ..accentBarColorHex = '#10B981'
      ..qrCode.colorHex = '#064E3B'
      ..customShapes[0].colorHex = '#047857'
      ..customShapes[1].colorHex = '#10B981'
      ..customShapes[3].colorHex = '#10B981'
      ..customLabels[0].label = 'TATA TERTIB PESERTA UJIAN';
  }
}

/// Model Template Kartu Multi-Keperluan Sekolah (`IdCardTemplateModel`).
class IdCardTemplateModel {
  String id;
  String name;
  String category;
  String customCategoryLabel;
  String activeOrientation; // 'vertical' | 'horizontal'
  String paperSize; // 'A4' | 'F4' | 'Legal'
  String frontPrintAlign; // 'left' | 'center' | 'right'
  String backPrintAlign; // 'left' | 'center' | 'right'
  bool mirrorBackRowOrder;

  /// Jika true, saat mencetak Depan & Belakang, Sisi Belakang dicetak langsung
  /// berdampingan di samping Sisi Depan pada halaman yang sama (untuk kertas PVC lipat).
  bool printSideBySideFold;

  /// Jarak spasi tengah (dalam satuan pt) antara kartu Depan dan Belakang saat mode lipat PVC (default 5.0)
  double foldGap;

  /// Jika true, saat mencetak kartu berorientasi Vertikal dalam mode lipat berdampingan,
  /// pasangan kartu dirotasi 90 derajat menjadi bentuk vertikal agar muat 2 kolom per baris (hemat kertas).
  bool rotateVerticalFoldOnPrint;

  bool isLegacyMigrated;
  int updatedAtMs;

  IdCardLayoutModel verticalFront;
  IdCardLayoutModel verticalBack;
  IdCardLayoutModel horizontalFront;
  IdCardLayoutModel horizontalBack;

  IdCardTemplateModel({
    this.id = 'default_student_id',
    this.name = 'Neo-Indigo Bento Student ID',
    this.category = 'student_id',
    this.customCategoryLabel = '',
    required this.activeOrientation,
    this.paperSize = 'A4',
    this.frontPrintAlign = 'center',
    this.backPrintAlign = 'right',
    this.mirrorBackRowOrder = true,
    this.printSideBySideFold = true,
    this.foldGap = 5.0,
    this.rotateVerticalFoldOnPrint = true,
    this.isLegacyMigrated = false,
    int? updatedAtMs,
    required this.verticalFront,
    required this.verticalBack,
    required this.horizontalFront,
    required this.horizontalBack,
  }) : updatedAtMs = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch;

  factory IdCardTemplateModel.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
    String? fallbackName,
    bool markAsLegacy = false,
  }) {
    final bool isOldSchema = !map.containsKey('verticalFront');

    final String resolvedId = (map['id']?.toString().trim().isNotEmpty ?? false) ? map['id'].toString().trim() : (fallbackId ?? 'legacy_id_card');
    final String resolvedName = (map['name']?.toString().trim().isNotEmpty ?? false) ? map['name'].toString().trim() : (fallbackName ?? 'Kartu Identitas Sekolah');
    final String resolvedCategory = map['category']?.toString() ?? 'student_id';
    final String resolvedCustomCatLabel = map['custom_category_label']?.toString() ?? '';
    final String resolvedPaper = map['paperSize']?.toString() ?? 'A4';
    final String resolvedFrontAlign = map['front_print_align']?.toString() ?? 'center';
    final String resolvedBackAlign = map['back_print_align']?.toString() ?? 'right';
    final bool resolvedMirror = map['mirror_back_row_order'] is bool ? map['mirror_back_row_order'] as bool : true;
    final bool resolvedSideBySide = map['print_side_by_side_fold'] is bool ? map['print_side_by_side_fold'] as bool : true;
    final double resolvedFoldGap = (map['fold_gap'] is num) ? (map['fold_gap'] as num).toDouble().clamp(0.0, 40.0) : 5.0;
    final bool resolvedRotateVertFold = map['rotate_vertical_fold_on_print'] is bool ? map['rotate_vertical_fold_on_print'] as bool : true;
    final int resolvedUpdated = map['updated_at_ms'] is int ? map['updated_at_ms'] as int : DateTime.now().millisecondsSinceEpoch;

    if (isOldSchema) {
      final String oldOri = map['activeOrientation']?.toString() ?? map['orientation']?.toString() ?? 'vertical';
      final IdCardLayoutModel oldVertFront = map['verticalLayout'] is Map
          ? IdCardLayoutModel.fromMap(
              Map<String, dynamic>.from(map['verticalLayout'] as Map),
            )
          : IdCardLayoutModel.fromMap(map);
      final IdCardLayoutModel oldHorzFront = map['horizontalLayout'] is Map
          ? IdCardLayoutModel.fromMap(
              Map<String, dynamic>.from(map['horizontalLayout'] as Map),
            )
          : IdCardLayoutModel.fromMap(map);

      return IdCardTemplateModel(
        id: resolvedId,
        name: resolvedName,
        category: resolvedCategory,
        customCategoryLabel: resolvedCustomCatLabel,
        activeOrientation: oldOri,
        paperSize: resolvedPaper,
        frontPrintAlign: resolvedFrontAlign,
        backPrintAlign: resolvedBackAlign,
        mirrorBackRowOrder: resolvedMirror,
        printSideBySideFold: resolvedSideBySide,
        foldGap: resolvedFoldGap,
        rotateVerticalFoldOnPrint: resolvedRotateVertFold,
        isLegacyMigrated: true,
        updatedAtMs: resolvedUpdated,
        verticalFront: oldVertFront,
        verticalBack: IdCardLayoutModel.defaultBackVertical(),
        horizontalFront: oldHorzFront,
        horizontalBack: IdCardLayoutModel.defaultBackHorizontal(),
      );
    }

    return IdCardTemplateModel(
      id: resolvedId,
      name: resolvedName,
      category: resolvedCategory,
      customCategoryLabel: resolvedCustomCatLabel,
      activeOrientation: map['activeOrientation']?.toString() ?? 'vertical',
      paperSize: resolvedPaper,
      frontPrintAlign: resolvedFrontAlign,
      backPrintAlign: resolvedBackAlign,
      mirrorBackRowOrder: resolvedMirror,
      printSideBySideFold: resolvedSideBySide,
      foldGap: resolvedFoldGap,
      rotateVerticalFoldOnPrint: resolvedRotateVertFold,
      isLegacyMigrated: markAsLegacy || (map['is_legacy_migrated'] == true),
      updatedAtMs: resolvedUpdated,
      verticalFront: IdCardLayoutModel.fromMap(
        map['verticalFront'] is Map ? Map<String, dynamic>.from(map['verticalFront'] as Map) : null,
      ),
      verticalBack: IdCardLayoutModel.fromMap(
        map['verticalBack'] is Map ? Map<String, dynamic>.from(map['verticalBack'] as Map) : null,
      ),
      horizontalFront: IdCardLayoutModel.fromMap(
        map['horizontalFront'] is Map ? Map<String, dynamic>.from(map['horizontalFront'] as Map) : null,
      ),
      horizontalBack: IdCardLayoutModel.fromMap(
        map['horizontalBack'] is Map ? Map<String, dynamic>.from(map['horizontalBack'] as Map) : null,
      ),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'category': category,
    if (customCategoryLabel.isNotEmpty) 'custom_category_label': customCategoryLabel,
    'activeOrientation': activeOrientation,
    'paperSize': paperSize,
    'front_print_align': frontPrintAlign,
    'back_print_align': back_print_align_val,
    'mirror_back_row_order': mirrorBackRowOrder,
    'print_side_by_side_fold': printSideBySideFold,
    'fold_gap': foldGap,
    'rotate_vertical_fold_on_print': rotateVerticalFoldOnPrint,
    'is_legacy_migrated': isLegacyMigrated,
    'updated_at_ms': updatedAtMs,
    'verticalFront': verticalFront.toMap(),
    'verticalBack': verticalBack.toMap(),
    'horizontalFront': horizontalFront.toMap(),
    'horizontalBack': horizontalBack.toMap(),
  };

  String get back_print_align_val => backPrintAlign;

  IdCardTemplateModel clone({
    String? newId,
    String? newName,
    String? newCategory,
    String? newCustomCategoryLabel,
  }) {
    final cloned = IdCardTemplateModel.fromMap(toMap());
    if (newId != null) cloned.id = newId;
    if (newName != null) cloned.name = newName;
    if (newCategory != null) cloned.category = newCategory;
    if (newCustomCategoryLabel != null) {
      cloned.customCategoryLabel = newCustomCategoryLabel;
    }
    cloned.isLegacyMigrated = false;
    cloned.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
    return cloned;
  }

  factory IdCardTemplateModel.defaultTemplate({
    String id = 'default_student_id',
    String name = 'Neo-Indigo Bento Student ID',
  }) {
    return IdCardTemplateModel(
      id: id,
      name: name,
      category: 'student_id',
      activeOrientation: 'vertical',
      paperSize: 'A4',
      verticalFront: IdCardLayoutModel.defaultFrontVertical(),
      verticalBack: IdCardLayoutModel.defaultBackVertical(),
      horizontalFront: IdCardLayoutModel.defaultFrontHorizontal(),
      horizontalBack: IdCardLayoutModel.defaultBackHorizontal(),
    );
  }

  factory IdCardTemplateModel.defaultExamTemplate({
    String id = 'default_exam_card',
    String name = 'Emerald Split-Panel Exam Pass',
  }) {
    return IdCardTemplateModel(
      id: id,
      name: name,
      category: 'exam_card',
      activeOrientation: 'horizontal',
      paperSize: 'A4',
      verticalFront: IdCardLayoutModel.examFrontVertical(),
      verticalBack: IdCardLayoutModel.examBackVertical(),
      horizontalFront: IdCardLayoutModel.examFrontHorizontal(),
      horizontalBack: IdCardLayoutModel.examBackHorizontal(),
    );
  }

  factory IdCardTemplateModel.defaultEventOrLibraryTemplate({
    String id = 'default_library_card',
    String name = 'Royal Violet Bento Library Card',
    String category = 'library_card',
    String customCategoryLabel = '',
    String primaryHexOverride = '',
    String accentHexOverride = '',
  }) {
    final bool isEvent = category == 'event_card';
    final bool isVisitor = category == 'visitor_pass';
    final bool isStaff = category == 'staff_id';

    if (isStaff) {
      return _buildModernObsidianGoldStaffPreset(
        id: id,
        name: name,
        customCategoryLabel: customCategoryLabel,
      );
    }
    if (isEvent) {
      return _buildModernCrimsonEventPreset(
        id: id,
        name: name,
        customCategoryLabel: customCategoryLabel,
      );
    }
    if (isVisitor) {
      return _buildModernNordicCyanVisitorPreset(
        id: id,
        name: name,
        customCategoryLabel: customCategoryLabel,
      );
    }
    return _buildModernVioletArchLibraryPreset(
      id: id,
      name: name,
      category: category,
      customCategoryLabel: customCategoryLabel,
      primaryHexOverride: primaryHexOverride,
      accentHexOverride: accentHexOverride,
    );
  }

  // ===========================================================================
  // 3. ROYAL VIOLET BENTO LIBRARY & LAB MEMBER CARD
  // ===========================================================================
  static IdCardTemplateModel _buildModernVioletArchLibraryPreset({
    required String id,
    required String name,
    String category = 'library_card',
    String customCategoryLabel = '',
    String primaryHexOverride = '',
    String accentHexOverride = '',
  }) {
    final String primaryHex = primaryHexOverride.isNotEmpty ? primaryHexOverride : '#2E1065';
    final String accentHex = accentHexOverride.isNotEmpty ? accentHexOverride : '#8B5CF6';
    final String badgeText = customCategoryLabel.trim().isNotEmpty ? customCategoryLabel.trim().toUpperCase() : 'SMART LIBRARY & LAB MEMBER';

    final frontV = IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#FAF5FF',
      headerBannerColorHex: primaryHex,
      headerBannerHeight: 58,
      accentBarColorHex: accentHex,
      customShapes: [
        IdCardElement(
          elementTitle: 'Arch Center Wave Circle',
          shapeType: 'circle',
          x: 12,
          y: 14,
          w: 129,
          h: 66,
          colorHex: primaryHex,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Top Right Violet Glow',
          shapeType: 'circle',
          x: 108,
          y: -18,
          w: 60,
          h: 60,
          colorHex: accentHex,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Avatar Ring Halo',
          shapeType: 'circle',
          x: 46.5,
          y: 42.5,
          w: 60,
          h: 60,
          colorHex: '#FFFFFF',
          borderColorHex: '#DDD6FE',
          borderWidth: 1.4,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Member Role Pill',
          shapeType: 'pill',
          x: 18,
          y: 124,
          w: 117,
          h: 14,
          colorHex: '#EDE9FE',
          borderColorHex: '#C4B5FD',
          borderWidth: 0.7,
          borderRadius: 7,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'ID Bento Box',
          shapeType: 'rectangle',
          x: 12,
          y: 143,
          w: 129,
          h: 32,
          colorHex: '#FFFFFF',
          borderColorHex: '#DDD6FE',
          borderWidth: 0.8,
          borderRadius: 8,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'QR Verification Dock',
          shapeType: 'rectangle',
          x: 12,
          y: 180,
          w: 129,
          h: 48,
          colorHex: '#FFFFFF',
          borderColorHex: '#DDD6FE',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(x: 11, y: 11, w: 22, h: 22, zIndex: 3),
      schoolName: IdCardElement(
        x: 37,
        y: 14,
        w: 104,
        h: 14,
        fontSize: 7.2,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 50.5,
        y: 46.5,
        w: 52,
        h: 52,
        borderRadius: 26,
        borderWidth: 1.5,
        borderColorHex: accentHex,
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 10,
        y: 106,
        w: 133,
        h: 15,
        fontSize: 9.0,
        colorHex: '#1E1B4B',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 20,
        y: 147,
        w: 113,
        h: 11,
        fontSize: 7.4,
        colorHex: '#2E1065',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 20,
        y: 160,
        w: 113,
        h: 11,
        fontSize: 6.9,
        colorHex: '#6D28D9',
        textAlign: 'center',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 94,
        y: 184,
        w: 40,
        h: 40,
        colorHex: primaryHex,
        codeType: 'qr',
        codeData: '{student_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Member Badge Text',
          x: 22,
          y: 127.5,
          w: 109,
          h: 10,
          fontSize: 5.5,
          colorHex: '#5B21B6',
          textAlign: 'center',
          label: badgeText,
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Library Access Label',
          x: 20,
          y: 192,
          w: 68,
          h: 24,
          fontSize: 6.0,
          colorHex: '#4C1D95',
          textAlign: 'left',
          label: 'DIGITAL LIBRARY\nACCESS: {academic_year}',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );

    final frontH = IdCardLayoutModel.defaultFrontHorizontal()
      ..cardBgColorHex = '#FAF5FF'
      ..headerBannerColorHex = primaryHex
      ..accentBarColorHex = accentHex
      ..photo.borderColorHex = accentHex
      ..qrCode.colorHex = primaryHex
      ..qrCode.codeData = '{student_id}';
    if (frontH.customShapes.length >= 7) {
      frontH.customShapes[0].colorHex = '#4C1D95';
      frontH.customShapes[1].colorHex = accentHex;
      frontH.customShapes[2].colorHex = accentHex;
      frontH.customShapes[3].colorHex = '#4C1D95';
      frontH.customShapes[3].borderColorHex = '#C4B5FD';
      frontH.customShapes[6].colorHex = accentHex;
    }
    if (frontH.customLabels.isNotEmpty) {
      frontH.customLabels[0].label = badgeText;
      frontH.customLabels[0].colorHex = '#EDE9FE';
    }

    final backV = IdCardLayoutModel.defaultBackVertical()
      ..headerBannerColorHex = primaryHex
      ..accentBarColorHex = accentHex
      ..qrCode.colorHex = primaryHex
      ..customShapes[0].colorHex = '#4C1D95'
      ..customShapes[1].colorHex = accentHex
      ..customShapes[3].colorHex = accentHex;

    final backH = IdCardLayoutModel.defaultBackHorizontal()
      ..headerBannerColorHex = primaryHex
      ..accentBarColorHex = accentHex
      ..qrCode.colorHex = primaryHex
      ..customShapes[0].colorHex = accentHex;

    return IdCardTemplateModel(
      id: id,
      name: name,
      category: category,
      customCategoryLabel: customCategoryLabel,
      activeOrientation: 'vertical',
      paperSize: 'A4',
      verticalFront: frontV,
      verticalBack: backV,
      horizontalFront: frontH,
      horizontalBack: backH,
    );
  }

  // ===========================================================================
  // 4. EXECUTIVE OBSIDIAN & GOLD TEACHER / STAFF ID
  // ===========================================================================
  static IdCardTemplateModel _buildModernObsidianGoldStaffPreset({
    required String id,
    required String name,
    String customCategoryLabel = '',
  }) {
    final String badgeText = customCategoryLabel.trim().isNotEmpty ? customCategoryLabel.trim().toUpperCase() : 'OFFICIAL EDUCATOR & STAFF';

    final frontV = IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F8FAFC',
      headerBannerColorHex: '#090D16',
      headerBannerHeight: 68,
      accentBarColorHex: '#D97706',
      customShapes: [
        IdCardElement(
          elementTitle: 'Gold Header Accent Bar',
          shapeType: 'pill',
          x: 0,
          y: 66,
          w: 153,
          h: 3.5,
          colorHex: '#F59E0B',
          borderRadius: 0,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Dark Slate Corner Circle',
          shapeType: 'circle',
          x: 102,
          y: -22,
          w: 70,
          h: 70,
          colorHex: '#1E293B',
          borderColorHex: '#F59E0B',
          borderWidth: 0.7,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Photo Gold Halo Frame',
          shapeType: 'rectangle',
          x: 48,
          y: 45,
          w: 57,
          h: 71,
          colorHex: '#FFFFFF',
          borderColorHex: '#FDE68A',
          borderWidth: 1.2,
          borderRadius: 10,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Staff Role Gold Pill',
          shapeType: 'pill',
          x: 18,
          y: 138,
          w: 117,
          h: 14,
          colorHex: '#FEF3C7',
          borderColorHex: '#F59E0B',
          borderWidth: 0.7,
          borderRadius: 7,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Staff Info Box',
          shapeType: 'rectangle',
          x: 12,
          y: 156,
          w: 129,
          h: 24,
          colorHex: '#FFFFFF',
          borderColorHex: '#E2E8F0',
          borderWidth: 0.8,
          borderRadius: 7,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Staff QR Dock',
          shapeType: 'rectangle',
          x: 12,
          y: 184,
          w: 129,
          h: 46,
          colorHex: '#FFFFFF',
          borderColorHex: '#FDE68A',
          borderWidth: 0.8,
          borderRadius: 8,
          zIndex: 1,
        ),
      ],
      schoolLogo: IdCardElement(x: 11, y: 12, w: 24, h: 24, zIndex: 3),
      schoolName: IdCardElement(
        x: 40,
        y: 14,
        w: 102,
        h: 18,
        fontSize: 7.4,
        colorHex: '#F8FAFC',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 51,
        y: 48,
        w: 51,
        h: 65,
        borderRadius: 8,
        borderWidth: 1.5,
        borderColorHex: '#D97706',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 10,
        y: 119,
        w: 133,
        h: 15,
        fontSize: 9.0,
        colorHex: '#0F172A',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 16,
        y: 159,
        w: 121,
        h: 10,
        fontSize: 7.1,
        colorHex: '#0F172A',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 16,
        y: 169,
        w: 121,
        h: 10,
        fontSize: 6.7,
        colorHex: '#B45309',
        textAlign: 'center',
        isBold: true,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 94,
        y: 188,
        w: 38,
        h: 38,
        colorHex: '#090D16',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Staff Badge Label',
          x: 22,
          y: 141.5,
          w: 109,
          h: 10,
          fontSize: 5.5,
          colorHex: '#92400E',
          textAlign: 'center',
          label: badgeText,
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Executive Verified Caption',
          x: 18,
          y: 196,
          w: 70,
          h: 22,
          fontSize: 5.8,
          colorHex: '#92400E',
          textAlign: 'left',
          label: 'AUTHORIZED STAFF\nYEAR: {academic_year}',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );

    final frontH = IdCardLayoutModel.defaultFrontHorizontal()
      ..headerBannerColorHex = '#090D16'
      ..accentBarColorHex = '#D97706'
      ..photo.borderColorHex = '#D97706';
    if (frontH.customShapes.length >= 7) {
      frontH.customShapes[0].colorHex = '#1E293B';
      frontH.customShapes[1].colorHex = '#D97706';
      frontH.customShapes[2].colorHex = '#F59E0B';
      frontH.customShapes[3].colorHex = '#1E293B';
      frontH.customShapes[3].borderColorHex = '#F59E0B';
      frontH.customShapes[6].colorHex = '#D97706';
    }
    if (frontH.customLabels.length >= 3) {
      frontH.customLabels[0].label = badgeText;
      frontH.customLabels[0].colorHex = '#FDE68A';
      frontH.customLabels[1].label = 'NIP/ID';
      frontH.customLabels[1].colorHex = '#B45309';
      frontH.customLabels[2].label = 'JABATAN';
    }

    final backV = IdCardLayoutModel.defaultBackVertical()
      ..headerBannerColorHex = '#090D16'
      ..accentBarColorHex = '#D97706'
      ..customShapes[0].colorHex = '#1E293B'
      ..customShapes[1].colorHex = '#F59E0B'
      ..customShapes[3].colorHex = '#D97706';

    final backH = IdCardLayoutModel.defaultBackHorizontal()
      ..headerBannerColorHex = '#090D16'
      ..accentBarColorHex = '#D97706'
      ..customShapes[0].colorHex = '#F59E0B';

    return IdCardTemplateModel(
      id: id,
      name: name,
      category: 'staff_id',
      customCategoryLabel: customCategoryLabel,
      activeOrientation: 'vertical',
      paperSize: 'A4',
      verticalFront: frontV,
      verticalBack: backV,
      horizontalFront: frontH,
      horizontalBack: backH,
    );
  }

  // ===========================================================================
  // 5. CRIMSON PRESTIGE EVENT & COMMITTEE VIP LANYARD PASS
  // ===========================================================================
  static IdCardTemplateModel _buildModernCrimsonEventPreset({
    required String id,
    required String name,
    String customCategoryLabel = '',
  }) {
    final String badgeText = customCategoryLabel.trim().isNotEmpty ? customCategoryLabel.trim().toUpperCase() : 'EVENT & COMMITTEE VIP PASS';

    final frontH = IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#FFF1F2',
      headerBannerColorHex: '#881337',
      headerBannerHeight: 46,
      accentBarColorHex: '#E11D48',
      customShapes: [
        IdCardElement(
          elementTitle: 'Crimson Top Right Orb',
          shapeType: 'circle',
          x: 190,
          y: -22,
          w: 74,
          h: 74,
          colorHex: '#BE123C',
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Lanyard Slot Cutout Indicator',
          shapeType: 'pill',
          x: 108,
          y: 3.5,
          w: 28,
          h: 4.0,
          colorHex: '#4C0519',
          borderColorHex: '#FDA4AF',
          borderWidth: 0.5,
          borderRadius: 2,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'VIP Badge Pill',
          shapeType: 'pill',
          x: 42,
          y: 25,
          w: 132,
          h: 13,
          colorHex: '#FFE4E6',
          borderRadius: 6.5,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Main White Bento Card',
          shapeType: 'rectangle',
          x: 10,
          y: 52,
          w: 166,
          h: 84,
          colorHex: '#FFFFFF',
          borderColorHex: '#FECDD3',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Right QR Verification Box',
          shapeType: 'rectangle',
          x: 180,
          y: 52,
          w: 54,
          h: 84,
          colorHex: '#FFFFFF',
          borderColorHex: '#FECDD3',
          borderWidth: 0.8,
          borderRadius: 9,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Committee Info Strip',
          shapeType: 'rectangle',
          x: 72,
          y: 78,
          w: 98,
          h: 34,
          colorHex: '#FFF1F2',
          borderColorHex: '#FECDD3',
          borderWidth: 0.7,
          borderRadius: 7,
          zIndex: 2,
        ),
      ],
      schoolLogo: IdCardElement(x: 12, y: 11, w: 24, h: 24, zIndex: 3),
      schoolName: IdCardElement(
        x: 42,
        y: 10,
        w: 186,
        h: 13,
        fontSize: 8.0,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 16,
        y: 58,
        w: 50,
        h: 68,
        borderRadius: 8,
        borderWidth: 1.4,
        borderColorHex: '#E11D48',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 72,
        y: 58,
        w: 98,
        h: 16,
        fontSize: 9.2,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 78,
        y: 83,
        w: 86,
        h: 12,
        fontSize: 7.3,
        colorHex: '#881337',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 78,
        y: 96,
        w: 86,
        h: 12,
        fontSize: 7.1,
        colorHex: '#475569',
        textAlign: 'left',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 186,
        y: 58,
        w: 42,
        h: 42,
        colorHex: '#881337',
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'VIP Pill Text',
          x: 46,
          y: 27.5,
          w: 124,
          h: 10,
          fontSize: 5.6,
          colorHex: '#9F1239',
          textAlign: 'center',
          label: badgeText,
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'QR Scan Label',
          x: 183,
          y: 106,
          w: 48,
          h: 22,
          fontSize: 5.6,
          colorHex: '#9F1239',
          textAlign: 'center',
          label: 'SCAN FOR\nVIP ACCESS',
          isBold: true,
          zIndex: 3,
        ),
        IdCardElement(
          elementTitle: 'Event Year Tag',
          x: 72,
          y: 117,
          w: 98,
          h: 11,
          fontSize: 6.0,
          colorHex: '#BE123C',
          textAlign: 'left',
          label: 'OFFICIAL EVENT | {academic_year}',
          isBold: true,
          zIndex: 4,
        ),
      ],
      customImages: [],
    );

    final frontV = IdCardLayoutModel.defaultFrontVertical()
      ..cardBgColorHex = '#FFF1F2'
      ..headerBannerColorHex = '#881337'
      ..accentBarColorHex = '#E11D48'
      ..photo.borderColorHex = '#E11D48'
      ..qrCode.colorHex = '#881337';
    if (frontV.customShapes.length >= 9) {
      frontV.customShapes[0].colorHex = '#9F1239';
      frontV.customShapes[1].colorHex = '#E11D48';
      frontV.customShapes[2].colorHex = '#FB7185';
      frontV.customShapes[3].colorHex = '#4C0519';
      frontV.customShapes[3].borderColorHex = '#FDA4AF';
      frontV.customShapes[7].colorHex = '#E11D48';
      frontV.customShapes[8].colorHex = '#FFE4E6';
      frontV.customShapes[8].borderColorHex = '#FECDD3';
    }
    if (frontV.customLabels.isNotEmpty) {
      frontV.customLabels[0].label = badgeText;
      frontV.customLabels[0].colorHex = '#FFE4E6';
    }

    final backV = IdCardLayoutModel.defaultBackVertical()
      ..headerBannerColorHex = '#881337'
      ..accentBarColorHex = '#E11D48'
      ..qrCode.colorHex = '#881337'
      ..customShapes[0].colorHex = '#9F1239'
      ..customShapes[1].colorHex = '#E11D48'
      ..customShapes[3].colorHex = '#E11D48';

    final backH = IdCardLayoutModel.defaultBackHorizontal()
      ..headerBannerColorHex = '#881337'
      ..accentBarColorHex = '#E11D48'
      ..qrCode.colorHex = '#881337'
      ..customShapes[0].colorHex = '#E11D48';

    return IdCardTemplateModel(
      id: id,
      name: name,
      category: 'event_card',
      customCategoryLabel: customCategoryLabel,
      activeOrientation: 'horizontal',
      paperSize: 'A4',
      verticalFront: frontV,
      verticalBack: backV,
      horizontalFront: frontH,
      horizontalBack: backH,
    );
  }

  // ===========================================================================
  // 6. NORDIC OCEAN CYAN MINIMALIST VISITOR & GATE PASS
  // ===========================================================================
  static IdCardTemplateModel _buildModernNordicCyanVisitorPreset({
    required String id,
    required String name,
    String customCategoryLabel = '',
  }) {
    final String badgeText = customCategoryLabel.trim().isNotEmpty ? customCategoryLabel.trim().toUpperCase() : 'VISITOR & GATE ACCESS PASS';

    final frontH = IdCardLayoutModel(
      backgroundUrl: '',
      cardBgColorHex: '#F0F9FF',
      headerBannerColorHex: '',
      headerBannerHeight: 0,
      accentBarColorHex: '#0284C7',
      customShapes: [
        IdCardElement(
          elementTitle: 'Left Ocean Spine',
          shapeType: 'rectangle',
          x: 0,
          y: 0,
          w: 12,
          h: 153,
          colorHex: '#0C4A6E',
          borderRadius: 0,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Main White Card Surface',
          shapeType: 'rectangle',
          x: 18,
          y: 10,
          w: 216,
          h: 130,
          colorHex: '#FFFFFF',
          borderColorHex: '#BAE6FD',
          borderWidth: 1.0,
          borderRadius: 10,
          zIndex: 1,
        ),
        IdCardElement(
          elementTitle: 'Top Header Cyan Pill',
          shapeType: 'pill',
          x: 26,
          y: 18,
          w: 146,
          h: 22,
          colorHex: '#0C4A6E',
          borderRadius: 7,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Visitor Badge Strip',
          shapeType: 'pill',
          x: 78,
          y: 102,
          w: 94,
          h: 14,
          colorHex: '#E0F2FE',
          borderColorHex: '#7DD3FC',
          borderWidth: 0.6,
          borderRadius: 7,
          zIndex: 2,
        ),
        IdCardElement(
          elementTitle: 'Right QR Sky Dock',
          shapeType: 'rectangle',
          x: 178,
          y: 18,
          w: 48,
          h: 114,
          colorHex: '#F0F9FF',
          borderColorHex: '#BAE6FD',
          borderWidth: 0.8,
          borderRadius: 8,
          zIndex: 2,
        ),
      ],
      schoolLogo: IdCardElement(x: 31, y: 20, w: 18, h: 18, zIndex: 3),
      schoolName: IdCardElement(
        x: 53,
        y: 23,
        w: 114,
        h: 13,
        fontSize: 7.2,
        colorHex: '#FFFFFF',
        textAlign: 'left',
        isBold: true,
        zIndex: 3,
      ),
      photo: IdCardElement(
        x: 26,
        y: 48,
        w: 46,
        h: 64,
        borderRadius: 8,
        borderWidth: 1.2,
        borderColorHex: '#0284C7',
        zIndex: 4,
      ),
      name: IdCardElement(
        x: 78,
        y: 50,
        w: 94,
        h: 15,
        fontSize: 9.2,
        colorHex: '#0F172A',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      nisn: IdCardElement(
        x: 78,
        y: 69,
        w: 94,
        h: 12,
        fontSize: 7.4,
        colorHex: '#0284C7',
        textAlign: 'left',
        isBold: true,
        zIndex: 4,
      ),
      className: IdCardElement(
        x: 78,
        y: 83,
        w: 94,
        h: 12,
        fontSize: 7.2,
        colorHex: '#475569',
        textAlign: 'left',
        isBold: false,
        zIndex: 4,
      ),
      qrCode: IdCardElement(
        x: 182,
        y: 38,
        w: 40,
        h: 40,
        colorHex: '#0C4A6E',
        bgColorHex: '#FFFFFF',
        borderRadius: 5,
        codeType: 'qr',
        codeData: '{user_id}',
        zIndex: 4,
      ),
      customLabels: [
        IdCardElement(
          elementTitle: 'Visitor Pass Badge',
          x: 82,
          y: 105.5,
          w: 86,
          h: 10,
          fontSize: 5.3,
          colorHex: '#0369A1',
          textAlign: 'center',
          label: badgeText,
          isBold: true,
          zIndex: 4,
        ),
        IdCardElement(
          elementTitle: 'QR Gate Caption',
          x: 180,
          y: 88,
          w: 44,
          h: 26,
          fontSize: 5.6,
          colorHex: '#0369A1',
          textAlign: 'center',
          label: 'GATE PASS\nQR CODE',
          isBold: true,
          zIndex: 3,
        ),
      ],
      customImages: [],
    );

    final frontV = IdCardLayoutModel.defaultFrontVertical()
      ..cardBgColorHex = '#F0F9FF'
      ..headerBannerColorHex = '#0C4A6E'
      ..accentBarColorHex = '#0284C7'
      ..photo.borderColorHex = '#0284C7'
      ..qrCode.colorHex = '#0C4A6E';
    if (frontV.customShapes.length >= 9) {
      frontV.customShapes[0].colorHex = '#075985';
      frontV.customShapes[1].colorHex = '#0284C7';
      frontV.customShapes[2].colorHex = '#38BDF8';
      frontV.customShapes[3].colorHex = '#082F49';
      frontV.customShapes[3].borderColorHex = '#7DD3FC';
      frontV.customShapes[7].colorHex = '#0284C7';
      frontV.customShapes[8].colorHex = '#E0F2FE';
      frontV.customShapes[8].borderColorHex = '#BAE6FD';
    }
    if (frontV.customLabels.isNotEmpty) {
      frontV.customLabels[0].label = badgeText;
      frontV.customLabels[0].colorHex = '#E0F2FE';
    }

    final backV = IdCardLayoutModel.defaultBackVertical()
      ..headerBannerColorHex = '#0C4A6E'
      ..accentBarColorHex = '#0284C7'
      ..qrCode.colorHex = '#0C4A6E'
      ..customShapes[0].colorHex = '#075985'
      ..customShapes[1].colorHex = '#0284C7'
      ..customShapes[3].colorHex = '#0284C7';

    final backH = IdCardLayoutModel.defaultBackHorizontal()
      ..headerBannerColorHex = '#0C4A6E'
      ..accentBarColorHex = '#0284C7'
      ..qrCode.colorHex = '#0C4A6E'
      ..customShapes[0].colorHex = '#0284C7';

    return IdCardTemplateModel(
      id: id,
      name: name,
      category: 'visitor_pass',
      customCategoryLabel: customCategoryLabel,
      activeOrientation: 'horizontal',
      paperSize: 'A4',
      verticalFront: frontV,
      verticalBack: backV,
      horizontalFront: frontH,
      horizontalBack: backH,
    );
  }

  /// Daftar 6 Template Vektor Modern Profesional siap pakai untuk Galeri & Inisialisasi Sekolah
  static List<IdCardTemplateModel> builtInProfessionalPresets() {
    return [
      IdCardTemplateModel.defaultTemplate(
        id: 'preset_exec_navy_student',
        name: 'Neo-Indigo Bento Student ID',
      ),
      IdCardTemplateModel.defaultExamTemplate(
        id: 'preset_emerald_exam_card',
        name: 'Emerald Split-Panel Exam Pass',
      ),
      IdCardTemplateModel.defaultEventOrLibraryTemplate(
        id: 'preset_indigo_smart_library',
        name: 'Royal Violet Bento Library Card',
        category: 'library_card',
      ),
      IdCardTemplateModel.defaultEventOrLibraryTemplate(
        id: 'preset_slate_gold_staff',
        name: 'Obsidian & Gold Educator ID',
        category: 'staff_id',
      ),
      IdCardTemplateModel.defaultEventOrLibraryTemplate(
        id: 'preset_crimson_prestige_event',
        name: 'Crimson VIP Committee Lanyard',
        category: 'event_card',
      ),
      IdCardTemplateModel.defaultEventOrLibraryTemplate(
        id: 'preset_cyan_modern_visitor',
        name: 'Nordic Cyan Gate & Visitor Pass',
        category: 'visitor_pass',
      ),
    ];
  }
}
