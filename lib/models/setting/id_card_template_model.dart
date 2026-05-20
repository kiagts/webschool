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

  String textAlign;
  String label;
  bool isVisible;
  bool isBold;
  bool isItalic;

  int zIndex;
  String imageUrl;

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
    this.textAlign = 'left',
    this.label = '',
    this.isVisible = true,
    this.isBold = true,
    this.isItalic = false,
    this.zIndex = 1,
    this.imageUrl = '',
  });

  factory IdCardElement.fromMap(Map<String, dynamic>? map) {
    if (map == null) return IdCardElement();
    return IdCardElement(
      x: (map['x'] ?? 0).toDouble(),
      y: (map['y'] ?? 0).toDouble(),
      w: (map['w'] ?? 100).toDouble(),
      h: (map['h'] ?? 50).toDouble(),
      fontSize: (map['fontSize'] ?? 10).toDouble(),
      rotation: (map['rotation'] ?? 0).toDouble(),
      borderRadius: (map['borderRadius'] ?? 0).toDouble(),
      borderWidth: (map['borderWidth'] ?? 0).toDouble(),
      borderColorHex: map['borderColorHex'] ?? '#000000',
      colorHex: map['colorHex'] ?? '#000000',
      textAlign: map['textAlign'] ?? 'left',
      label: map['label'] ?? '',
      isVisible: map['isVisible'] ?? true,
      isBold: map['isBold'] ?? true,
      isItalic: map['isItalic'] ?? false,
      zIndex: map['zIndex'] ?? 1,
      imageUrl: map['imageUrl'] ?? '',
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
    'textAlign': textAlign,
    'label': label,
    'isVisible': isVisible,
    'isBold': isBold,
    'isItalic': isItalic,
    'zIndex': zIndex,
    'imageUrl': imageUrl,
  };
}

class IdCardLayoutModel {
  String backgroundUrl;
  IdCardElement photo;
  IdCardElement qrCode;
  IdCardElement name;
  IdCardElement nisn;
  IdCardElement className;
  IdCardElement schoolLogo;
  IdCardElement schoolName;
  List<IdCardElement> customLabels;
  List<IdCardElement> customImages;

  IdCardLayoutModel({
    required this.backgroundUrl,
    required this.photo,
    required this.qrCode,
    required this.name,
    required this.nisn,
    required this.className,
    required this.schoolLogo,
    required this.schoolName,
    this.customLabels = const [],
    this.customImages = const [],
  });

