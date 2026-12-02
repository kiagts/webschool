import 'package:cloud_firestore/cloud_firestore.dart';

/// Helper Standar Tahun Ajaran & Semester Penerimaan Barang SARPRAS
/// Format Indonesia:
/// - Semester 1 (Ganjil): Juli - Desember -> Tahun Ajaran YYYY/(YYYY+1)
/// - Semester 2 (Genap) : Januari - Juni  -> Tahun Ajaran (YYYY-1)/YYYY
class FacilitySemesterHelper {
  static String academicYearFromDate(DateTime dt) {
    if (dt.month >= 7) {
      return '${dt.year}/${dt.year + 1}';
    }
    return '${dt.year - 1}/${dt.year}';
  }

  static int semesterFromDate(DateTime dt) {
    return dt.month >= 7 ? 1 : 2;
  }

  static String currentAcademicYear() => academicYearFromDate(DateTime.now());
  static int currentSemester() => semesterFromDate(DateTime.now());

  static String normalizeAcademicYear(String raw, {int? fallbackYear}) {
    final clean = raw.trim().replaceAll(' ', '');
    final reg = RegExp(r'^(\d{4})[/-](\d{4})$');
    final match = reg.firstMatch(clean);
    if (match != null) {
      return '${match.group(1)}/${match.group(2)}';
    }
    final singleYear = int.tryParse(clean);
    if (singleYear != null && singleYear >= 1990 && singleYear <= 2100) {
      return '$singleYear/${singleYear + 1}';
    }
    final y = fallbackYear ?? DateTime.now().year;
    return '$y/${y + 1}';
  }

  static int normalizeSemester(dynamic raw, {DateTime? fallbackDate}) {
    if (raw is num) {
      final v = raw.toInt();
      if (v == 1 || v == 2) return v;
    }
    final s = (raw ?? '').toString().trim().toLowerCase();
    if (s == '2' || s.contains('genap') || s.contains('even') || s == 's2') {
      return 2;
    }
    if (s == '1' || s.contains('ganjil') || s.contains('gasal') || s.contains('odd') || s == 's1') {
      return 1;
    }
    if (fallbackDate != null) return semesterFromDate(fallbackDate);
    return 1;
  }

  static String buildSemesterKey(String academicYear, int semester) {
    final ay = normalizeAcademicYear(academicYear);
    final sem = semester == 2 ? 2 : 1;
    return '$ay-S$sem';
  }

  static ({String academicYear, int semester}) parseSemesterKey(String key) {
    final clean = key.trim();
    final idx = clean.lastIndexOf('-S');
    if (idx > 0 && idx + 2 < clean.length) {
      final ay = normalizeAcademicYear(clean.substring(0, idx));
      final sem = int.tryParse(clean.substring(idx + 2)) == 2 ? 2 : 1;
      return (academicYear: ay, semester: sem);
    }
    return (academicYear: currentAcademicYear(), semester: currentSemester());
  }

  static String semesterName(int semester, {bool shortLabel = false}) {
    if (semester == 2) {
      return shortLabel ? 'Genap (S2)' : 'Semester 2 (Genap)';
    }
    return shortLabel ? 'Ganjil (S1)' : 'Semester 1 (Ganjil)';
  }

  static String formatSemesterLabel(
    String academicYear,
    int semester, {
    bool shortLabel = false,
  }) {
    final ay = normalizeAcademicYear(academicYear);
    return shortLabel ? '$ay • ${semesterName(semester, shortLabel: true)}' : '$ay • ${semesterName(semester)}';
  }

  static String formatSemesterKeyLabel(String key, {bool shortLabel = false}) {
    if (key.trim().isEmpty || key == 'all') return 'Semua Semester';
    final parsed = parseSemesterKey(key);
    return formatSemesterLabel(
      parsed.academicYear,
      parsed.semester,
      shortLabel: shortLabel,
    );
  }

  static List<String> generateAcademicYearOptions({
    int pastYears = 6,
    int futureYears = 1,
    Iterable<String> extraYears = const [],
  }) {
    final nowYear = DateTime.now().year;
    final Set<String> set = {};
    for (int y = nowYear + futureYears; y >= nowYear - pastYears; y--) {
      set.add('$y/${y + 1}');
    }
    for (final ex in extraYears) {
      if (ex.trim().isNotEmpty) {
        set.add(normalizeAcademicYear(ex));
      }
    }
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  static const List<String> standardUnits = [
    'Unit',
    'Buah',
    'Set',
    'Paket',
    'Pcs',
    'Pasang',
    'Lembar',
    'Eksemplar',
    'Meter',
    'Roll',
  ];
}

/// Kategori / Jenis Barang Sarana & Prasarana (misal: Elektronik, Mebelair, Lab, Olahraga)
class FacilityCategoryModel {
  final String id;
  final String code;
  final String name;
  final String description;
  final String colorHex;
  final int createdAtMs;
  final int updatedAtMs;

