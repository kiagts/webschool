import 'package:cloud_firestore/cloud_firestore.dart';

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

List<String> _parseStringList(dynamic raw) {
  if (raw is List) {
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const [];
}

/// Data Induk Barang / Aset Sekolah Standar SARPRAS / KIB dengan Kode Barang, Foto Produk, & Stok Per-Unit (Real-World Qty)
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
  final String fundingSource; // 'bos' | 'apbd' | 'apbn' | 'komite' | 'hibah' | 'other'
  final int acquisitionYear;
  final double acquisitionPrice;

  /// Foto utama produk/barang & galeri foto dokumentasi aset (maks. 5 foto)
  final String imageUrl;
  final List<String> imageUrls;

  /// Total unit barang pada kode inventaris ini (misal: 40 kursi)
  final int quantity;

  /// Rincian jumlah unit real-world (tidak lagi biner 1 barang = semua dipinjam/rusak)
  final int borrowedQty;
  final int damagedMinorQty;
  final int damagedHeavyQty;
  final int lostQty;
  final int maintenanceQty;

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
    this.fundingSource = 'bos',
    required this.acquisitionYear,
    this.acquisitionPrice = 0,
    this.imageUrl = '',
    this.imageUrls = const [],
    this.quantity = 1,
    this.borrowedQty = 0,
    this.damagedMinorQty = 0,
    this.damagedHeavyQty = 0,
    this.lostQty = 0,
    this.maintenanceQty = 0,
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
  int get goodQty => (quantity - damagedMinorQty - damagedHeavyQty - lostQty - maintenanceQty).clamp(0, quantity);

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

  factory FacilityAssetModel.fromMap(Map<String, dynamic> data, {String fallbackId = ''}) {
    final int qty = ((data['quantity'] as num?)?.toInt() ?? 1).clamp(1, 999999);
    final String cond = (data['condition'] ?? 'good').toString();
    final String st = (data['status'] ?? 'available').toString();

    // Backward-compatible fallback untuk data lama yang belum menyimpan field *_qty
    final int bQty = data.containsKey('borrowed_qty') ? ((data['borrowed_qty'] as num?)?.toInt() ?? 0) : (st == 'borrowed' ? qty : 0);
    final int minorQty = data.containsKey('damaged_minor_qty') ? ((data['damaged_minor_qty'] as num?)?.toInt() ?? 0) : (cond == 'minor_damage' ? qty : 0);
    final int heavyQty = data.containsKey('damaged_heavy_qty') ? ((data['damaged_heavy_qty'] as num?)?.toInt() ?? 0) : (cond == 'heavy_damage' ? qty : 0);
    final int lQty = data.containsKey('lost_qty') ? ((data['lost_qty'] as num?)?.toInt() ?? 0) : (cond == 'lost' ? qty : 0);
    final int mQty = data.containsKey('maintenance_qty') ? ((data['maintenance_qty'] as num?)?.toInt() ?? 0) : (st == 'maintenance' ? qty : 0);

    final List<String> parsedGallery = _parseStringList(data['image_urls']);
    final String rawPrimary = (data['image_url'] ?? '').toString().trim();
    final String resolvedPrimary = rawPrimary.isNotEmpty ? rawPrimary : (parsedGallery.isNotEmpty ? parsedGallery.first : '');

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
      fundingSource: (data['funding_source'] ?? 'bos').toString(),
      acquisitionYear: (data['acquisition_year'] as num?)?.toInt() ?? DateTime.now().year,
      acquisitionPrice: (data['acquisition_price'] as num?)?.toDouble() ?? 0.0,
      imageUrl: resolvedPrimary,
      imageUrls: parsedGallery,
      quantity: qty,
      borrowedQty: bQty.clamp(0, qty),
      damagedMinorQty: minorQty.clamp(0, qty),
      damagedHeavyQty: heavyQty.clamp(0, qty),
      lostQty: lQty.clamp(0, qty),
      maintenanceQty: mQty.clamp(0, qty),
      condition: cond,
      status: st,
      currentLoanId: (data['current_loan_id'] ?? '').toString(),
      currentBorrowerName: (data['current_borrower_name'] ?? '').toString(),
      notes: (data['notes'] ?? '').toString(),
      createdById: (data['created_by_id'] ?? '').toString(),
      createdByName: (data['created_by_name'] ?? '').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? 0,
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
      'image_url': allImgs.isNotEmpty ? allImgs.first : '',
      'image_urls': allImgs,
      'quantity': quantity,
      'borrowed_qty': borrowedQty,
      'damaged_minor_qty': damagedMinorQty,
      'damaged_heavy_qty': damagedHeavyQty,
      'lost_qty': lostQty,
      'maintenance_qty': maintenanceQty,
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
    String? imageUrl,
    List<String>? imageUrls,
    int? quantity,
    int? borrowedQty,
    int? damagedMinorQty,
    int? damagedHeavyQty,
    int? lostQty,
    int? maintenanceQty,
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
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      quantity: quantity ?? this.quantity,
      borrowedQty: borrowedQty ?? this.borrowedQty,
      damagedMinorQty: damagedMinorQty ?? this.damagedMinorQty,
      damagedHeavyQty: damagedHeavyQty ?? this.damagedHeavyQty,
      lostQty: lostQty ?? this.lostQty,
      maintenanceQty: maintenanceQty ?? this.maintenanceQty,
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

  factory FacilityLoanModel.fromMap(Map<String, dynamic> data, {String fallbackId = ''}) {
    final idStr = (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId;
    return FacilityLoanModel(
      id: idStr,
      loanCode: (data['loan_code'] ?? '').toString().isNotEmpty
          ? data['loan_code'].toString()
          : 'LOAN-${idStr.substring(0, idStr.length >= 6 ? 6 : idStr.length).toUpperCase()}',
      returnCode: (data['return_code'] ?? '').toString(),
      assetId: (data['asset_id'] ?? '').toString(),
      assetCode: (data['asset_code'] ?? '').toString(),
      itemCode: (data['item_code'] ?? '').toString(),
      assetName: (data['asset_name'] ?? '').toString(),
      assetLocation: (data['asset_location'] ?? '').toString(),
      assetImageUrl: (data['asset_image_url'] ?? '').toString(),
      borrowedQty: ((data['borrowed_qty'] as num?)?.toInt() ?? 1).clamp(1, 999999),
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

/// Log Aktivitas & Riwayat Perpindahan / Kerusakan / Peminjaman / Pengembalian Barang (Audit Trail + Multi-Foto Arsip + Undo/Revert)
class FacilityMovementLogModel {
  final String id;
  final String assetId;
  final String assetCode;
  final String itemCode;
  final String assetName;

  /// 'create' | 'update' | 'move' | 'borrow' | 'return' | 'damage' | 'found' | 'condition_change' | 'maintenance' | 'dispose' | 'revert'
  final String actionType;
  final int affectedQty;
  final String referenceCode; // Kode Pinjam (LOAN-...) atau Kode Kembali (RET-...)
  final String fromLocation;
  final String toLocation;
  final String fromCondition;
  final String toCondition;
  final String fromStatus;
  final String toStatus;
  final String relatedUserName;
  final String notes;

  /// Arsip multi-foto bukti transaksi (mutasi, peminjaman, pengembalian, kerusakan, perbaikan)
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

  bool get canRevert => !isReverted && actionType != 'revert';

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