  factory IdCardLayoutModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return IdCardLayoutModel.defaultFrontVertical();
    return IdCardLayoutModel(
      backgroundUrl: map['backgroundUrl'] ?? '',
      photo: IdCardElement.fromMap(map['photo']),
      qrCode: IdCardElement.fromMap(map['qrCode']),
      name: IdCardElement.fromMap(map['name']),
      nisn: IdCardElement.fromMap(map['nisn']),
      className: IdCardElement.fromMap(map['className']),
      schoolLogo: IdCardElement.fromMap(map['schoolLogo']),
      schoolName: IdCardElement.fromMap(map['schoolName']),
      customLabels: map['customLabels'] != null ? List<IdCardElement>.from((map['customLabels'] as List).map((x) => IdCardElement.fromMap(x))) : [],
      customImages: map['customImages'] != null ? List<IdCardElement>.from((map['customImages'] as List).map((x) => IdCardElement.fromMap(x))) : [],
    );
  }

  Map<String, dynamic> toMap() => {
    'backgroundUrl': backgroundUrl,
    'photo': photo.toMap(),
    'qrCode': qrCode.toMap(),
    'name': name.toMap(),
    'nisn': nisn.toMap(),
    'className': className.toMap(),
    'schoolLogo': schoolLogo.toMap(),
    'schoolName': schoolName.toMap(),
    'customLabels': customLabels.map((x) => x.toMap()).toList(),
    'customImages': customImages.map((x) => x.toMap()).toList(),
  };

  factory IdCardLayoutModel.defaultFrontVertical() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      schoolLogo: IdCardElement(x: 64, y: 15, w: 25, h: 25, zIndex: 1),
      schoolName: IdCardElement(x: 10, y: 45, w: 133, fontSize: 8, colorHex: '#1A1C28', textAlign: 'center', zIndex: 1),
      photo: IdCardElement(x: 54, y: 65, w: 45, h: 60, borderRadius: 8, borderWidth: 1.5, borderColorHex: '#D32F2F', zIndex: 1),
      name: IdCardElement(x: 10, y: 135, w: 133, fontSize: 10, colorHex: '#D32F2F', textAlign: 'center', isBold: true, zIndex: 1),
      nisn: IdCardElement(x: 35, y: 150, w: 100, fontSize: 7, colorHex: '#555555', textAlign: 'left', isBold: false, zIndex: 1),
      className: IdCardElement(x: 35, y: 160, w: 100, fontSize: 7, colorHex: '#555555', textAlign: 'left', isBold: false, zIndex: 1),
      qrCode: IdCardElement(x: 56, y: 180, w: 40, h: 40, zIndex: 1),
      customLabels: [
        IdCardElement(x: 10, y: 150, w: 25, fontSize: 7, colorHex: '#555555', textAlign: 'left', label: 'ID:', isBold: true, zIndex: 1),
        IdCardElement(x: 10, y: 160, w: 25, fontSize: 7, colorHex: '#555555', textAlign: 'left', label: 'KLS:', isBold: true, zIndex: 1),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultBackVertical() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      schoolLogo: IdCardElement(isVisible: false),
      schoolName: IdCardElement(isVisible: false),
      photo: IdCardElement(isVisible: false),
      name: IdCardElement(isVisible: false),
      nisn: IdCardElement(isVisible: false),
      className: IdCardElement(isVisible: false),
      qrCode: IdCardElement(x: 56, y: 180, w: 40, h: 40, zIndex: 1),
      customLabels: [
        IdCardElement(x: 10, y: 20, w: 133, fontSize: 8, colorHex: '#000000', textAlign: 'center', label: 'KETENTUAN KARTU\n\n1. Kartu ini milik sekolah.\n2. Wajib dibawa setiap hari.\n3. Hilang wajib lapor.', isBold: false, isItalic: true, zIndex: 1),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultFrontHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      schoolLogo: IdCardElement(x: 15, y: 15, w: 25, h: 25, zIndex: 1),
      schoolName: IdCardElement(x: 50, y: 20, w: 180, fontSize: 10, colorHex: '#1A1C28', textAlign: 'left', zIndex: 1),
      photo: IdCardElement(x: 15, y: 55, w: 55, h: 75, borderRadius: 8, borderWidth: 1.5, borderColorHex: '#D32F2F', zIndex: 1),
      name: IdCardElement(x: 85, y: 60, w: 140, fontSize: 12, colorHex: '#D32F2F', textAlign: 'left', isBold: true, zIndex: 1),
      nisn: IdCardElement(x: 120, y: 80, w: 100, fontSize: 8, colorHex: '#555555', textAlign: 'left', isBold: false, zIndex: 1),
      className: IdCardElement(x: 120, y: 95, w: 100, fontSize: 8, colorHex: '#555555', textAlign: 'left', isBold: false, zIndex: 1),
      qrCode: IdCardElement(x: 180, y: 90, w: 45, h: 45, zIndex: 1),
      customLabels: [
        IdCardElement(x: 85, y: 80, w: 30, fontSize: 8, colorHex: '#555555', textAlign: 'left', label: 'ID:', isBold: true, zIndex: 1),
        IdCardElement(x: 85, y: 95, w: 30, fontSize: 8, colorHex: '#555555', textAlign: 'left', label: 'KLS:', isBold: true, zIndex: 1),
      ],
      customImages: [],
    );
  }

  factory IdCardLayoutModel.defaultBackHorizontal() {
    return IdCardLayoutModel(
      backgroundUrl: '',
      schoolLogo: IdCardElement(isVisible: false),
      schoolName: IdCardElement(isVisible: false),
      photo: IdCardElement(isVisible: false),
      name: IdCardElement(isVisible: false),
      nisn: IdCardElement(isVisible: false),
      className: IdCardElement(isVisible: false),
      qrCode: IdCardElement(x: 180, y: 90, w: 45, h: 45, zIndex: 1),
      customLabels: [
        IdCardElement(x: 15, y: 20, w: 150, fontSize: 8, colorHex: '#000000', textAlign: 'left', label: 'KETENTUAN KARTU\n1. Kartu ini milik sekolah.\n2. Wajib dibawa setiap hari.\n3. Hilang wajib lapor.', isBold: false, isItalic: true, zIndex: 1),
      ],
      customImages: [],
    );
  }
}