  const FacilityCategoryModel({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.colorHex = '#5B8DEF',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  factory FacilityCategoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityCategoryModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      code: (data['code'] ?? 'GEN').toString().toUpperCase(),
      name: (data['name'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      colorHex: (data['color_hex'] ?? '#5B8DEF').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? 0,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'code': code.trim().toUpperCase(),
      'name': name.trim(),
      'description': description.trim(),
      'color_hex': colorHex,
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
    };
  }
}

/// Sumber Dana Dinamis untuk Aset SARPRAS (Dana BOS, APBD, APBN, Komite, Hibah, maupun kustom sekolah)
class FacilityFundingSourceModel {
  final String id;
  final String code;
  final String name;
  final String description;
  final bool isDefault;
  final int createdAtMs;
  final int updatedAtMs;

  const FacilityFundingSourceModel({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.isDefault = false,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  factory FacilityFundingSourceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawId = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id;
    return FacilityFundingSourceModel(
      id: rawId,
      code: (data['code'] ?? rawId).toString().trim().toLowerCase(),
      name: (data['name'] ?? '').toString().trim(),
      description: (data['description'] ?? '').toString().trim(),
      isDefault: data['is_default'] == true,
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? 0,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'code': code.trim().toLowerCase(),
      'name': name.trim(),
      'description': description.trim(),
      'is_default': isDefault,
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
    };
  }
}

/// Master Ruangan / Gedung & Penanggung Jawab Ruangan (Terintegrasi dengan KIR & Lokasi Inventaris)
class FacilityRoomModel {
  final String id;
  final String code;
  final String name;
  final String buildingName;
  final String roomType; // 'classroom' | 'lab' | 'office' | 'library' | 'warehouse' | 'other'
  final String picUserId;
  final String picName;
  final String picNip;
  final int capacity;
  final String condition; // 'good' | 'minor_damage' | 'heavy_damage'
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;

  const FacilityRoomModel({
    required this.id,
    required this.code,
    required this.name,
    this.buildingName = '',
    this.roomType = 'classroom',
    this.picUserId = '',
    this.picName = '',
    this.picNip = '',
    this.capacity = 0,
    this.condition = 'good',
    this.notes = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  factory FacilityRoomModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityRoomModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityRoomModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    return FacilityRoomModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId,
      code: (data['code'] ?? 'R-GEN').toString().trim().toUpperCase(),
      name: (data['name'] ?? '').toString().trim(),
      buildingName: (data['building_name'] ?? '').toString().trim(),
      roomType: (data['room_type'] ?? 'classroom').toString(),
      picUserId: (data['pic_user_id'] ?? '').toString(),
      picName: (data['pic_name'] ?? '').toString().trim(),
      picNip: (data['pic_nip'] ?? '').toString().trim(),
      capacity: (data['capacity'] as num?)?.toInt() ?? 0,
      condition: (data['condition'] ?? 'good').toString(),
      notes: (data['notes'] ?? '').toString().trim(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? 0,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'code': code.trim().toUpperCase(),
      'name': name.trim(),
      'building_name': buildingName.trim(),
      'room_type': roomType,
      'pic_user_id': picUserId,
      'pic_name': picName.trim(),
      'pic_nip': picNip.trim(),
      'capacity': capacity,
      'condition': condition,
      'notes': notes.trim(),
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
    };
  }
}

List<String> _parseStringList(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e?.toString().trim() ?? '').where((s) => s.isNotEmpty).toList();
  }
  return const [];
}

/// Data Induk Barang / Aset Sekolah Standar SARPRAS / KIB dengan Semester Penerimaan, Kode Barang, Foto Produk, & Stok Per-Unit
class FacilityAssetModel {
  final String id;

  /// Kode Inventaris unik sekaligus data QR Code (misal: INV-MBL-2026-0001)
  final String assetCode;

  /// Kode Barang standar KIB/BMD atau kode katalog internal sekolah (misal: 02.06.02.01.01 atau BRG-ELK-01)
  final String itemCode;

  final String nup;
  final String name;
  final String brandModel;
  final String serialNumber;
  final String categoryId;
  final String categoryName;
  final String locationName;
  final String fundingSource; // kode sumber dana buatan pengguna (opsional)
  final int acquisitionYear;
  final double acquisitionPrice;

  /// Atribut Penerimaan Barang per Semester (Tahun Ajaran + Semester Ganjil/Genap + BAST + Vendor + Satuan)
  final String academicYear; // misal: '2026/2027'
  final int acquisitionSemester; // 1 = Semester 1 (Ganjil), 2 = Semester 2 (Genap)
  final int receivedAtMs;
  final String unit; // 'Unit' | 'Buah' | 'Set' | 'Paket' | dll
  final String supplierName;
  final String bastNumber;
  final String lastReceiptCode;

  /// Foto utama produk/barang & galeri foto dokumentasi aset (maks. 5 foto)
  final String imageUrl;
  final List<String> imageUrls;

  /// Total unit barang aktif pada kode inventaris ini (misal: 40 kursi)
  final int quantity;

  /// Rincian jumlah unit real-world (tidak lagi biner 1 barang = semua dipinjam/rusak)
  final int borrowedQty;
  final int damagedMinorQty;
  final int damagedHeavyQty;
  final int lostQty;
  final int maintenanceQty;
  final int disposedQty;

  /// Kondisi dominan: 'good' | 'minor_damage' | 'heavy_damage' | 'lost'
  final String condition;

  /// Status ketersediaan: 'available' | 'borrowed' | 'maintenance' | 'disposed'
  final String status;

  final String currentLoanId;
  final String currentBorrowerName;
  final String notes;
  final String createdById;
  final String createdByName;
  final int createdAtMs;
  final int updatedAtMs;

  const FacilityAssetModel({
    required this.id,
    required this.assetCode,
    this.itemCode = '',
    this.nup = '',
    required this.name,
    this.brandModel = '',
    this.serialNumber = '',
    required this.categoryId,
    required this.categoryName,
    required this.locationName,
    this.fundingSource = '',
    required this.acquisitionYear,
    this.acquisitionPrice = 0,
    this.academicYear = '',
    this.acquisitionSemester = 1,
    this.receivedAtMs = 0,
    this.unit = 'Unit',
    this.supplierName = '',
    this.bastNumber = '',
    this.lastReceiptCode = '',
    this.imageUrl = '',
    this.imageUrls = const [],
    this.quantity = 1,
    this.borrowedQty = 0,
    this.damagedMinorQty = 0,
    this.damagedHeavyQty = 0,
    this.lostQty = 0,
    this.maintenanceQty = 0,
    this.disposedQty = 0,
    this.condition = 'good',
    this.status = 'available',
    this.currentLoanId = '',
    this.currentBorrowerName = '',
    this.notes = '',
    this.createdById = '',
    this.createdByName = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  /// Tahun ajaran efektif (fallback cerdas untuk data inventaris lama)
  String get effectiveAcademicYear {
    if (academicYear.trim().isNotEmpty) {
      return FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
        fallbackYear: acquisitionYear,
      );
    }
    final refMs = receivedAtMs > 0 ? receivedAtMs : createdAtMs;
    if (refMs > 0) {
      final dt = DateTime.fromMillisecondsSinceEpoch(refMs);
      if (dt.year == acquisitionYear || (dt.year - acquisitionYear).abs() <= 1) {
        return FacilitySemesterHelper.academicYearFromDate(dt);
      }
    }
    return '$acquisitionYear/${acquisitionYear + 1}';
  }

  /// Semester penerimaan efektif (1 = Ganjil, 2 = Genap)
  int get effectiveSemester {
    if (acquisitionSemester == 1 || acquisitionSemester == 2) {
      return acquisitionSemester;
    }
    final refMs = receivedAtMs > 0 ? receivedAtMs : createdAtMs;
    if (refMs > 0) {
      return FacilitySemesterHelper.semesterFromDate(
        DateTime.fromMillisecondsSinceEpoch(refMs),
      );
    }
    return 1;
  }

  /// Key standar filter semester: misal '2026/2027-S1'
  String get semesterKey => FacilitySemesterHelper.buildSemesterKey(
    effectiveAcademicYear,
    effectiveSemester,
  );

  /// Label semester lengkap: '2026/2027 • Semester 1 (Ganjil)'
  String get semesterLabel => FacilitySemesterHelper.formatSemesterLabel(
    effectiveAcademicYear,
    effectiveSemester,
  );

  /// Label semester ringkas: '2026/2027 • Ganjil (S1)'
  String get semesterShortLabel => FacilitySemesterHelper.formatSemesterLabel(
    effectiveAcademicYear,
    effectiveSemester,
    shortLabel: true,
  );

  /// Satuan barang bersih
  String get effectiveUnit => unit.trim().isNotEmpty ? unit.trim() : 'Unit';

  /// Semua URL foto unik milik barang ini (foto utama selalu berada di indeks 0)
  List<String> get allImageUrls {
    final List<String> merged = [];
    if (imageUrl.trim().isNotEmpty) merged.add(imageUrl.trim());
    for (final u in imageUrls) {
      final clean = u.trim();
      if (clean.isNotEmpty && !merged.contains(clean)) {
        merged.add(clean);
      }
    }
    return merged;
  }

  /// URL thumbnail utama untuk tampilan kartu / tabel
  String get primaryImageUrl => allImageUrls.isNotEmpty ? allImageUrls.first : '';

  /// Jumlah unit dalam kondisi baik (tidak rusak ringan/berat, tidak hilang, dan tidak sedang perbaikan)
  int get goodQty {
    if (status == 'disposed') return 0;
    return (quantity - damagedMinorQty - damagedHeavyQty - lostQty - maintenanceQty).clamp(0, quantity);
  }

  /// Jumlah unit yang benar-benar tersedia di tempat & siap dipinjam
  int get availableQty {
    if (status == 'disposed') return 0;
    return (quantity - borrowedQty - damagedMinorQty - damagedHeavyQty - lostQty - maintenanceQty).clamp(0, quantity);
  }

  /// Total unit bermasalah (rusak ringan + rusak berat + hilang)
  int get totalDamagedOrLostQty => (damagedMinorQty + damagedHeavyQty + lostQty).clamp(0, quantity);

  factory FacilityAssetModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityAssetModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityAssetModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final int qty = ((data['quantity'] as num?)?.toInt() ?? 1).clamp(1, 999999);
    final String cond = (data['condition'] ?? 'good').toString();
    final String st = (data['status'] ?? 'available').toString();
    final int acqYear = (data['acquisition_year'] as num?)?.toInt() ?? DateTime.now().year;
    final int cAt = (data['created_at_ms'] as num?)?.toInt() ?? 0;
    final int rAt = (data['received_at_ms'] as num?)?.toInt() ?? cAt;

    // Backward-compatible fallback untuk data lama yang belum menyimpan field *_qty
    final int bQty = data.containsKey('borrowed_qty') ? ((data['borrowed_qty'] as num?)?.toInt() ?? 0) : (st == 'borrowed' ? qty : 0);
    final int minorQty = data.containsKey('damaged_minor_qty') ? ((data['damaged_minor_qty'] as num?)?.toInt() ?? 0) : (cond == 'minor_damage' ? qty : 0);
    final int heavyQty = data.containsKey('damaged_heavy_qty') ? ((data['damaged_heavy_qty'] as num?)?.toInt() ?? 0) : (cond == 'heavy_damage' ? qty : 0);
    final int lQty = data.containsKey('lost_qty') ? ((data['lost_qty'] as num?)?.toInt() ?? 0) : (cond == 'lost' ? qty : 0);
    final int mQty = data.containsKey('maintenance_qty') ? ((data['maintenance_qty'] as num?)?.toInt() ?? 0) : (st == 'maintenance' ? qty : 0);
    final int dispQty = (data['disposed_qty'] as num?)?.toInt() ?? (st == 'disposed' ? qty : 0);

    final String rawAy = (data['academic_year'] ?? '').toString().trim();
    final DateTime? refDate = rAt > 0 ? DateTime.fromMillisecondsSinceEpoch(rAt) : null;
    final String resolvedAy = rawAy.isNotEmpty
        ? FacilitySemesterHelper.normalizeAcademicYear(
            rawAy,
            fallbackYear: acqYear,
          )
        : (refDate != null && (refDate.year - acqYear).abs() <= 1 ? FacilitySemesterHelper.academicYearFromDate(refDate) : '$acqYear/${acqYear + 1}');
    final int resolvedSem = data.containsKey('acquisition_semester')
        ? FacilitySemesterHelper.normalizeSemester(
            data['acquisition_semester'],
            fallbackDate: refDate,
          )
        : (refDate != null ? FacilitySemesterHelper.semesterFromDate(refDate) : 1);

    final List<String> parsedGallery = _parseStringList(data['image_urls']);
    final String rawPrimary = (data['image_url'] ?? '').toString().trim();
    final String resolvedPrimary = rawPrimary.isNotEmpty ? rawPrimary : (parsedGallery.isNotEmpty ? parsedGallery.first : '');
    final String rawUnit = (data['unit'] ?? '').toString().trim();

    return FacilityAssetModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId,
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      nup: (data['nup'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      brandModel: (data['brand_model'] ?? '').toString(),
      serialNumber: (data['serial_number'] ?? '').toString(),
      categoryId: (data['category_id'] ?? '').toString(),
      categoryName: (data['category_name'] ?? '').toString(),
      locationName: (data['location_name'] ?? '').toString(),
      fundingSource: (data['funding_source'] ?? '').toString(),
      acquisitionYear: acqYear,
      acquisitionPrice: (data['acquisition_price'] as num?)?.toDouble() ?? 0.0,
      academicYear: resolvedAy,
      acquisitionSemester: resolvedSem,
      receivedAtMs: rAt,
      unit: rawUnit.isNotEmpty ? rawUnit : 'Unit',
      supplierName: (data['supplier_name'] ?? '').toString(),
      bastNumber: (data['bast_number'] ?? '').toString(),
      lastReceiptCode: (data['last_receipt_code'] ?? '').toString(),
      imageUrl: resolvedPrimary,
      imageUrls: parsedGallery,
      quantity: qty,
      borrowedQty: bQty.clamp(0, qty),
      damagedMinorQty: minorQty.clamp(0, qty),
      damagedHeavyQty: heavyQty.clamp(0, qty),
      lostQty: lQty.clamp(0, qty),
      maintenanceQty: mQty.clamp(0, qty),
      disposedQty: dispQty < 0 ? 0 : dispQty,
      condition: cond,
      status: st,
      currentLoanId: (data['current_loan_id'] ?? '').toString(),
      currentBorrowerName: (data['current_borrower_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      createdById: (data['created_by_id'] ?? '').toString(),
      createdByName: (data['created_by_name'] ?? '').toString(),
      createdAtMs: cAt,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    final allImgs = allImageUrls;
    return {
      'id': id,
      'asset_code': assetCode.trim().toUpperCase(),
      'item_code': itemCode.trim().toUpperCase(),
      'nup': nup.trim(),
      'name': name.trim(),
      'brand_model': brandModel.trim(),
      'serial_number': serialNumber.trim(),
      'category_id': categoryId,
      'category_name': categoryName.trim(),
      'location_name': locationName.trim(),
      'funding_source': fundingSource,
      'acquisition_year': acquisitionYear,
      'acquisition_price': acquisitionPrice,
      'academic_year': effectiveAcademicYear,
      'acquisition_semester': effectiveSemester,
      'semester_key': semesterKey,
      'received_at_ms': receivedAtMs > 0 ? receivedAtMs : createdAtMs,
      'unit': effectiveUnit,
      'supplier_name': supplierName.trim(),
      'bast_number': bastNumber.trim(),
      'last_receipt_code': lastReceiptCode.trim().toUpperCase(),
      'image_url': allImgs.isNotEmpty ? allImgs.first : '',
      'image_urls': allImgs,
      'quantity': quantity,
      'borrowed_qty': borrowedQty,
      'damaged_minor_qty': damagedMinorQty,
      'damaged_heavy_qty': damagedHeavyQty,
      'lost_qty': lostQty,
      'maintenance_qty': maintenanceQty,
      'disposed_qty': disposedQty,
      'condition': condition,
      'status': status,
      'current_loan_id': currentLoanId,
      'current_borrower_name': currentBorrowerName,
      'notes': notes.trim(),
      'created_by_id': createdById,
      'created_by_name': createdByName,
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
    };
  }

  FacilityAssetModel copyWith({
    String? id,
    String? assetCode,
    String? itemCode,
    String? nup,
    String? name,
    String? brandModel,
    String? serialNumber,
    String? categoryId,
    String? categoryName,
    String? locationName,
    String? fundingSource,
    int? acquisitionYear,
    double? acquisitionPrice,
    String? academicYear,
    int? acquisitionSemester,
    int? receivedAtMs,
    String? unit,
    String? supplierName,
    String? bastNumber,
    String? lastReceiptCode,
    String? imageUrl,
    List<String>? imageUrls,
    int? quantity,
    int? borrowedQty,
    int? damagedMinorQty,
    int? damagedHeavyQty,
    int? lostQty,
    int? maintenanceQty,
    int? disposedQty,
    String? condition,
    String? status,
    String? currentLoanId,
    String? currentBorrowerName,
    String? notes,
    String? createdById,
    String? createdByName,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return FacilityAssetModel(
      id: id ?? this.id,
      assetCode: assetCode ?? this.assetCode,
      itemCode: itemCode ?? this.itemCode,
      nup: nup ?? this.nup,
      name: name ?? this.name,
      brandModel: brandModel ?? this.brandModel,
      serialNumber: serialNumber ?? this.serialNumber,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      locationName: locationName ?? this.locationName,
      fundingSource: fundingSource ?? this.fundingSource,
      acquisitionYear: acquisitionYear ?? this.acquisitionYear,
      acquisitionPrice: acquisitionPrice ?? this.acquisitionPrice,
      academicYear: academicYear ?? this.academicYear,
      acquisitionSemester: acquisitionSemester ?? this.acquisitionSemester,
      receivedAtMs: receivedAtMs ?? this.receivedAtMs,
      unit: unit ?? this.unit,
      supplierName: supplierName ?? this.supplierName,
      bastNumber: bastNumber ?? this.bastNumber,
      lastReceiptCode: lastReceiptCode ?? this.lastReceiptCode,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      quantity: quantity ?? this.quantity,
      borrowedQty: borrowedQty ?? this.borrowedQty,
      damagedMinorQty: damagedMinorQty ?? this.damagedMinorQty,
      damagedHeavyQty: damagedHeavyQty ?? this.damagedHeavyQty,
      lostQty: lostQty ?? this.lostQty,
      maintenanceQty: maintenanceQty ?? this.maintenanceQty,
      disposedQty: disposedQty ?? this.disposedQty,
      condition: condition ?? this.condition,
      status: status ?? this.status,
      currentLoanId: currentLoanId ?? this.currentLoanId,
      currentBorrowerName: currentBorrowerName ?? this.currentBorrowerName,
      notes: notes ?? this.notes,
      createdById: createdById ?? this.createdById,
      createdByName: createdByName ?? this.createdByName,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// Buku Penerimaan Barang / Berita Acara Serah Terima (BAST Masuk) per Semester
class FacilityReceiptModel {
  final String id;
  final String receiptCode; // misal: RCV-20261202-0001
  final String bastNumber; // No. BAST / Faktur / Surat Jalan
  final String receiptMode; // 'new_asset' | 'restock' | 'bulk_import'
  final String academicYear; // misal: '2026/2027'
  final int semester; // 1 = Ganjil, 2 = Genap
  final int receivedAtMs;

  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;
  final String brandModel;
  final String categoryId;
  final String categoryName;
  final String locationName;

  final String fundingSource;
  final String supplierName;
  final String supplierContact;

  final int receivedQty;
  final int goodQty;
  final int damagedQty;
  final String unit;
  final double unitPrice;
  final double totalPrice;

  final String receiverName;
  final String notes;
  final List<String> evidenceImageUrls;

  final String createdById;
  final String createdByName;
  final int createdAtMs;
  final bool isReverted;

  const FacilityReceiptModel({
    required this.id,
    required this.receiptCode,
    this.bastNumber = '',
    this.receiptMode = 'new_asset',
    required this.academicYear,
    required this.semester,
    required this.receivedAtMs,
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    this.brandModel = '',
    this.categoryId = '',
    this.categoryName = '',
    this.locationName = '',
    this.fundingSource = '',
    this.supplierName = '',
    this.supplierContact = '',
    this.receivedQty = 1,
    this.goodQty = 1,
    this.damagedQty = 0,
    this.unit = 'Unit',
    this.unitPrice = 0,
    this.totalPrice = 0,
    this.receiverName = '',
    this.notes = '',
    this.evidenceImageUrls = const [],
    this.createdById = '',
    this.createdByName = '',
    this.createdAtMs = 0,
    this.isReverted = false,
  });

  String get semesterKey => FacilitySemesterHelper.buildSemesterKey(academicYear, semester);
  String get semesterLabel => FacilitySemesterHelper.formatSemesterLabel(academicYear, semester);
  String get semesterShortLabel => FacilitySemesterHelper.formatSemesterLabel(
    academicYear,
    semester,
    shortLabel: true,
  );

  factory FacilityReceiptModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityReceiptModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityReceiptModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    final int rMs = (data['received_at_ms'] as num?)?.toInt() ?? ((data['created_at_ms'] as num?)?.toInt() ?? 0);
    final DateTime refDt = rMs > 0 ? DateTime.fromMillisecondsSinceEpoch(rMs) : DateTime.now();
    final String rawAy = (data['academic_year'] ?? '').toString().trim();
    final String resolvedAy = rawAy.isNotEmpty
        ? FacilitySemesterHelper.normalizeAcademicYear(
            rawAy,
            fallbackYear: refDt.year,
          )
        : FacilitySemesterHelper.academicYearFromDate(refDt);
    final int resolvedSem = FacilitySemesterHelper.normalizeSemester(
      data['semester'],
      fallbackDate: refDt,
    );
    final int rQty = ((data['received_qty'] as num?)?.toInt() ?? 1).clamp(
      1,
      999999,
    );
    final int dQty = ((data['damaged_qty'] as num?)?.toInt() ?? 0).clamp(
      0,
      rQty,
    );
    final int gQty = data.containsKey('good_qty') ? ((data['good_qty'] as num?)?.toInt() ?? (rQty - dQty)).clamp(0, rQty) : (rQty - dQty);
    final double uPrice = (data['unit_price'] as num?)?.toDouble() ?? 0.0;
    final double tPrice = data.containsKey('total_price') ? ((data['total_price'] as num?)?.toDouble() ?? (uPrice * rQty)) : (uPrice * rQty);

    return FacilityReceiptModel(
      id: idStr,
      receiptCode: (data['receipt_code'] ?? '').toString().isNotEmpty ? data['receipt_code'].toString() : 'RCV-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      bastNumber: (data['bast_number'] ?? '').toString(),
      receiptMode: (data['receipt_mode'] ?? 'new_asset').toString(),
      academicYear: resolvedAy,
      semester: resolvedSem,
      receivedAtMs: rMs,
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      brandModel: (data['brand_model'] ?? '').toString(),
      categoryId: (data['category_id'] ?? '').toString(),
      categoryName: (data['category_name'] ?? '').toString(),
      locationName: (data['location_name'] ?? '').toString(),
      fundingSource: (data['funding_source'] ?? '').toString(),
      supplierName: (data['supplier_name'] ?? '').toString(),
      supplierContact: (data['supplier_contact'] ?? '').toString(),
      receivedQty: rQty,
      goodQty: gQty,
      damagedQty: dQty,
      unit: (data['unit'] ?? 'Unit').toString().trim().isNotEmpty ? (data['unit'] ?? 'Unit').toString().trim() : 'Unit',
      unitPrice: uPrice,
      totalPrice: tPrice,
      receiverName: (data['receiver_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      evidenceImageUrls: _parseStringList(data['evidence_image_urls']),
      createdById: (data['created_by_id'] ?? '').toString(),
      createdByName: (data['created_by_name'] ?? '').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? rMs,
      isReverted: data['is_reverted'] == true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'receipt_code': receiptCode.trim().toUpperCase(),
      'bast_number': bastNumber.trim(),
      'receipt_mode': receiptMode,
      'academic_year': FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
      ),
      'semester': semester == 2 ? 2 : 1,
      'semester_key': semesterKey,
      'received_at_ms': receivedAtMs,
      'asset_id': assetId,
      'asset_code': assetCode.trim().toUpperCase(),
      'item_code': itemCode.trim().toUpperCase(),
      'asset_name': assetName.trim(),
      'brand_model': brandModel.trim(),
      'category_id': categoryId,
      'category_name': categoryName.trim(),
      'location_name': locationName.trim(),
      'funding_source': fundingSource,
      'supplier_name': supplierName.trim(),
      'supplier_contact': supplierContact.trim(),
      'received_qty': receivedQty,
      'good_qty': goodQty,
      'damaged_qty': damagedQty,
      'unit': unit.trim().isNotEmpty ? unit.trim() : 'Unit',
      'unit_price': unitPrice,
      'total_price': totalPrice,
      'receiver_name': receiverName.trim(),
      'notes': notes.trim(),
      'evidence_image_urls': evidenceImageUrls,
      'created_by_id': createdById,
      'created_by_name': createdByName,
      'created_at_ms': createdAtMs,
      'is_reverted': isReverted,
    };
  }

  FacilityReceiptModel copyWith({bool? isReverted}) {
    return FacilityReceiptModel(
      id: id,
      receiptCode: receiptCode,
      bastNumber: bastNumber,
      receiptMode: receiptMode,
      academicYear: academicYear,
      semester: semester,
      receivedAtMs: receivedAtMs,
      assetId: assetId,
      assetCode: assetCode,
      itemCode: itemCode,
      assetName: assetName,
      brandModel: brandModel,
      categoryId: categoryId,
      categoryName: categoryName,
      locationName: locationName,
      fundingSource: fundingSource,
      supplierName: supplierName,
      supplierContact: supplierContact,
      receivedQty: receivedQty,
      goodQty: goodQty,
      damagedQty: damagedQty,
      unit: unit,
      unitPrice: unitPrice,
      totalPrice: totalPrice,
      receiverName: receiverName,
      notes: notes,
      evidenceImageUrls: evidenceImageUrls,
      createdById: createdById,
      createdByName: createdByName,
      createdAtMs: createdAtMs,
      isReverted: isReverted ?? this.isReverted,
    );
  }
}

/// Catatan Peminjaman & Pengembalian Barang SARPRAS (dengan Multi-Foto Arsip Peminjaman & Pengembalian)
class FacilityLoanModel {
  final String id;
  final String loanCode; // Kode unik QR Peminjaman, misal: LOAN-20261121-0001
  final String returnCode; // Kode unik Pengembalian, misal: RET-20261121-0001
  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;
  final String assetLocation;
  final String assetImageUrl;

  /// Jumlah unit yang dipinjam (misal: 2 dari 40)
  final int borrowedQty;

  /// Rincian kondisi unit saat dikembalikan
  final int returnedGoodQty;
  final int returnedMinorDamageQty;
  final int returnedHeavyDamageQty;
  final int returnedLostQty;

  /// 'user' | 'manual'
  final String borrowerType;
  final String borrowerUserId;
  final String borrowerName;
  final String borrowerRole;
  final String borrowerContact;

  final String purpose;
  final int borrowedAtMs;
  final int dueAtMs;
  final int returnedAtMs;

  /// 'borrowed' | 'returned'
  final String status;
  final String conditionBefore;
  final String conditionAfter;
  final String returnNotes;

  /// Arsip multi-foto bukti transaksi (serah terima keluar & kondisi saat kembali)
  final List<String> borrowImageUrls;
  final List<String> returnImageUrls;

  final String officerId;
  final String officerName;
  final String returnOfficerName;

  const FacilityLoanModel({
    required this.id,
    required this.loanCode,
    this.returnCode = '',
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    this.assetLocation = '',
    this.assetImageUrl = '',
    this.borrowedQty = 1,
    this.returnedGoodQty = 0,
    this.returnedMinorDamageQty = 0,
    this.returnedHeavyDamageQty = 0,
    this.returnedLostQty = 0,
    this.borrowerType = 'user',
    this.borrowerUserId = '',
    required this.borrowerName,
    this.borrowerRole = '',
    this.borrowerContact = '',
    this.purpose = '',
    required this.borrowedAtMs,
    this.dueAtMs = 0,
    this.returnedAtMs = 0,
    this.status = 'borrowed',
    this.conditionBefore = 'good',
    this.conditionAfter = '',
    this.returnNotes = '',
    this.borrowImageUrls = const [],
    this.returnImageUrls = const [],
    this.officerId = '',
    this.officerName = '',
    this.returnOfficerName = '',
  });

  bool get isOverdue => status == 'borrowed' && dueAtMs > 0 && DateTime.now().millisecondsSinceEpoch > dueAtMs;

  factory FacilityLoanModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityLoanModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityLoanModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    return FacilityLoanModel(
      id: idStr,
      loanCode: (data['loan_code'] ?? '').toString().isNotEmpty ? data['loan_code'].toString() : 'LOAN-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      returnCode: (data['return_code'] ?? '').toString(),
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      assetLocation: (data['asset_location'] ?? '').toString(),
      assetImageUrl: (data['asset_image_url'] ?? '').toString(),
      borrowedQty: ((data['borrowed_qty'] as num?)?.toInt() ?? 1).clamp(
        1,
        999999,
      ),
      returnedGoodQty: (data['returned_good_qty'] as num?)?.toInt() ?? 0,
      returnedMinorDamageQty: (data['returned_minor_damage_qty'] as num?)?.toInt() ?? 0,
      returnedHeavyDamageQty: (data['returned_heavy_damage_qty'] as num?)?.toInt() ?? 0,
      returnedLostQty: (data['returned_lost_qty'] as num?)?.toInt() ?? 0,
      borrowerType: (data['borrower_type'] ?? 'user').toString(),
      borrowerUserId: (data['borrower_user_id'] ?? '').toString(),
      borrowerName: (data['borrower_name'] ?? '').toString(),
      borrowerRole: (data['borrower_role'] ?? '').toString(),
      borrowerContact: (data['borrower_contact'] ?? '').toString(),
      purpose: (data['purpose'] ?? '').toString(),
      borrowedAtMs: (data['borrowed_at_ms'] as num?)?.toInt() ?? 0,
      dueAtMs: (data['due_at_ms'] as num?)?.toInt() ?? 0,
      returnedAtMs: (data['returned_at_ms'] as num?)?.toInt() ?? 0,
      status: (data['status'] ?? 'borrowed').toString(),
      conditionBefore: (data['condition_before'] ?? 'good').toString(),
      conditionAfter: (data['condition_after'] ?? '').toString(),
      returnNotes: (data['return_notes'] ?? '').toString(),
      borrowImageUrls: _parseStringList(data['borrow_image_urls']),
      returnImageUrls: _parseStringList(data['return_image_urls']),
      officerId: (data['officer_id'] ?? '').toString(),
      officerName: (data['officer_name'] ?? '').toString(),
      returnOfficerName: (data['return_officer_name'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'loan_code': loanCode.trim().toUpperCase(),
      'return_code': returnCode.trim().toUpperCase(),
      'asset_id': assetId,
      'asset_code': assetCode,
      'item_code': itemCode.trim().toUpperCase(),
      'asset_name': assetName,
      'asset_location': assetLocation,
      'asset_image_url': assetImageUrl,
      'borrowed_qty': borrowedQty,
      'returned_good_qty': returnedGoodQty,
      'returned_minor_damage_qty': returnedMinorDamageQty,
      'returned_heavy_damage_qty': returnedHeavyDamageQty,
      'returned_lost_qty': returnedLostQty,
      'borrower_type': borrowerType,
      'borrower_user_id': borrowerUserId,
      'borrower_name': borrowerName.trim(),
      'borrower_role': borrowerRole.trim(),
      'borrower_contact': borrowerContact.trim(),
      'purpose': purpose.trim(),
      'borrowed_at_ms': borrowedAtMs,
      'due_at_ms': dueAtMs,
      'returned_at_ms': returnedAtMs,
      'status': status,
      'condition_before': conditionBefore,
      'condition_after': conditionAfter,
      'return_notes': returnNotes.trim(),
      'borrow_image_urls': borrowImageUrls,
      'return_image_urls': returnImageUrls,
      'officer_id': officerId,
      'officer_name': officerName,
      'return_officer_name': returnOfficerName,
    };
  }

  FacilityLoanModel copyWith({
    String? returnCode,
    int? returnedGoodQty,
    int? returnedMinorDamageQty,
    int? returnedHeavyDamageQty,
    int? returnedLostQty,
    int? returnedAtMs,
    String? status,
    String? conditionAfter,
    String? returnNotes,
    List<String>? borrowImageUrls,
    List<String>? returnImageUrls,
    String? returnOfficerName,
  }) {
    return FacilityLoanModel(
      id: id,
      loanCode: loanCode,
      returnCode: returnCode ?? this.returnCode,
      assetId: assetId,
      assetCode: assetCode,
      itemCode: itemCode,
      assetName: assetName,
      assetLocation: assetLocation,
      assetImageUrl: assetImageUrl,
      borrowedQty: borrowedQty,
      returnedGoodQty: returnedGoodQty ?? this.returnedGoodQty,
      returnedMinorDamageQty: returnedMinorDamageQty ?? this.returnedMinorDamageQty,
      returnedHeavyDamageQty: returnedHeavyDamageQty ?? this.returnedHeavyDamageQty,
      returnedLostQty: returnedLostQty ?? this.returnedLostQty,
      borrowerType: borrowerType,
      borrowerUserId: borrowerUserId,
      borrowerName: borrowerName,
      borrowerRole: borrowerRole,
      borrowerContact: borrowerContact,
      purpose: purpose,
      borrowedAtMs: borrowedAtMs,
      dueAtMs: dueAtMs,
      returnedAtMs: returnedAtMs ?? this.returnedAtMs,
      status: status ?? this.status,
      conditionBefore: conditionBefore,
      conditionAfter: conditionAfter ?? this.conditionAfter,
      returnNotes: returnNotes ?? this.returnNotes,
      borrowImageUrls: borrowImageUrls ?? this.borrowImageUrls,
      returnImageUrls: returnImageUrls ?? this.returnImageUrls,
      officerId: officerId,
      officerName: officerName,
      returnOfficerName: returnOfficerName ?? this.returnOfficerName,
    );
  }
}

/// Tiket Pemeliharaan / Servis Berkala & Biaya Perbaikan Barang SARPRAS
class FacilityMaintenanceModel {
  final String id;
  final String maintenanceCode; // misal: SRV-20261202-0001
  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;
  final String locationName;

  final String academicYear;
  final int semester;
  final int servicedQty;
  final String sourcePool; // 'damaged' (dari unit rusak) | 'available' (servis rutin unit baik)
  final int takenMinorQty;
  final int takenHeavyQty;
  final int takenGoodQty;

  final String issueDescription;
  final String vendorName;
  final String vendorContact;
  final String fundingSource;
  final double estimatedCost;
  final double actualCost;

  final int startedAtMs;
  final int estimatedDoneAtMs;
  final int completedAtMs;
  final int nextScheduleAtMs;

  /// 'in_progress' | 'completed'
  final String status;

  /// 'good' (berhasil diperbaiki) | 'heavy_damage' (tidak dapat diperbaiki)
  final String resultCondition;
  final String resolutionNotes;

  final List<String> beforeImageUrls;
  final List<String> afterImageUrls;

  final String officerId;
  final String officerName;

  const FacilityMaintenanceModel({
    required this.id,
    required this.maintenanceCode,
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    this.locationName = '',
    required this.academicYear,
    required this.semester,
    this.servicedQty = 1,
    this.sourcePool = 'damaged',
    this.takenMinorQty = 0,
    this.takenHeavyQty = 0,
    this.takenGoodQty = 0,
    this.issueDescription = '',
    this.vendorName = '',
    this.vendorContact = '',
    this.fundingSource = '',
    this.estimatedCost = 0,
    this.actualCost = 0,
    required this.startedAtMs,
    this.estimatedDoneAtMs = 0,
    this.completedAtMs = 0,
    this.nextScheduleAtMs = 0,
    this.status = 'in_progress',
    this.resultCondition = '',
    this.resolutionNotes = '',
    this.beforeImageUrls = const [],
    this.afterImageUrls = const [],
    this.officerId = '',
    this.officerName = '',
  });

  String get semesterKey => FacilitySemesterHelper.buildSemesterKey(academicYear, semester);
  String get semesterShortLabel => FacilitySemesterHelper.formatSemesterLabel(
    academicYear,
    semester,
    shortLabel: true,
  );

  factory FacilityMaintenanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityMaintenanceModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityMaintenanceModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    final int sMs = (data['started_at_ms'] as num?)?.toInt() ?? 0;
    final DateTime refDt = sMs > 0 ? DateTime.fromMillisecondsSinceEpoch(sMs) : DateTime.now();
    final String rawAy = (data['academic_year'] ?? '').toString().trim();
    return FacilityMaintenanceModel(
      id: idStr,
      maintenanceCode: (data['maintenance_code'] ?? '').toString().isNotEmpty ? data['maintenance_code'].toString() : 'SRV-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      locationName: (data['location_name'] ?? '').toString(),
      academicYear: rawAy.isNotEmpty
          ? FacilitySemesterHelper.normalizeAcademicYear(
              rawAy,
              fallbackYear: refDt.year,
            )
          : FacilitySemesterHelper.academicYearFromDate(refDt),
      semester: FacilitySemesterHelper.normalizeSemester(
        data['semester'],
        fallbackDate: refDt,
      ),
      servicedQty: ((data['serviced_qty'] as num?)?.toInt() ?? 1).clamp(
        1,
        999999,
      ),
      sourcePool: (data['source_pool'] ?? 'damaged').toString(),
      takenMinorQty: (data['taken_minor_qty'] as num?)?.toInt() ?? 0,
      takenHeavyQty: (data['taken_heavy_qty'] as num?)?.toInt() ?? 0,
      takenGoodQty: (data['taken_good_qty'] as num?)?.toInt() ?? 0,
      issueDescription: (data['issue_description'] ?? '').toString(),
      vendorName: (data['vendor_name'] ?? '').toString(),
      vendorContact: (data['vendor_contact'] ?? '').toString(),
      fundingSource: (data['funding_source'] ?? '').toString(),
      estimatedCost: (data['estimated_cost'] as num?)?.toDouble() ?? 0.0,
      actualCost: (data['actual_cost'] as num?)?.toDouble() ?? 0.0,
      startedAtMs: sMs,
      estimatedDoneAtMs: (data['estimated_done_at_ms'] as num?)?.toInt() ?? 0,
      completedAtMs: (data['completed_at_ms'] as num?)?.toInt() ?? 0,
      nextScheduleAtMs: (data['next_schedule_at_ms'] as num?)?.toInt() ?? 0,
      status: (data['status'] ?? 'in_progress').toString(),
      resultCondition: (data['result_condition'] ?? '').toString(),
      resolutionNotes: (data['resolution_notes'] ?? '').toString(),
      beforeImageUrls: _parseStringList(data['before_image_urls']),
      afterImageUrls: _parseStringList(data['after_image_urls']),
      officerId: (data['officer_id'] ?? '').toString(),
      officerName: (data['officer_name'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'maintenance_code': maintenanceCode.trim().toUpperCase(),
      'asset_id': assetId,
      'asset_code': assetCode,
      'item_code': itemCode.trim().toUpperCase(),
      'asset_name': assetName,
      'location_name': locationName,
      'academic_year': FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
      ),
      'semester': semester == 2 ? 2 : 1,
      'semester_key': semesterKey,
      'serviced_qty': servicedQty,
      'source_pool': sourcePool,
      'taken_minor_qty': takenMinorQty,
      'taken_heavy_qty': takenHeavyQty,
      'taken_good_qty': takenGoodQty,
      'issue_description': issueDescription.trim(),
      'vendor_name': vendorName.trim(),
      'vendor_contact': vendorContact.trim(),
      'funding_source': fundingSource,
      'estimated_cost': estimatedCost,
      'actual_cost': actualCost,
      'started_at_ms': startedAtMs,
      'estimated_done_at_ms': estimatedDoneAtMs,
      'completed_at_ms': completedAtMs,
      'next_schedule_at_ms': nextScheduleAtMs,
      'status': status,
      'result_condition': resultCondition,
      'resolution_notes': resolutionNotes.trim(),
      'before_image_urls': beforeImageUrls,
      'after_image_urls': afterImageUrls,
      'officer_id': officerId,
      'officer_name': officerName,
    };
  }

  FacilityMaintenanceModel copyWith({
    double? actualCost,
    int? completedAtMs,
    int? nextScheduleAtMs,
    String? status,
    String? resultCondition,
    String? resolutionNotes,
    List<String>? afterImageUrls,
  }) {
    return FacilityMaintenanceModel(
      id: id,
      maintenanceCode: maintenanceCode,
      assetId: assetId,
      assetCode: assetCode,
      itemCode: itemCode,
      assetName: assetName,
      locationName: locationName,
      academicYear: academicYear,
      semester: semester,
      servicedQty: servicedQty,
      sourcePool: sourcePool,
      takenMinorQty: takenMinorQty,
      takenHeavyQty: takenHeavyQty,
      takenGoodQty: takenGoodQty,
      issueDescription: issueDescription,
      vendorName: vendorName,
      vendorContact: vendorContact,
      fundingSource: fundingSource,
      estimatedCost: estimatedCost,
      actualCost: actualCost ?? this.actualCost,
      startedAtMs: startedAtMs,
      estimatedDoneAtMs: estimatedDoneAtMs,
      completedAtMs: completedAtMs ?? this.completedAtMs,
      nextScheduleAtMs: nextScheduleAtMs ?? this.nextScheduleAtMs,
      status: status ?? this.status,
      resultCondition: resultCondition ?? this.resultCondition,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      beforeImageUrls: beforeImageUrls,
      afterImageUrls: afterImageUrls ?? this.afterImageUrls,
      officerId: officerId,
      officerName: officerName,
    );
  }
}

/// Rincian Item pada Sesi Stock Opname / Cek Fisik Berkala per Semester
class FacilityStockOpnameItem {
  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;
  final String locationName;

  final int systemQty;
  final int systemGoodQty;
  final int systemMinorDamageQty;
  final int systemHeavyDamageQty;
  final int systemLostQty;
  final int borrowedQty;

  final int physicalGoodQty;
  final int physicalMinorDamageQty;
  final int physicalHeavyDamageQty;
  final int physicalLostQty;
  final String notes;

  const FacilityStockOpnameItem({
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    this.locationName = '',
    required this.systemQty,
    this.systemGoodQty = 0,
    this.systemMinorDamageQty = 0,
    this.systemHeavyDamageQty = 0,
    this.systemLostQty = 0,
    this.borrowedQty = 0,
    required this.physicalGoodQty,
    this.physicalMinorDamageQty = 0,
    this.physicalHeavyDamageQty = 0,
    this.physicalLostQty = 0,
    this.notes = '',
  });

  int get totalAccountedQty => borrowedQty + physicalGoodQty + physicalMinorDamageQty + physicalHeavyDamageQty + physicalLostQty;
  int get totalPhysicalOnSiteQty => physicalGoodQty + physicalMinorDamageQty + physicalHeavyDamageQty;

  bool get hasDiscrepancy {
    return totalAccountedQty != systemQty || physicalMinorDamageQty != systemMinorDamageQty || physicalHeavyDamageQty != systemHeavyDamageQty || physicalLostQty != systemLostQty;
  }

  factory FacilityStockOpnameItem.fromMap(Map<String, dynamic> data) {
    return FacilityStockOpnameItem(
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      locationName: (data['location_name'] ?? '').toString(),
      systemQty: (data['system_qty'] as num?)?.toInt() ?? 0,
      systemGoodQty: (data['system_good_qty'] as num?)?.toInt() ?? 0,
      systemMinorDamageQty: (data['system_minor_damage_qty'] as num?)?.toInt() ?? 0,
      systemHeavyDamageQty: (data['system_heavy_damage_qty'] as num?)?.toInt() ?? 0,
      systemLostQty: (data['system_lost_qty'] as num?)?.toInt() ?? 0,
      borrowedQty: (data['borrowed_qty'] as num?)?.toInt() ?? 0,
      physicalGoodQty: (data['physical_good_qty'] as num?)?.toInt() ?? 0,
      physicalMinorDamageQty: (data['physical_minor_damage_qty'] as num?)?.toInt() ?? 0,
      physicalHeavyDamageQty: (data['physical_heavy_damage_qty'] as num?)?.toInt() ?? 0,
      physicalLostQty: (data['physical_lost_qty'] as num?)?.toInt() ?? 0,
      notes: (data['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'asset_id': assetId,
      'asset_code': assetCode,
      'item_code': itemCode,
      'asset_name': assetName,
      'location_name': locationName,
      'system_qty': systemQty,
      'system_good_qty': systemGoodQty,
      'system_minor_damage_qty': systemMinorDamageQty,
      'system_heavy_damage_qty': systemHeavyDamageQty,
      'system_lost_qty': systemLostQty,
      'borrowed_qty': borrowedQty,
      'physical_good_qty': physicalGoodQty,
      'physical_minor_damage_qty': physicalMinorDamageQty,
      'physical_heavy_damage_qty': physicalHeavyDamageQty,
      'physical_lost_qty': physicalLostQty,
      'notes': notes.trim(),
    };
  }
}

/// Dokumen Berita Acara Stock Opname / Cek Fisik Inventaris per Semester
class FacilityStockOpnameModel {
  final String id;
  final String opnameCode; // misal: SO-20261202-0001
  final String academicYear;
  final int semester;
  final String scopeLocation; // 'all' atau nama ruangan spesifik
  final int opnameDateMs;
  final bool autoAdjusted;

  final int totalAssetsChecked;
  final int totalSystemUnits;
  final int totalPhysicalGoodUnits;
  final int totalDamagedOrLostUnits;
  final int discrepancyAssetCount;

  final List<FacilityStockOpnameItem> items;
  final String auditorName;
  final String notes;
  final List<String> evidenceImageUrls;
  final String createdById;
  final int createdAtMs;

  const FacilityStockOpnameModel({
    required this.id,
    required this.opnameCode,
    required this.academicYear,
    required this.semester,
    this.scopeLocation = 'all',
    required this.opnameDateMs,
    this.autoAdjusted = true,
    this.totalAssetsChecked = 0,
    this.totalSystemUnits = 0,
    this.totalPhysicalGoodUnits = 0,
    this.totalDamagedOrLostUnits = 0,
    this.discrepancyAssetCount = 0,
    this.items = const [],
    this.auditorName = '',
    this.notes = '',
    this.evidenceImageUrls = const [],
    this.createdById = '',
    this.createdAtMs = 0,
  });

  String get semesterKey => FacilitySemesterHelper.buildSemesterKey(academicYear, semester);
  String get semesterLabel => FacilitySemesterHelper.formatSemesterLabel(academicYear, semester);
  String get semesterShortLabel => FacilitySemesterHelper.formatSemesterLabel(
    academicYear,
    semester,
    shortLabel: true,
  );

  factory FacilityStockOpnameModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityStockOpnameModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityStockOpnameModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    final int oMs = (data['opname_date_ms'] as num?)?.toInt() ?? 0;
    final DateTime refDt = oMs > 0 ? DateTime.fromMillisecondsSinceEpoch(oMs) : DateTime.now();
    final String rawAy = (data['academic_year'] ?? '').toString().trim();
    final rawItems = data['items'];
    final parsedItems = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (m) => FacilityStockOpnameItem.fromMap(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList()
        : const <FacilityStockOpnameItem>[];

    return FacilityStockOpnameModel(
      id: idStr,
      opnameCode: (data['opname_code'] ?? '').toString().isNotEmpty ? data['opname_code'].toString() : 'SO-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      academicYear: rawAy.isNotEmpty
          ? FacilitySemesterHelper.normalizeAcademicYear(
              rawAy,
              fallbackYear: refDt.year,
            )
          : FacilitySemesterHelper.academicYearFromDate(refDt),
      semester: FacilitySemesterHelper.normalizeSemester(
        data['semester'],
        fallbackDate: refDt,
      ),
      scopeLocation: (data['scope_location'] ?? 'all').toString(),
      opnameDateMs: oMs,
      autoAdjusted: data['auto_adjusted'] != false,
      totalAssetsChecked: (data['total_assets_checked'] as num?)?.toInt() ?? parsedItems.length,
      totalSystemUnits: (data['total_system_units'] as num?)?.toInt() ?? 0,
      totalPhysicalGoodUnits: (data['total_physical_good_units'] as num?)?.toInt() ?? 0,
      totalDamagedOrLostUnits: (data['total_damaged_or_lost_units'] as num?)?.toInt() ?? 0,
      discrepancyAssetCount: (data['discrepancy_asset_count'] as num?)?.toInt() ?? 0,
      items: parsedItems,
      auditorName: (data['auditor_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      evidenceImageUrls: _parseStringList(data['evidence_image_urls']),
      createdById: (data['created_by_id'] ?? '').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? oMs,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'opname_code': opnameCode.trim().toUpperCase(),
      'academic_year': FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
      ),
      'semester': semester == 2 ? 2 : 1,
      'semester_key': semesterKey,
      'scope_location': scopeLocation,
      'opname_date_ms': opnameDateMs,
      'auto_adjusted': autoAdjusted,
      'total_assets_checked': totalAssetsChecked,
      'total_system_units': totalSystemUnits,
      'total_physical_good_units': totalPhysicalGoodUnits,
      'total_damaged_or_lost_units': totalDamagedOrLostUnits,
      'discrepancy_asset_count': discrepancyAssetCount,
      'items': items.map((e) => e.toMap()).toList(),
      'auditor_name': auditorName.trim(),
      'notes': notes.trim(),
      'evidence_image_urls': evidenceImageUrls,
      'created_by_id': createdById,
      'created_at_ms': createdAtMs,
    };
  }
}

/// Berita Acara Penghapusan Aset Resmi (Disposal Sebagian / Seluruh Unit)
class FacilityDisposalModel {
  final String id;
  final String disposalCode; // misal: DSP-20261202-0001
  final String skOrBaNumber; // No. SK / Berita Acara Penghapusan
  final String academicYear;
  final int semester;
  final int disposedAtMs;

  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;
  final String categoryName;
  final String locationName;

  final int disposedQty;
  final String unit;
  final double unitPrice;
  final double totalDisposedValue;

  /// 'heavy_damage' | 'lost' | 'donated' | 'obsolete' | 'other'
  final String reason;

  /// 'stored_warehouse' | 'destroyed' | 'donated' | 'auctioned' | 'written_off'
  final String method;

  final String approvedByName;
  final String notes;
  final List<String> evidenceImageUrls;

  final String officerId;
  final String officerName;
  final int createdAtMs;
  final bool isReverted;

  const FacilityDisposalModel({
    required this.id,
    required this.disposalCode,
    this.skOrBaNumber = '',
    required this.academicYear,
    required this.semester,
    required this.disposedAtMs,
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    this.categoryName = '',
    this.locationName = '',
    this.disposedQty = 1,
    this.unit = 'Unit',
    this.unitPrice = 0,
    this.totalDisposedValue = 0,
    this.reason = 'heavy_damage',
    this.method = 'written_off',
    this.approvedByName = '',
    this.notes = '',
    this.evidenceImageUrls = const [],
    this.officerId = '',
    this.officerName = '',
    this.createdAtMs = 0,
    this.isReverted = false,
  });

  String get semesterKey => FacilitySemesterHelper.buildSemesterKey(academicYear, semester);
  String get semesterLabel => FacilitySemesterHelper.formatSemesterLabel(academicYear, semester);
  String get semesterShortLabel => FacilitySemesterHelper.formatSemesterLabel(
    academicYear,
    semester,
    shortLabel: true,
  );

  factory FacilityDisposalModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FacilityDisposalModel.fromMap(data, fallbackId: doc.id);
  }

  factory FacilityDisposalModel.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    final int dMs = (data['disposed_at_ms'] as num?)?.toInt() ?? 0;
    final DateTime refDt = dMs > 0 ? DateTime.fromMillisecondsSinceEpoch(dMs) : DateTime.now();
    final String rawAy = (data['academic_year'] ?? '').toString().trim();
    final int dQty = ((data['disposed_qty'] as num?)?.toInt() ?? 1).clamp(
      1,
      999999,
    );
    final double uPrice = (data['unit_price'] as num?)?.toDouble() ?? 0.0;
    return FacilityDisposalModel(
      id: idStr,
      disposalCode: (data['disposal_code'] ?? '').toString().isNotEmpty ? data['disposal_code'].toString() : 'DSP-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      skOrBaNumber: (data['sk_or_ba_number'] ?? '').toString(),
      academicYear: rawAy.isNotEmpty
          ? FacilitySemesterHelper.normalizeAcademicYear(
              rawAy,
              fallbackYear: refDt.year,
            )
          : FacilitySemesterHelper.academicYearFromDate(refDt),
      semester: FacilitySemesterHelper.normalizeSemester(
        data['semester'],
        fallbackDate: refDt,
      ),
      disposedAtMs: dMs,
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      categoryName: (data['category_name'] ?? '').toString(),
      locationName: (data['location_name'] ?? '').toString(),
      disposedQty: dQty,
      unit: (data['unit'] ?? 'Unit').toString(),
      unitPrice: uPrice,
      totalDisposedValue: (data['total_disposed_value'] as num?)?.toDouble() ?? (uPrice * dQty),
      reason: (data['reason'] ?? 'heavy_damage').toString(),
      method: (data['method'] ?? 'written_off').toString(),
      approvedByName: (data['approved_by_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      evidenceImageUrls: _parseStringList(data['evidence_image_urls']),
      officerId: (data['officer_id'] ?? '').toString(),
      officerName: (data['officer_name'] ?? '').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? dMs,
      isReverted: data['is_reverted'] == true,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'disposal_code': disposalCode.trim().toUpperCase(),
      'sk_or_ba_number': skOrBaNumber.trim(),
      'academic_year': FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
      ),
      'semester': semester == 2 ? 2 : 1,
      'semester_key': semesterKey,
      'disposed_at_ms': disposedAtMs,
      'asset_id': assetId,
      'asset_code': assetCode,
      'item_code': itemCode.trim().toUpperCase(),
      'asset_name': assetName,
      'category_name': categoryName,
      'location_name': locationName,
      'disposed_qty': disposedQty,
      'unit': unit,
      'unit_price': unitPrice,
      'total_disposed_value': totalDisposedValue,
      'reason': reason,
      'method': method,
      'approved_by_name': approvedByName.trim(),
      'notes': notes.trim(),
      'evidence_image_urls': evidenceImageUrls,
      'officer_id': officerId,
      'officer_name': officerName,
      'created_at_ms': createdAtMs,
      'is_reverted': isReverted,
    };
  }

  FacilityDisposalModel copyWith({bool? isReverted}) {
    return FacilityDisposalModel(
      id: id,
      disposalCode: disposalCode,
      skOrBaNumber: skOrBaNumber,
      academicYear: academicYear,
      semester: semester,
      disposedAtMs: disposedAtMs,
      assetId: assetId,
      assetCode: assetCode,
      itemCode: itemCode,
      assetName: assetName,
      categoryName: categoryName,
      locationName: locationName,
      disposedQty: disposedQty,
      unit: unit,
      unitPrice: unitPrice,
      totalDisposedValue: totalDisposedValue,
      reason: reason,
      method: method,
      approvedByName: approvedByName,
      notes: notes,
      evidenceImageUrls: evidenceImageUrls,
      officerId: officerId,
      officerName: officerName,
      createdAtMs: createdAtMs,
      isReverted: isReverted ?? this.isReverted,
    );
  }
}

/// Log Aktivitas & Riwayat Perpindahan / Penerimaan / Peminjaman / Servis / Opname / Penghapusan Barang (Audit Trail + Undo/Revert)
class FacilityMovementLogModel {
  final String id;
  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;

  /// 'create' | 'receive' | 'update' | 'move' | 'borrow' | 'return' | 'damage' | 'found' | 'condition_change' | 'maintenance' | 'service_done' | 'opname' | 'dispose' | 'bulk_import' | 'revert'
  final String actionType;
  final int affectedQty;
  final String referenceCode; // RCV-... / LOAN-... / RET-... / SRV-... / SO-... / DSP-...
  final String fromLocation;
  final String toLocation;
  final String fromCondition;
  final String toCondition;
  final String fromStatus;
  final String toStatus;
  final String relatedUserName;
  final String notes;

  /// Arsip multi-foto bukti transaksi (penerimaan, mutasi, peminjaman, pengembalian, kerusakan, perbaikan, penghapusan)
  final List<String> evidenceImageUrls;

  final String actorId;
  final String actorName;
  final int timestampMs;

  /// Metadata Undo / Revert agar setiap aksi bisa dibatalkan secara aman & tetap tercatat di audit trail
  final bool isReverted;
  final int revertedAtMs;
  final String revertedByName;
  final Map<String, dynamic> revertData;

  const FacilityMovementLogModel({
    required this.id,
    required this.assetId,
    required this.assetCode,
    this.itemCode = '',
    required this.assetName,
    required this.actionType,
    this.affectedQty = 1,
    this.referenceCode = '',
    this.fromLocation = '',
    this.toLocation = '',
    this.fromCondition = '',
    this.toCondition = '',
    this.fromStatus = '',
    this.toStatus = '',
    this.relatedUserName = '',
    this.notes = '',
    this.evidenceImageUrls = const [],
    this.actorId = '',
    this.actorName = '',
    required this.timestampMs,
    this.isReverted = false,
    this.revertedAtMs = 0,
    this.revertedByName = '',
    this.revertData = const {},
  });

  bool get canRevert => !isReverted && actionType != 'revert' && actionType != 'opname' && actionType != 'bulk_import';

  factory FacilityMovementLogModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawRevert = data['revert_data'];
    return FacilityMovementLogModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      actionType: (data['action_type'] ?? 'update').toString(),
      affectedQty: (data['affected_qty'] as num?)?.toInt() ?? 1,
      referenceCode: (data['reference_code'] ?? '').toString(),
      fromLocation: (data['from_location'] ?? '').toString(),
      toLocation: (data['to_location'] ?? '').toString(),
      fromCondition: (data['from_condition'] ?? '').toString(),
      toCondition: (data['to_condition'] ?? '').toString(),
      fromStatus: (data['from_status'] ?? '').toString(),
      toStatus: (data['to_status'] ?? '').toString(),
      relatedUserName: (data['related_user_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      evidenceImageUrls: _parseStringList(data['evidence_image_urls']),
      actorId: (data['actor_id'] ?? '').toString(),
      actorName: (data['actor_name'] ?? '').toString(),
      timestampMs: (data['timestamp_ms'] as num?)?.toInt() ?? 0,
      isReverted: data['is_reverted'] == true,
      revertedAtMs: (data['reverted_at_ms'] as num?)?.toInt() ?? 0,
      revertedByName: (data['reverted_by_name'] ?? '').toString(),
      revertData: rawRevert is Map ? Map<String, dynamic>.from(rawRevert) : const {},
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'asset_id': assetId,
      'asset_code': assetCode,
      'item_code': itemCode.trim().toUpperCase(),
      'asset_name': assetName,
      'action_type': actionType,
      'affected_qty': affectedQty,
      'reference_code': referenceCode,
      'from_location': fromLocation,
      'to_location': toLocation,
      'from_condition': fromCondition,
      'to_condition': toCondition,
      'from_status': fromStatus,
      'to_status': toStatus,
      'related_user_name': relatedUserName,
      'notes': notes.trim(),
      'evidence_image_urls': evidenceImageUrls,
      'actor_id': actorId,
      'actor_name': actorName,
      'timestamp_ms': timestampMs,
      'is_reverted': isReverted,
      'reverted_at_ms': revertedAtMs,
      'reverted_by_name': revertedByName,
      if (revertData.isNotEmpty) 'revert_data': revertData,
    };
  }

  FacilityMovementLogModel copyWith({
    bool? isReverted,
    int? revertedAtMs,
    String? revertedByName,
    List<String>? evidenceImageUrls,
  }) {
    return FacilityMovementLogModel(
      id: id,
      assetId: assetId,
      assetCode: assetCode,
      itemCode: itemCode,
      assetName: assetName,
      actionType: actionType,
      affectedQty: affectedQty,
      referenceCode: referenceCode,
      fromLocation: fromLocation,
      toLocation: toLocation,
      fromCondition: fromCondition,
      toCondition: toCondition,
      fromStatus: fromStatus,
      toStatus: toStatus,
      relatedUserName: relatedUserName,
      notes: notes,
      evidenceImageUrls: evidenceImageUrls ?? this.evidenceImageUrls,
      actorId: actorId,
      actorName: actorName,
      timestampMs: timestampMs,
      isReverted: isReverted ?? this.isReverted,
      revertedAtMs: revertedAtMs ?? this.revertedAtMs,
      revertedByName: revertedByName ?? this.revertedByName,
      revertData: revertData,
    );
  }
}