class IdCardTemplateModel {
  String activeOrientation;
  String paperSize; // Ditambahkan untuk menyimpan ukuran kertas
  IdCardLayoutModel verticalFront;
  IdCardLayoutModel verticalBack;
  IdCardLayoutModel horizontalFront;
  IdCardLayoutModel horizontalBack;

  IdCardTemplateModel({
    required this.activeOrientation,
    this.paperSize = 'A4', // Default A4
    required this.verticalFront,
    required this.verticalBack,
    required this.horizontalFront,
    required this.horizontalBack,
  });

  factory IdCardTemplateModel.fromMap(Map<String, dynamic> map) {
    bool isLegacy = !map.containsKey('verticalFront');

    if (isLegacy) {
      String oldOri = map['activeOrientation'] ?? map['orientation'] ?? 'vertical';
      IdCardLayoutModel oldVertFront = map.containsKey('verticalLayout') ? IdCardLayoutModel.fromMap(map['verticalLayout']) : IdCardLayoutModel.fromMap(map);
      IdCardLayoutModel oldHorzFront = map.containsKey('horizontalLayout') ? IdCardLayoutModel.fromMap(map['horizontalLayout']) : IdCardLayoutModel.fromMap(map);

      return IdCardTemplateModel(
        activeOrientation: oldOri,
        paperSize: 'A4', // Fallback
        verticalFront: oldVertFront,
        verticalBack: IdCardLayoutModel.defaultBackVertical(),
        horizontalFront: oldHorzFront,
        horizontalBack: IdCardLayoutModel.defaultBackHorizontal(),
      );
    }

    return IdCardTemplateModel(
      activeOrientation: map['activeOrientation'] ?? 'vertical',
      paperSize: map['paperSize'] ?? 'A4',
      verticalFront: IdCardLayoutModel.fromMap(map['verticalFront']),
      verticalBack: IdCardLayoutModel.fromMap(map['verticalBack']),
      horizontalFront: IdCardLayoutModel.fromMap(map['horizontalFront']),
      horizontalBack: IdCardLayoutModel.fromMap(map['horizontalBack']),
    );
  }

  Map<String, dynamic> toMap() => {
    'activeOrientation': activeOrientation,
    'paperSize': paperSize,
    'verticalFront': verticalFront.toMap(),
    'verticalBack': verticalBack.toMap(),
    'horizontalFront': horizontalFront.toMap(),
    'horizontalBack': horizontalBack.toMap(),
  };

  factory IdCardTemplateModel.defaultTemplate() {
    return IdCardTemplateModel(
      activeOrientation: 'vertical',
      paperSize: 'A4',
      verticalFront: IdCardLayoutModel.defaultFrontVertical(),
      verticalBack: IdCardLayoutModel.defaultBackVertical(),
      horizontalFront: IdCardLayoutModel.defaultFrontHorizontal(),
      horizontalBack: IdCardLayoutModel.defaultBackHorizontal(),
    );
  }
}
