import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'facility_pdf_builder.dart';
export 'facility_pdf_builder.dart';

class FacilityChartPoint {
  final String label;
  final int borrowedUnits;
  final int returnedUnits;

  const FacilityChartPoint({
    required this.label,
    required this.borrowedUnits,
    required this.returnedUnits,
  });
}

class FacilityTopBorrowedItem {
  final String assetCode;
  final String assetName;
  final int borrowCount;
  final int totalUnits;

  const FacilityTopBorrowedItem({
    required this.assetCode,
    required this.assetName,
    required this.borrowCount,
    required this.totalUnits,
  });
}

class FacilityBulkImportDraft {
  final String name;
  final String categoryCode;
  final String locationName;
  final int quantity;
  final String unit;
  final double unitPrice;
  final String fundingSource;
  final String academicYear;
  final int semester;
  final String brandModel;
  final String itemCode;
  final String bastNumber;
  final String supplierName;
  final String condition;
  final String notes;

  const FacilityBulkImportDraft({
    required this.name,
    required this.categoryCode,
    required this.locationName,
    required this.quantity,
    this.unit = 'Unit',
    this.unitPrice = 0,
    this.fundingSource = '',
    required this.academicYear,
    required this.semester,
    this.brandModel = '',
    this.itemCode = '',
    this.bastNumber = '',
    this.supplierName = '',
    this.condition = 'good',
    this.notes = '',
  });
}

class _FacilityHubCache {
  final DateTime cachedAt;
  final List<FacilityCategoryModel> categories;
  final List<FacilityFundingSourceModel> fundingSources;
  final List<FacilityRoomModel> rooms;
  final List<FacilityAssetModel> assets;
  final List<FacilityReceiptModel> receipts;
  final List<FacilityLoanModel> loans;
  final List<FacilityMaintenanceModel> maintenances;
  final List<FacilityStockOpnameModel> opnames;
  final List<FacilityDisposalModel> disposals;
  final List<FacilityMovementLogModel> logs;

  _FacilityHubCache({
    required this.cachedAt,
    required this.categories,
    required this.fundingSources,
    required this.rooms,
    required this.assets,
    required this.receipts,
    required this.loans,
    required this.maintenances,
    required this.opnames,
    required this.disposals,
    required this.logs,
  });

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 2;
}

class _SchoolUsersCache {
  final DateTime cachedAt;
  final List<UserModel> users;

  _SchoolUsersCache({required this.cachedAt, required this.users});

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 15;
}

class SchoolFacilityController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController =
      Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  // --- Session Caches ---
  static _FacilityHubCache? _hubCache;
  static _SchoolUsersCache? _usersCache;

  // --- Access Guard ---
  bool get canAccessFacilities => userController.canAccessSchoolFacilities;
  UserModel? get currentUser => userController.userData.value;

  // --- Main Hub State ---
  final isLoading = true.obs;
  final isSaving = false.obs;
  final isUploadingPhotos = false.obs;
  final isExportingExcel = false.obs;
  final isExportingPdf = false.obs;
  final isPrintingLabels = false.obs;
  final isLoadingUsers = false.obs;

  /// Navigasi ringkas 6 Tab Utama:
  /// 0 = Daftar Barang, 1 = Barang Masuk (Semester), 2 = Pinjam & Kembali,
  /// 3 = Kelola Aset, 4 = Master Data, 5 = Laporan
  final activeTab = 0.obs;

  /// Sub-tab pada Tab 2 (Pinjam & Kembali): 0 = Sedang Dipinjam, 1 = Riwayat Kembali
  final circulationSubTab = 0.obs;

  /// Sub-tab pada Tab 3 (Kelola Aset): 0 = Pindah Ruangan, 1 = Servis, 2 = Cek Fisik (Opname), 3 = Penghapusan, 4 = Riwayat Aktivitas
  final manageSubTab = 0.obs;

  /// Helper sub-koleksi dinamis di bawah `school/{schoolId}/...` tanpa perlu mengubah `FirestoreReferences`
  CollectionReference<Map<String, dynamic>> _schoolSubCollection(
    String collectionName,
  ) {
    final parentDoc = dbRefs.facilityCategoriesRef.parent;
    if (parentDoc != null) {
      return parentDoc.collection(collectionName);
    }
    final sid = (dbRefs.schoolId.value ?? 'default').trim();
    return FirebaseFirestore.instance
        .collection('school')
        .doc(sid)
        .collection(collectionName);
  }

  CollectionReference<Map<String, dynamic>> get _fundingSourcesRef =>
      _schoolSubCollection('facility_funding_sources');
  CollectionReference<Map<String, dynamic>> get _roomsRef =>
      _schoolSubCollection('facility_rooms');
  CollectionReference<Map<String, dynamic>> get _receiptsRef =>
      _schoolSubCollection('facility_receipts');
  CollectionReference<Map<String, dynamic>> get _maintenancesRef =>
      _schoolSubCollection('facility_maintenances');
  CollectionReference<Map<String, dynamic>> get _opnamesRef =>
      _schoolSubCollection('facility_stock_opnames');
  CollectionReference<Map<String, dynamic>> get _disposalsRef =>
      _schoolSubCollection('facility_disposals');

  // --- Master & Operational Lists ---
  final categories = <FacilityCategoryModel>[].obs;
  final fundingSources = <FacilityFundingSourceModel>[].obs;
  final rooms = <FacilityRoomModel>[].obs;
  final assets = <FacilityAssetModel>[].obs;
  final receipts = <FacilityReceiptModel>[].obs;
  final loans = <FacilityLoanModel>[].obs;
  final maintenances = <FacilityMaintenanceModel>[].obs;
  final opnames = <FacilityStockOpnameModel>[].obs;
  final disposals = <FacilityDisposalModel>[].obs;
  final logs = <FacilityMovementLogModel>[].obs;
  final schoolUsers = <UserModel>[].obs;

  // --- Filters ---
  final searchQuery = ''.obs;
  final selectedCategoryId = 'all'.obs;
  final selectedConditionFilter = 'all'.obs;
  final selectedStatusFilter = 'all'.obs;
  final selectedLocationFilter = 'all'.obs;
  final selectedSemesterFilter =
      'all'.obs; // 'all' | '2026/2027-S1' | '2026/2027-S2'

  // Filter Tab Penerimaan Semester
  final receiptSemesterFilter = 'all'.obs;
  final receiptFundingFilter = 'all'.obs;
  final receiptModeFilter = 'all'.obs; // 'all' | 'new_asset' | 'restock'
  final receiptSearchQuery = ''.obs;

  // Filter Peminjaman & Pengembalian
  final loanFilter = 'borrowed'.obs;
  final loanMonthFilter = 'all'.obs;
  final loanBorrowerTypeFilter = 'all'.obs;
  final loanSearchQuery = ''.obs;
  final returnMonthFilter = 'all'.obs;
  final returnConditionFilter = 'all'.obs;
  final returnSearchQuery = ''.obs;

  // Filter Pemeliharaan, Stock Opname, Penghapusan, & Log
  final maintenanceStatusFilter =
      'all'.obs; // 'all' | 'in_progress' | 'completed'
  final opnameSemesterFilter = 'all'.obs;
  final disposalSemesterFilter = 'all'.obs;
  final logActionFilter = 'all'.obs;

  // --- Monthly & Semester Report Analytics ---
  final reportSelectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  ).obs;
  final reportAllTime = false.obs;
  final reportSemesterFilter = 'all'.obs;
  final reportBorrowedTxCount = 0.obs;
  final reportBorrowedUnits = 0.obs;
  final reportReturnedTxCount = 0.obs;
  final reportReturnedUnits = 0.obs;
  final reportActiveLoanUnits = 0.obs;
  final reportOverdueUnits = 0.obs;
  final reportTransfersInPeriod = 0.obs;
  final reportLoanChartSeries = <FacilityChartPoint>[].obs;
  final reportTopBorrowedAssets = <FacilityTopBorrowedItem>[].obs;
  final availableLoanMonths = <String>[].obs;
  final availableSemesterKeys = <String>[].obs;
  final semesterReceiptSummaries = <FacilitySemesterReceiptSummary>[].obs;

  // --- Filtered & Computed Outputs ---
  final filteredAssets = <FacilityAssetModel>[].obs;
  final filteredReceipts = <FacilityReceiptModel>[].obs;
  final filteredTransfers = <FacilityMovementLogModel>[].obs;
  final filteredLoans = <FacilityLoanModel>[].obs;
  final activeLoansList = <FacilityLoanModel>[].obs;
  final filteredReturns = <FacilityLoanModel>[].obs;
  final filteredMaintenances = <FacilityMaintenanceModel>[].obs;
  final filteredOpnames = <FacilityStockOpnameModel>[].obs;
  final filteredDisposals = <FacilityDisposalModel>[].obs;
  final filteredLogs = <FacilityMovementLogModel>[].obs;
  final uniqueLocations = <String>[].obs;
  final categorySummaries = <FacilityCategorySummary>[].obs;

  // --- KPI Counters ---
  final kpiTotalAssets = 0.obs;
  final kpiGoodCount = 0.obs;
  final kpiMinorDamageCount = 0.obs;
  final kpiHeavyDamageCount = 0.obs;
  final kpiLostCount = 0.obs;
  final kpiAvailableCount = 0.obs;
  final kpiBorrowedCount = 0.obs;
  final kpiMaintenanceCount = 0.obs;
  final kpiTransfersCount = 0.obs;
  final kpiTotalAssetValue = 0.0.obs;
  final kpiLostAssetValue = 0.0.obs;
  final kpiOverdueLoansCount = 0.obs;
  final kpiReturnedLoansCount = 0.obs;

  // KPI Tambahan Semester Penerimaan, Servis, & Penghapusan
  final kpiActiveReceiptsCount = 0.obs;
  final kpiCurrentSemReceivedUnits = 0.obs;
  final kpiCurrentSemReceivedValue = 0.0.obs;
  final kpiActiveServiceTickets = 0.obs;
  final kpiTotalMaintenanceCost = 0.0.obs;
  final kpiTotalDisposedUnits = 0.obs;
  final kpiTotalDisposedValue = 0.0.obs;
  final unlinkedLegacyAssetCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    if (canAccessFacilities) {
      loadHubData();
    } else {
      isLoading.value = false;
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>?> _safeGet(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      return await query.get();
    } catch (e) {
      debugPrint('Safe query fallback warning: $e');
      return null;
    }
  }

  // ===========================================================================
  // 1. LOAD DATA HUB (PARALEL & CACHE)
  // ===========================================================================
  Future<void> loadHubData({bool forceRefresh = false}) async {
    if (!canAccessFacilities) {
      isLoading.value = false;
      return;
    }

    if (!forceRefresh && _hubCache != null && _hubCache!.isFresh) {
      categories.assignAll(_hubCache!.categories);
      fundingSources.assignAll(_hubCache!.fundingSources);
      rooms.assignAll(_hubCache!.rooms);
      assets.assignAll(_hubCache!.assets);
      receipts.assignAll(_hubCache!.receipts);
      loans.assignAll(_hubCache!.loans);
      maintenances.assignAll(_hubCache!.maintenances);
      opnames.assignAll(_hubCache!.opnames);
      disposals.assignAll(_hubCache!.disposals);
      logs.assignAll(_hubCache!.logs);
      _recomputeAll();
      isLoading.value = false;
      return;
    }

    isLoading.value = true;
    try {
      final coreResults = await Future.wait<QuerySnapshot>([
        dbRefs.facilityCategoriesRef.get(),
        dbRefs.facilityAssetsRef.get(),
        dbRefs.facilityLoansRef
            .orderBy('borrowed_at_ms', descending: true)
            .limit(200)
            .get(),
        dbRefs.facilityLogsRef
            .orderBy('timestamp_ms', descending: true)
            .limit(250)
            .get(),
        _fundingSourcesRef.get(),
      ]);

      final extResults =
          await Future.wait<QuerySnapshot<Map<String, dynamic>>?>([
            _safeGet(_roomsRef),
            _safeGet(
              _receiptsRef
                  .orderBy('received_at_ms', descending: true)
                  .limit(250),
            ),
            _safeGet(
              _maintenancesRef
                  .orderBy('started_at_ms', descending: true)
                  .limit(200),
            ),
            _safeGet(
              _opnamesRef
                  .orderBy('opname_date_ms', descending: true)
                  .limit(100),
            ),
            _safeGet(
              _disposalsRef
                  .orderBy('disposed_at_ms', descending: true)
                  .limit(150),
            ),
          ]);

      final loadedCats =
          coreResults[0].docs
              .map((d) => FacilityCategoryModel.fromFirestore(d))
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      final loadedAssets =
          coreResults[1].docs
              .map((d) => FacilityAssetModel.fromFirestore(d))
              .toList()
            ..sort(
              (a, b) => a.assetCode.toLowerCase().compareTo(
                b.assetCode.toLowerCase(),
              ),
            );
      final loadedLoans = coreResults[2].docs
          .map((d) => FacilityLoanModel.fromFirestore(d))
          .toList();
      final loadedLogs = coreResults[3].docs
          .map((d) => FacilityMovementLogModel.fromFirestore(d))
          .toList();
      final loadedFunding =
          coreResults[4].docs
              .map((d) => FacilityFundingSourceModel.fromFirestore(d))
              .where((f) => f.name.trim().isNotEmpty)
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );

      final loadedRooms =
          (extResults[0]?.docs ?? const [])
              .map((d) => FacilityRoomModel.fromFirestore(d))
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      final loadedReceipts =
          (extResults[1]?.docs ?? const [])
              .map((d) => FacilityReceiptModel.fromFirestore(d))
              .toList()
            ..sort((a, b) => b.receivedAtMs.compareTo(a.receivedAtMs));
      final loadedMaintenances =
          (extResults[2]?.docs ?? const [])
              .map((d) => FacilityMaintenanceModel.fromFirestore(d))
              .toList()
            ..sort((a, b) => b.startedAtMs.compareTo(a.startedAtMs));
      final loadedOpnames =
          (extResults[3]?.docs ?? const [])
              .map((d) => FacilityStockOpnameModel.fromFirestore(d))
              .toList()
            ..sort((a, b) => b.opnameDateMs.compareTo(a.opnameDateMs));
      final loadedDisposals =
          (extResults[4]?.docs ?? const [])
              .map((d) => FacilityDisposalModel.fromFirestore(d))
              .toList()
            ..sort((a, b) => b.disposedAtMs.compareTo(a.disposedAtMs));

      categories.assignAll(loadedCats);
      fundingSources.assignAll(loadedFunding);
      rooms.assignAll(loadedRooms);
      assets.assignAll(loadedAssets);
      receipts.assignAll(loadedReceipts);
      loans.assignAll(loadedLoans);
      maintenances.assignAll(loadedMaintenances);
      opnames.assignAll(loadedOpnames);
      disposals.assignAll(loadedDisposals);
      logs.assignAll(loadedLogs);

      _syncHubCache();
      _recomputeAll();
    } catch (e) {
      debugPrint('Error loading SchoolFacilityController hub data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void _syncHubCache() {
    _hubCache = _FacilityHubCache(
      cachedAt: DateTime.now(),
      categories: categories.toList(),
      fundingSources: fundingSources.toList(),
      rooms: rooms.toList(),
      assets: assets.toList(),
      receipts: receipts.toList(),
      loans: loans.toList(),
      maintenances: maintenances.toList(),
      opnames: opnames.toList(),
      disposals: disposals.toList(),
      logs: logs.toList(),
    );
  }

  Future<void> ensureSchoolUsersLoaded({bool forceRefresh = false}) async {
    if (!forceRefresh && _usersCache != null && _usersCache!.isFresh) {
      if (schoolUsers.isEmpty) {
        schoolUsers.assignAll(_usersCache!.users);
      }
      return;
    }
    if (isLoadingUsers.value) return;

    isLoadingUsers.value = true;
    try {
      final sid = dbRefs.schoolId.value;
      if (sid == null || sid.isEmpty) return;
      final snap = await dbRefs.userRef.where('schoolId', isEqualTo: sid).get();
      final list = snap.docs.map((d) => UserModel.fromFirestore(d)).toList()
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo(
            (b.name ?? '').toLowerCase(),
          ),
        );
      schoolUsers.assignAll(list);
      _usersCache = _SchoolUsersCache(cachedAt: DateTime.now(), users: list);
    } catch (e) {
      debugPrint('Error loading school users: $e');
    } finally {
      isLoadingUsers.value = false;
    }
  }

  List<String> get academicYearOptions {
    final extras = <String>[
      for (final a in assets) a.effectiveAcademicYear,
      for (final r in receipts) r.academicYear,
      for (final o in opnames) o.academicYear,
      for (final d in disposals) d.academicYear,
    ];
    return FacilitySemesterHelper.generateAcademicYearOptions(
      extraYears: extras,
    );
  }

  FacilityRoomModel? findRoomByName(String locationName) {
    final clean = locationName.trim().toLowerCase();
    if (clean.isEmpty) return null;
    return rooms.firstWhereOrNull(
      (r) =>
          r.name.trim().toLowerCase() == clean ||
          r.code.trim().toLowerCase() == clean,
    );
  }

  // ===========================================================================
  // 2. COMPUTED ANALYTICS & FILTERS
  // ===========================================================================
  void _recomputeAll() {
    int total = 0, good = 0, minor = 0, heavy = 0, lost = 0;
    int avail = 0, borrowed = 0, maint = 0;
    double totalVal = 0.0;
    double lostVal = 0.0;

    final Set<String> locs = {
      for (final r in rooms)
        if (r.name.trim().isNotEmpty) r.name.trim(),
    };
    final Map<String, FacilityCategorySummary> catSumMap = {};
    final Set<String> semKeySet = {
      FacilitySemesterHelper.buildSemesterKey(
        FacilitySemesterHelper.currentAcademicYear(),
        FacilitySemesterHelper.currentSemester(),
      ),
    };

    for (final a in assets) {
      semKeySet.add(a.semesterKey);
      if (a.locationName.trim().isNotEmpty) locs.add(a.locationName.trim());
      if (a.status == 'disposed') continue;

      total += a.quantity;
      totalVal += (a.acquisitionPrice * a.quantity);
      lostVal += (a.acquisitionPrice * a.lostQty);

      good += a.goodQty;
      minor += a.damagedMinorQty;
      heavy += a.damagedHeavyQty;
      lost += a.lostQty;
      avail += a.availableQty;
      borrowed += a.borrowedQty;
      maint += a.maintenanceQty;

      final cid = a.categoryId.isNotEmpty ? a.categoryId : 'uncategorized';
      final cname = a.categoryName.isNotEmpty
          ? a.categoryName
          : AppHelper.translate('facility_uncategorized');
      final cs = catSumMap.putIfAbsent(
        cid,
        () => FacilityCategorySummary(categoryId: cid, categoryName: cname),
      );
      cs.count += a.quantity;
      cs.totalValue += (a.acquisitionPrice * a.quantity);
      cs.goodCount += a.goodQty;
      cs.damagedCount += (a.damagedMinorQty + a.damagedHeavyQty);
      cs.lostCount += a.lostQty;
    }

    // Rekap Buku Penerimaan Barang per Semester
    final String curSemKey = FacilitySemesterHelper.buildSemesterKey(
      FacilitySemesterHelper.currentAcademicYear(),
      FacilitySemesterHelper.currentSemester(),
    );
    int curSemUnits = 0;
    double curSemVal = 0.0;
    int activeRcvCount = 0;
    final Set<String> receiptAssetIds = {};
    final Map<String, FacilitySemesterReceiptSummary> semSumMap = {};

    for (final r in receipts) {
      if (r.isReverted) continue;
      activeRcvCount++;
      receiptAssetIds.add(r.assetId);
      semKeySet.add(r.semesterKey);

      if (r.semesterKey == curSemKey) {
        curSemUnits += r.receivedQty;
        curSemVal += r.totalPrice;
      }

      final sum = semSumMap.putIfAbsent(
        r.semesterKey,
        () => FacilitySemesterReceiptSummary(
          semesterKey: r.semesterKey,
          academicYear: r.academicYear,
          semester: r.semester,
        ),
      );
      sum.txCount++;
      sum.totalUnits += r.receivedQty;
      sum.totalValue += r.totalPrice;
    }

    // Jika ada aset lama yang belum memiliki entri di facility_receipts, ikut perhitungkan di ringkasan semester
    int unlinkedCount = 0;
    for (final a in assets) {
      if (!receiptAssetIds.contains(a.id) && a.status != 'disposed') {
        unlinkedCount++;
        final sum = semSumMap.putIfAbsent(
          a.semesterKey,
          () => FacilitySemesterReceiptSummary(
            semesterKey: a.semesterKey,
            academicYear: a.effectiveAcademicYear,
            semester: a.effectiveSemester,
          ),
        );
        sum.txCount++;
        sum.totalUnits += a.quantity;
        sum.totalValue += (a.acquisitionPrice * a.quantity);
        if (a.semesterKey == curSemKey) {
          curSemUnits += a.quantity;
          curSemVal += (a.acquisitionPrice * a.quantity);
        }
      }
    }

    for (final o in opnames) {
      semKeySet.add(o.semesterKey);
    }
    for (final d in disposals) {
      if (!d.isReverted) semKeySet.add(d.semesterKey);
    }

    double maintCost = 0.0;
    int activeSrv = 0;
    for (final m in maintenances) {
      if (m.status == 'in_progress') activeSrv++;
      maintCost += (m.status == 'completed' && m.actualCost > 0
          ? m.actualCost
          : m.estimatedCost);
    }

    int dispUnits = 0;
    double dispVal = 0.0;
    for (final d in disposals) {
      if (!d.isReverted) {
        dispUnits += d.disposedQty;
        dispVal += d.totalDisposedValue;
      }
    }

    kpiTotalAssets.value = total;
    kpiGoodCount.value = good;
    kpiMinorDamageCount.value = minor;
    kpiHeavyDamageCount.value = heavy;
    kpiLostCount.value = lost;
    kpiAvailableCount.value = avail;
    kpiBorrowedCount.value = borrowed;
    kpiMaintenanceCount.value = maint;
    kpiTransfersCount.value = logs
        .where((l) => l.actionType == 'move' && !l.isReverted)
        .length;
    kpiTotalAssetValue.value = totalVal;
    kpiLostAssetValue.value = lostVal;
    kpiOverdueLoansCount.value = loans.where((l) => l.isOverdue).length;
    kpiReturnedLoansCount.value = loans
        .where((l) => l.status == 'returned')
        .length;
    activeLoansList.assignAll(
      loans.where((l) => l.status == 'borrowed').toList(),
    );

    kpiActiveReceiptsCount.value = activeRcvCount;
    kpiCurrentSemReceivedUnits.value = curSemUnits;
    kpiCurrentSemReceivedValue.value = curSemVal;
    kpiActiveServiceTickets.value = activeSrv;
    kpiTotalMaintenanceCost.value = maintCost;
    kpiTotalDisposedUnits.value = dispUnits;
    kpiTotalDisposedValue.value = dispVal;
    unlinkedLegacyAssetCount.value = unlinkedCount;

    final sortedLocs = locs.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    uniqueLocations.assignAll(sortedLocs);

    final sortedCatSums = catSumMap.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    categorySummaries.assignAll(sortedCatSums);

    final sortedSemKeys = semKeySet.toList()..sort((a, b) => b.compareTo(a));
    availableSemesterKeys.assignAll(sortedSemKeys);

    final sortedSemSums = semSumMap.values.toList()
      ..sort((a, b) => b.semesterKey.compareTo(a.semesterKey));
    semesterReceiptSummaries.assignAll(sortedSemSums);

    final Set<String> monthSet = {DateFormat('yyyy-MM').format(DateTime.now())};
    for (final l in loans) {
      if (l.borrowedAtMs > 0) {
        monthSet.add(
          DateFormat('yyyy-MM')
              .format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs)),
        );
      }
    }
    final sortedMonths = monthSet.toList()..sort((a, b) => b.compareTo(a));
    availableLoanMonths.assignAll(sortedMonths);

    applyAssetFilters();
    applyReceiptFilters();
    applyTransferFilters();
    applyLoanFilters();
    applyReturnFilters();
    applyMaintenanceFilters();
    applyOpnameFilters();
    applyDisposalFilters();
    applyLogFilters();
    recomputeReportAnalytics();
  }

  void applyAssetFilters() {
    final q = searchQuery.value.trim().toLowerCase();
    final cat = selectedCategoryId.value;
    final cond = selectedConditionFilter.value;
    final st = selectedStatusFilter.value;
    final loc = selectedLocationFilter.value;
    final sem = selectedSemesterFilter.value;

    final res = assets.where((a) {
      // Secara default sembunyikan aset yang sudah dihapus penuh kecuali difilter status = 'disposed'
      if (st != 'disposed' && a.status == 'disposed') return false;
      if (cat != 'all' && a.categoryId != cat) return false;
      if (sem != 'all' && a.semesterKey != sem) return false;
      if (cond != 'all') {
        if (cond == 'lost' && a.lostQty <= 0 && a.condition != 'lost')
          return false;
        if (cond == 'minor_damage' &&
            a.damagedMinorQty <= 0 &&
            a.condition != 'minor_damage')
          return false;
        if (cond == 'heavy_damage' &&
            a.damagedHeavyQty <= 0 &&
            a.condition != 'heavy_damage')
          return false;
        if (cond == 'good' && a.goodQty <= 0 && a.condition != 'good')
          return false;
      }
      if (st != 'all') {
        if (st == 'available' && a.availableQty <= 0) return false;
        if (st == 'borrowed' && a.borrowedQty <= 0 && a.status != 'borrowed')
          return false;
        if (st == 'maintenance' &&
            a.maintenanceQty <= 0 &&
            a.damagedMinorQty <= 0 &&
            a.damagedHeavyQty <= 0 &&
            a.status != 'maintenance')
          return false;
        if (st == 'disposed' && a.status != 'disposed') return false;
      }
      if (loc != 'all' && a.locationName.trim() != loc) return false;
      if (q.isNotEmpty) {
        final hay =
            '${a.assetCode} ${a.itemCode} ${a.nup} ${a.name} ${a.brandModel} ${a.serialNumber} ${a.categoryName} ${a.locationName} ${a.supplierName} ${a.bastNumber} ${a.semesterLabel} ${a.currentBorrowerName}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    filteredAssets.assignAll(res);
  }

  void applyReceiptFilters() {
    final sf = receiptSemesterFilter.value;
    final ff = receiptFundingFilter.value;
    final mf = receiptModeFilter.value;
    final q =
        (receiptSearchQuery.value.trim().isNotEmpty
                ? receiptSearchQuery.value
                : searchQuery.value)
            .trim()
            .toLowerCase();

    final res = receipts.where((r) {
      if (r.isReverted) return false;
      if (sf != 'all' && r.semesterKey != sf) return false;
      if (ff != 'all' && r.fundingSource.toLowerCase() != ff.toLowerCase())
        return false;
      if (mf != 'all' && r.receiptMode != mf) return false;
      if (q.isNotEmpty) {
        final hay =
            '${r.receiptCode} ${r.bastNumber} ${r.assetCode} ${r.itemCode} ${r.assetName} ${r.supplierName} ${r.locationName} ${r.semesterLabel} ${r.receiverName}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    filteredReceipts.assignAll(res);
  }

  void setReceiptSearchQuery(String val) {
    receiptSearchQuery.value = val;
    applyReceiptFilters();
  }

  void resetReceiptFilters() {
    receiptSemesterFilter.value = 'all';
    receiptFundingFilter.value = 'all';
    receiptModeFilter.value = 'all';
    receiptSearchQuery.value = '';
    applyReceiptFilters();
  }

  void applyTransferFilters() {
    final q = searchQuery.value.trim().toLowerCase();
    final res = logs.where((l) {
      if (l.actionType != 'move') return false;
      if (q.isNotEmpty) {
        final hay =
            '${l.assetCode} ${l.assetName} ${l.fromLocation} ${l.toLocation} ${l.relatedUserName} ${l.actorName} ${l.notes}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredTransfers.assignAll(res);
  }

  void applyLoanFilters() {
    final lf = loanFilter.value;
    final mf = loanMonthFilter.value;
    final bt = loanBorrowerTypeFilter.value;
    final q =
        (loanSearchQuery.value.trim().isNotEmpty
                ? loanSearchQuery.value
                : searchQuery.value)
            .trim()
            .toLowerCase();

    final res = loans.where((l) {
      if (lf == 'borrowed' && l.status != 'borrowed') return false;
      if (lf == 'overdue' && !l.isOverdue) return false;
      if (lf == 'returned' && l.status != 'returned') return false;
      if (bt != 'all' && l.borrowerType != bt) return false;
      if (mf != 'all') {
        if (l.borrowedAtMs <= 0) return false;
        final ym = DateFormat('yyyy-MM')
            .format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs));
        if (ym != mf) return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${l.loanCode} ${l.returnCode} ${l.assetCode} ${l.itemCode} ${l.assetName} ${l.borrowerName} ${l.purpose} ${l.borrowerContact}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredLoans.assignAll(res);
  }

  void applyReturnFilters() {
    final mf = returnMonthFilter.value;
    final cf = returnConditionFilter.value;
    final q =
        (returnSearchQuery.value.trim().isNotEmpty
                ? returnSearchQuery.value
                : searchQuery.value)
            .trim()
            .toLowerCase();

    final res = loans.where((l) {
      if (l.status != 'returned') return false;
      if (cf == 'good' &&
          (l.returnedMinorDamageQty > 0 ||
              l.returnedHeavyDamageQty > 0 ||
              l.returnedLostQty > 0)) {
        return false;
      }
      if (cf == 'issue' &&
          l.returnedMinorDamageQty == 0 &&
          l.returnedHeavyDamageQty == 0 &&
          l.returnedLostQty == 0) {
        return false;
      }
      if (mf != 'all') {
        final refMs = l.returnedAtMs > 0 ? l.returnedAtMs : l.borrowedAtMs;
        if (refMs <= 0) return false;
        final ym = DateFormat('yyyy-MM')
            .format(DateTime.fromMillisecondsSinceEpoch(refMs));
        if (ym != mf) return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${l.returnCode} ${l.loanCode} ${l.assetCode} ${l.itemCode} ${l.assetName} ${l.borrowerName} ${l.returnNotes} ${l.returnOfficerName}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()..sort((a, b) => b.returnedAtMs.compareTo(a.returnedAtMs));
    filteredReturns.assignAll(res);
  }

  void applyMaintenanceFilters() {
    final sf = maintenanceStatusFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final res = maintenances.where((m) {
      if (sf != 'all' && m.status != sf) return false;
      if (q.isNotEmpty) {
        final hay =
            '${m.maintenanceCode} ${m.assetCode} ${m.assetName} ${m.vendorName} ${m.issueDescription} ${m.locationName}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredMaintenances.assignAll(res);
  }

  void applyOpnameFilters() {
    final sf = opnameSemesterFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final res = opnames.where((o) {
      if (sf != 'all' && o.semesterKey != sf) return false;
      if (q.isNotEmpty) {
        final hay =
            '${o.opnameCode} ${o.scopeLocation} ${o.auditorName} ${o.semesterLabel} ${o.notes}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredOpnames.assignAll(res);
  }

  void applyDisposalFilters() {
    final sf = disposalSemesterFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final res = disposals.where((d) {
      if (d.isReverted) return false;
      if (sf != 'all' && d.semesterKey != sf) return false;
      if (q.isNotEmpty) {
        final hay =
            '${d.disposalCode} ${d.skOrBaNumber} ${d.assetCode} ${d.assetName} ${d.locationName} ${d.approvedByName} ${d.notes}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredDisposals.assignAll(res);
  }

  void applyLogFilters() {
    final af = logActionFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final res = logs.where((l) {
      if (af != 'all' && l.actionType != af) return false;
      if (q.isNotEmpty) {
        final hay =
            '${l.referenceCode} ${l.assetCode} ${l.assetName} ${l.fromLocation} ${l.toLocation} ${l.relatedUserName} ${l.actorName} ${l.notes}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredLogs.assignAll(res);
  }

  void setLoanSearchQuery(String val) {
    loanSearchQuery.value = val;
    applyLoanFilters();
  }

  void resetLoanFilters() {
    loanFilter.value = 'borrowed';
    loanMonthFilter.value = 'all';
    loanBorrowerTypeFilter.value = 'all';
    loanSearchQuery.value = '';
    applyLoanFilters();
  }

  void setReturnSearchQuery(String val) {
    returnSearchQuery.value = val;
    applyReturnFilters();
  }

  void resetReturnFilters() {
    returnMonthFilter.value = 'all';
    returnConditionFilter.value = 'all';
    returnSearchQuery.value = '';
    applyReturnFilters();
  }

  String formatMonthKeyLabel(String ym) {
    final parts = ym.split('-');
    if (parts.length != 2) return ym;
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? 1;
    return DateFormat('MMM yyyy').format(DateTime(y, m, 1));
  }

  void previousReportMonth() {
    final cur = reportSelectedMonth.value;
    reportAllTime.value = false;
    reportSelectedMonth.value = DateTime(cur.year, cur.month - 1, 1);
    recomputeReportAnalytics();
  }

  void nextReportMonth() {
    final cur = reportSelectedMonth.value;
    reportAllTime.value = false;
    reportSelectedMonth.value = DateTime(cur.year, cur.month + 1, 1);
    recomputeReportAnalytics();
  }

  void setReportAllTime(bool val) {
    reportAllTime.value = val;
    recomputeReportAnalytics();
  }

  void recomputeReportAnalytics() {
    final bool allTime = reportAllTime.value;
    final DateTime sel = reportSelectedMonth.value;
    final int startMs = DateTime(sel.year, sel.month, 1).millisecondsSinceEpoch;
    final int endMs = DateTime(
      sel.year,
      sel.month + 1,
      1,
    ).millisecondsSinceEpoch;

    int bTx = 0,
        bUnits = 0,
        rTx = 0,
        rUnits = 0,
        activeUnits = 0,
        overdueUnits = 0;
    final Map<String, ({String name, int count, int units})> topMap = {};

    for (final l in loans) {
      final bool borrowedInPeriod =
          allTime || (l.borrowedAtMs >= startMs && l.borrowedAtMs < endMs);
      final bool returnedInPeriod =
          l.status == 'returned' &&
          l.returnedAtMs > 0 &&
          (allTime || (l.returnedAtMs >= startMs && l.returnedAtMs < endMs));

      if (borrowedInPeriod) {
        bTx++;
        bUnits += l.borrowedQty;
        if (l.status == 'borrowed') {
          activeUnits += l.borrowedQty;
          if (l.isOverdue) overdueUnits += l.borrowedQty;
        }
        final prev = topMap[l.assetCode];
        topMap[l.assetCode] = (
          name: l.assetName,
          count: (prev?.count ?? 0) + 1,
          units: (prev?.units ?? 0) + l.borrowedQty,
        );
      }
      if (returnedInPeriod) {
        rTx++;
        rUnits += l.borrowedQty;
      }
    }

    int moveCount = 0;
    for (final lg in logs) {
      if (lg.actionType == 'move' && !lg.isReverted) {
        if (allTime || (lg.timestampMs >= startMs && lg.timestampMs < endMs)) {
          moveCount += lg.affectedQty;
        }
      }
    }

    reportBorrowedTxCount.value = bTx;
    reportBorrowedUnits.value = bUnits;
    reportReturnedTxCount.value = rTx;
    reportReturnedUnits.value = rUnits;
    reportActiveLoanUnits.value = activeUnits;
    reportOverdueUnits.value = overdueUnits;
    reportTransfersInPeriod.value = moveCount;

    final topList =
        topMap.entries
            .map(
              (e) => FacilityTopBorrowedItem(
                assetCode: e.key,
                assetName: e.value.name,
                borrowCount: e.value.count,
                totalUnits: e.value.units,
              ),
            )
            .toList()
          ..sort((a, b) => b.totalUnits.compareTo(a.totalUnits));
    reportTopBorrowedAssets.assignAll(topList.take(5).toList());

    final List<FacilityChartPoint> series = [];
    if (!allTime) {
      final ranges = [
        (1, 7, 'W1'),
        (8, 14, 'W2'),
        (15, 21, 'W3'),
        (22, 31, 'W4'),
      ];
      for (final rg in ranges) {
        int wb = 0, wr = 0;
        for (final l in loans) {
          if (l.borrowedAtMs >= startMs && l.borrowedAtMs < endMs) {
            final d = DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs).day;
            if (d >= rg.$1 && d <= rg.$2) wb += l.borrowedQty;
          }
          if (l.status == 'returned' &&
              l.returnedAtMs >= startMs &&
              l.returnedAtMs < endMs) {
            final d = DateTime.fromMillisecondsSinceEpoch(l.returnedAtMs).day;
            if (d >= rg.$1 && d <= rg.$2) wr += l.borrowedQty;
          }
        }
        series.add(
          FacilityChartPoint(
            label: rg.$3,
            borrowedUnits: wb,
            returnedUnits: wr,
          ),
        );
      }
    } else {
      final now = DateTime.now();
      for (int i = 5; i >= 0; i--) {
        final mStart = DateTime(now.year, now.month - i, 1);
        final mEnd = DateTime(now.year, now.month - i + 1, 1);
        final sMs = mStart.millisecondsSinceEpoch;
        final eMs = mEnd.millisecondsSinceEpoch;
        int mb = 0, mr = 0;
        for (final l in loans) {
          if (l.borrowedAtMs >= sMs && l.borrowedAtMs < eMs)
            mb += l.borrowedQty;
          if (l.status == 'returned' &&
              l.returnedAtMs >= sMs &&
              l.returnedAtMs < eMs)
            mr += l.borrowedQty;
        }
        series.add(
          FacilityChartPoint(
            label: DateFormat('MMM').format(mStart),
            borrowedUnits: mb,
            returnedUnits: mr,
          ),
        );
      }
    }
    reportLoanChartSeries.assignAll(series);
  }

  void setSearchQuery(String val) {
    searchQuery.value = val;
    applyAssetFilters();
    applyReceiptFilters();
    applyTransferFilters();
    applyLoanFilters();
    applyReturnFilters();
    applyMaintenanceFilters();
    applyOpnameFilters();
    applyDisposalFilters();
    applyLogFilters();
  }

  // ===========================================================================
  // SMART SEARCH & CODE GENERATORS
  // ===========================================================================
  FacilityAssetModel? findAssetByScannedCode(String rawCode) {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;
    return assets.firstWhereOrNull(
      (a) =>
          a.assetCode.trim().toUpperCase() == clean ||
          (a.itemCode.trim().isNotEmpty &&
              a.itemCode.trim().toUpperCase() == clean) ||
          (a.serialNumber.trim().isNotEmpty &&
              a.serialNumber.trim().toUpperCase() == clean),
    );
  }

  FacilityLoanModel? findActiveLoanByCode(String rawCode) {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;
    return loans.firstWhereOrNull(
      (l) => l.status == 'borrowed' && l.loanCode.trim().toUpperCase() == clean,
    );
  }

  FacilityReceiptModel? findReceiptByCode(String rawCode) {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;
    return receipts.firstWhereOrNull(
      (r) => !r.isReverted && r.receiptCode.trim().toUpperCase() == clean,
    );
  }

  List<FacilityAssetModel> searchAssetsSmart(
    String query, {
    bool excludeDisposed = true,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return assets
        .where((a) {
          if (excludeDisposed && a.status == 'disposed') return false;
          final hay =
              '${a.assetCode} ${a.itemCode} ${a.name} ${a.brandModel} ${a.locationName} ${a.categoryName}'
                  .toLowerCase();
          return hay.contains(q);
        })
        .take(8)
        .toList();
  }

  List<FacilityLoanModel> searchActiveLoansSmart(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return loans
        .where((l) {
          if (l.status != 'borrowed') return false;
          final hay =
              '${l.loanCode} ${l.assetCode} ${l.itemCode} ${l.assetName} ${l.borrowerName}'
                  .toLowerCase();
          return hay.contains(q);
        })
        .take(8)
        .toList();
  }

  String _generateDailySeqCode(
    String prefixRoot,
    Iterable<String> existingCodes,
  ) {
    final dayPrefix =
        '$prefixRoot-${DateFormat('yyyyMMdd').format(DateTime.now())}-';
    int maxSeq = 0;
    for (final c in existingCodes) {
      if (c.toUpperCase().startsWith(dayPrefix)) {
        final parsed = int.tryParse(c.substring(dayPrefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$dayPrefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  String generateLoanCode() =>
      _generateDailySeqCode('LOAN', loans.map((l) => l.loanCode));
  String generateReturnCode() =>
      _generateDailySeqCode('RET', loans.map((l) => l.returnCode));
  String generateReceiptCode() =>
      _generateDailySeqCode('RCV', receipts.map((r) => r.receiptCode));
  String generateMaintenanceCode() =>
      _generateDailySeqCode('SRV', maintenances.map((m) => m.maintenanceCode));
  String generateOpnameCode() =>
      _generateDailySeqCode('SO', opnames.map((o) => o.opnameCode));
  String generateDisposalCode() =>
      _generateDailySeqCode('DSP', disposals.map((d) => d.disposalCode));

  String _deriveDominantCondition(int qty, int minor, int heavy, int lost) {
    if (qty <= 0) return 'good';
    final good = (qty - minor - heavy - lost).clamp(0, qty);
    if (good == qty) return 'good';
    if (lost >= qty) return 'lost';
    if (heavy > 0) return 'heavy_damage';
    if (minor > 0) return 'minor_damage';
    return 'good';
  }

  String _deriveAssetStatus(FacilityAssetModel a) {
    if (a.status == 'disposed') return 'disposed';
    if (a.availableQty > 0) return 'available';
    if (a.borrowedQty > 0) return 'borrowed';
    if (a.maintenanceQty > 0 || a.damagedHeavyQty > 0 || a.damagedMinorQty > 0)
      return 'maintenance';
    if (a.lostQty > 0) return 'lost';
    return 'disposed';
  }

  String generateNextAssetCode(
    String categoryCode, {
    int? year,
    Set<String> reservedCodes = const {},
  }) {
    final cleanCat = categoryCode.trim().isEmpty
        ? 'GEN'
        : categoryCode.trim().toUpperCase();
    final y = year ?? DateTime.now().year;
    final prefix = 'INV-$cleanCat-$y-';
    int maxSeq = 0;
    for (final a in assets) {
      if (a.assetCode.toUpperCase().startsWith(prefix)) {
        final parsed = int.tryParse(a.assetCode.substring(prefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    for (final r in reservedCodes) {
      if (r.toUpperCase().startsWith(prefix)) {
        final parsed = int.tryParse(r.substring(prefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  String generateNextItemCode(
    String categoryCode, {
    Set<String> reservedCodes = const {},
  }) {
    final cleanCat = categoryCode.trim().isEmpty
        ? 'GEN'
        : categoryCode.trim().toUpperCase();
    final prefix = 'BRG-$cleanCat-';
    int maxSeq = 0;
    for (final a in assets) {
      if (a.itemCode.toUpperCase().startsWith(prefix)) {
        final parsed = int.tryParse(a.itemCode.substring(prefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    for (final r in reservedCodes) {
      if (r.toUpperCase().startsWith(prefix)) {
        final parsed = int.tryParse(r.substring(prefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(3, '0')}';
  }

  Future<List<String>> uploadFacilityPhotos({
    required List<XFile> files,
    required String folder,
    int maxPhotos = 5,
  }) async {
    if (files.isEmpty) return const [];
    final limited = files.take(maxPhotos).toList();
    isUploadingPhotos.value = true;
    try {
      final sid = (dbRefs.schoolId.value ?? 'default').trim();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final futures = <Future<String?>>[];
      for (int i = 0; i < limited.length; i++) {
        final f = limited[i];
        final uploadPath = '$sid/school_facility/$folder/${ts}_$i.jpg';
        futures.add(() async {
          final TaskSnapshot? snap = await StorageService.uploadFile(
            file: f,
            path: uploadPath,
            contentType: 'image/jpeg',
          );
          if (snap != null) {
            return await snap.ref.getDownloadURL();
          }
          return null;
        }());
      }
      final results = await Future.wait(futures);
      return results
          .whereType<String>()
          .where((u) => u.trim().isNotEmpty)
          .toList();
    } finally {
      isUploadingPhotos.value = false;
    }
  }

  // ===========================================================================
  // 3A. CATEGORY (JENIS BARANG) CRUD (100% BUATAN PENGGUNA)
  // ===========================================================================
  Future<FacilityCategoryModel?> saveCategory({
    required BuildContext context,
    FacilityCategoryModel? existing,
    required String code,
    required String name,
    required String description,
    String colorHex = '#5B8DEF',
  }) async {
    if (name.trim().isEmpty || code.trim().isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      }
      return null;
    }
    if (isSaving.value) return null;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final docRef = existing != null
          ? dbRefs.facilityCategoriesRef.doc(existing.id)
          : dbRefs.facilityCategoriesRef.doc();
      final model = FacilityCategoryModel(
        id: docRef.id,
        code: code.trim().toUpperCase(),
        name: name.trim(),
        description: description.trim(),
        colorHex: colorHex,
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );
      await docRef.set(model.toFirestore(), SetOptions(merge: true));

      final idx = categories.indexWhere((c) => c.id == model.id);
      if (idx >= 0) {
        categories[idx] = model;
      } else {
        categories.add(model);
      }
      categories.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      _syncHubCache();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_category_saved'),
        );
      }
      return model;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteCategory(
    FacilityCategoryModel cat,
    BuildContext context,
  ) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      await dbRefs.facilityCategoriesRef.doc(cat.id).delete();
      categories.removeWhere((c) => c.id == cat.id);
      _syncHubCache();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_category_deleted'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 3B. FUNDING SOURCES (SUMBER DANA) CRUD (100% BUATAN PENGGUNA)
  // ===========================================================================
  String _slugifyFundingCode(String rawName) {
    final clean = rawName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return clean.isNotEmpty
        ? clean
        : 'src_${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<FacilityFundingSourceModel?> saveFundingSource({
    required BuildContext context,
    FacilityFundingSourceModel? existing,
    required String name,
    String code = '',
    String description = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      }
      return null;
    }
    if (isSaving.value) return null;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final resolvedCode = code.trim().isNotEmpty
          ? _slugifyFundingCode(code)
          : (existing != null ? existing.code : _slugifyFundingCode(cleanName));
      final docRef = existing != null
          ? _fundingSourcesRef.doc(existing.id)
          : _fundingSourcesRef.doc();

      final model = FacilityFundingSourceModel(
        id: docRef.id,
        code: resolvedCode,
        name: cleanName,
        description: description.trim(),
        isDefault: false,
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );
      await docRef.set(model.toFirestore(), SetOptions(merge: true));

      final idx = fundingSources.indexWhere((f) => f.id == model.id);
      if (idx >= 0) {
        fundingSources[idx] = model;
      } else {
        fundingSources.add(model);
      }
      fundingSources.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      _syncHubCache();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_funding_source_saved'),
        );
      }
      return model;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteFundingSource(
    FacilityFundingSourceModel item,
    BuildContext context,
  ) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      await _fundingSourcesRef.doc(item.id).delete();
      fundingSources.removeWhere((f) => f.id == item.id);
      _syncHubCache();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_funding_source_deleted'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 3C. MASTER RUANGAN / GEDUNG & PJ RUANGAN CRUD (100% BUATAN PENGGUNA)
  // ===========================================================================
  Future<FacilityRoomModel?> saveRoom({
    required BuildContext context,
    FacilityRoomModel? existing,
    required String code,
    required String name,
    String buildingName = '',
    String roomType = 'classroom',
    String picUserId = '',
    String picName = '',
    String picNip = '',
    int capacity = 0,
    String condition = 'good',
    String notes = '',
  }) async {
    if (name.trim().isEmpty || code.trim().isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      }
      return null;
    }
    if (isSaving.value) return null;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final docRef = existing != null
          ? _roomsRef.doc(existing.id)
          : _roomsRef.doc();
      final model = FacilityRoomModel(
        id: docRef.id,
        code: code.trim().toUpperCase(),
        name: name.trim(),
        buildingName: buildingName.trim(),
        roomType: roomType,
        picUserId: picUserId,
        picName: picName.trim(),
        picNip: picNip.trim(),
        capacity: capacity < 0 ? 0 : capacity,
        condition: condition,
        notes: notes.trim(),
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );
      await docRef.set(model.toFirestore(), SetOptions(merge: true));

      final idx = rooms.indexWhere((r) => r.id == model.id);
      if (idx >= 0) {
        rooms[idx] = model;
      } else {
        rooms.add(model);
      }
      rooms.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_room_saved'),
        );
      }
      return model;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteRoom(FacilityRoomModel room, BuildContext context) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      await _roomsRef.doc(room.id).delete();
      rooms.removeWhere((r) => r.id == room.id);
      _syncHubCache();
      _recomputeAll();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_room_deleted'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 4. BUKU PENERIMAAN BARANG PER SEMESTER (BAST MASUK) & ASSET CRUD
  // ===========================================================================
  Future<void> _recordMovementLog(FacilityMovementLogModel log) async {
    await dbRefs.facilityLogsRef.doc(log.id).set(log.toFirestore());
    logs.insert(0, log);
    if (logs.length > 250) {
      logs.removeRange(250, logs.length);
    }
  }

  /// Catat Penerimaan Barang Resmi per Semester (Mode: Barang Baru atau Restock Barang Lama)
  Future<FacilityReceiptModel?> receiveGoods({
    required BuildContext context,
    required String receiptMode, // 'new_asset' | 'restock'
    FacilityAssetModel? targetAssetForRestock,
    required String academicYear,
    required int semester,
    required int receivedAtMs,
    String bastNumber = '',
    required String fundingSource,
    String supplierName = '',
    String supplierContact = '',
    String receiverName = '',
    // Parameter Barang Baru (atau referensi restock)
    String assetCode = '',
    String itemCode = '',
    String nup = '',
    String name = '',
    String brandModel = '',
    String serialNumber = '',
    String categoryId = '',
    String categoryName = '',
    String locationName = '',
    required int receivedQty,
    int damagedOnArrivalQty = 0,
    String unit = 'Unit',
    required double unitPrice,
    String notes = '',
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return null;
    if (receivedQty <= 0) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return null;
    }
    if (receiptMode == 'restock' && targetAssetForRestock == null) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return null;
    }
    if (receiptMode == 'new_asset' &&
        (name.trim().isEmpty || locationName.trim().isEmpty)) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return null;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final cleanAy = FacilitySemesterHelper.normalizeAcademicYear(
        academicYear,
      );
      final cleanSem = semester == 2 ? 2 : 1;
      final rcvCode = generateReceiptCode();
      final int dmgQty = damagedOnArrivalQty.clamp(0, receivedQty);
      final int gdQty = (receivedQty - dmgQty).clamp(0, receivedQty);
      final cleanUnit = unit.trim().isNotEmpty ? unit.trim() : 'Unit';

      final uploadedPhotos = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/receipts',
        maxPhotos: 5,
      );

      final batch = FirebaseFirestore.instance.batch();
      final receiptDoc = _receiptsRef.doc();
      final logDoc = dbRefs.facilityLogsRef.doc();

      late FacilityAssetModel finalAsset;
      late Map<String, dynamic> revertMeta;

      if (receiptMode == 'restock' && targetAssetForRestock != null) {
        final src = targetAssetForRestock;
        final int nextQty = src.quantity + receivedQty;
        final int nextMinor = (src.damagedMinorQty + dmgQty).clamp(0, nextQty);
        final String nextCond = _deriveDominantCondition(
          nextQty,
          nextMinor,
          src.damagedHeavyQty,
          src.lostQty,
        );

        finalAsset = src.copyWith(
          quantity: nextQty,
          damagedMinorQty: nextMinor,
          condition: nextCond,
          acquisitionPrice: unitPrice > 0 ? unitPrice : src.acquisitionPrice,
          academicYear: cleanAy,
          acquisitionSemester: cleanSem,
          receivedAtMs: receivedAtMs,
          unit: cleanUnit,
          supplierName: supplierName.trim().isNotEmpty
              ? supplierName.trim()
              : src.supplierName,
          bastNumber: bastNumber.trim().isNotEmpty
              ? bastNumber.trim()
              : src.bastNumber,
          lastReceiptCode: rcvCode,
          imageUrl: src.imageUrl.isNotEmpty
              ? src.imageUrl
              : (uploadedPhotos.isNotEmpty ? uploadedPhotos.first : ''),
          imageUrls: uploadedPhotos.isNotEmpty
              ? [...src.allImageUrls, ...uploadedPhotos].take(5).toList()
              : src.allImageUrls,
          updatedAtMs: nowMs,
        );
        finalAsset = finalAsset.copyWith(
          status: _deriveAssetStatus(finalAsset),
        );

        batch.set(
          dbRefs.facilityAssetsRef.doc(finalAsset.id),
          finalAsset.toFirestore(),
          SetOptions(merge: true),
        );
        revertMeta = {
          'kind': 'receive_restock',
          'receiptId': receiptDoc.id,
          'assetBefore': src.toFirestore(),
        };
      } else {
        final assetDoc = dbRefs.facilityAssetsRef.doc();
        final matchedCat = categories.firstWhereOrNull(
          (c) => c.id == categoryId,
        );
        final catCode = matchedCat?.code ?? 'GEN';
        final acqYear = DateTime.fromMillisecondsSinceEpoch(receivedAtMs).year;
        final resolvedAssetCode = assetCode.trim().isNotEmpty
            ? assetCode.trim().toUpperCase()
            : generateNextAssetCode(catCode, year: acqYear);
        final resolvedItemCode = itemCode.trim().isNotEmpty
            ? itemCode.trim().toUpperCase()
            : generateNextItemCode(catCode);
        final initCond = _deriveDominantCondition(receivedQty, dmgQty, 0, 0);

        finalAsset = FacilityAssetModel(
          id: assetDoc.id,
          assetCode: resolvedAssetCode,
          itemCode: resolvedItemCode,
          nup: nup.trim(),
          name: name.trim(),
          brandModel: brandModel.trim(),
          serialNumber: serialNumber.trim(),
          categoryId: categoryId,
          categoryName: categoryName.trim().isNotEmpty
              ? categoryName.trim()
              : (matchedCat?.name ??
                    AppHelper.translate('facility_uncategorized')),
          locationName: locationName.trim(),
          fundingSource: fundingSource,
          acquisitionYear: acqYear,
          acquisitionPrice: unitPrice,
          academicYear: cleanAy,
          acquisitionSemester: cleanSem,
          receivedAtMs: receivedAtMs,
          unit: cleanUnit,
          supplierName: supplierName.trim(),
          bastNumber: bastNumber.trim(),
          lastReceiptCode: rcvCode,
          imageUrl: uploadedPhotos.isNotEmpty ? uploadedPhotos.first : '',
          imageUrls: uploadedPhotos,
          quantity: receivedQty,
          damagedMinorQty: dmgQty,
          condition: initCond,
          status: 'available',
          notes: notes.trim(),
          createdById: actorId,
          createdByName: actorName,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        batch.set(assetDoc, finalAsset.toFirestore());
        revertMeta = {
          'kind': 'receive_new',
          'receiptId': receiptDoc.id,
          'createdAssetId': finalAsset.id,
        };
      }

      final receipt = FacilityReceiptModel(
        id: receiptDoc.id,
        receiptCode: rcvCode,
        bastNumber: bastNumber.trim(),
        receiptMode: receiptMode,
        academicYear: cleanAy,
        semester: cleanSem,
        receivedAtMs: receivedAtMs,
        assetId: finalAsset.id,
        assetCode: finalAsset.assetCode,
        itemCode: finalAsset.itemCode,
        assetName: finalAsset.name,
        brandModel: finalAsset.brandModel,
        categoryId: finalAsset.categoryId,
        categoryName: finalAsset.categoryName,
        locationName: finalAsset.locationName,
        fundingSource: fundingSource,
        supplierName: supplierName.trim(),
        supplierContact: supplierContact.trim(),
        receivedQty: receivedQty,
        goodQty: gdQty,
        damagedQty: dmgQty,
        unit: cleanUnit,
        unitPrice: unitPrice,
        totalPrice: receivedQty * unitPrice,
        receiverName: receiverName.trim().isNotEmpty
            ? receiverName.trim()
            : actorName,
        notes: notes.trim(),
        evidenceImageUrls: uploadedPhotos,
        createdById: actorId,
        createdByName: actorName,
        createdAtMs: nowMs,
      );

      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: finalAsset.id,
        assetCode: finalAsset.assetCode,
        itemCode: finalAsset.itemCode,
        assetName: finalAsset.name,
        actionType: 'receive',
        affectedQty: receivedQty,
        referenceCode: rcvCode,
        fromLocation: supplierName.trim().isNotEmpty
            ? 'Penyedia: ${supplierName.trim()}'
            : 'Penerimaan Pengadaan',
        toLocation: finalAsset.locationName,
        toCondition: finalAsset.condition,
        toStatus: finalAsset.status,
        relatedUserName: receipt.receiverName,
        notes:
            '[$rcvCode | ${receipt.semesterShortLabel}] Terima $receivedQty $cleanUnit (${fundingLabel(fundingSource)})${bastNumber.trim().isNotEmpty ? " • BAST: ${bastNumber.trim()}" : ""}${notes.trim().isNotEmpty ? " - ${notes.trim()}" : ""}',
        evidenceImageUrls: uploadedPhotos,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: revertMeta,
      );

      batch.set(receiptDoc, receipt.toFirestore());
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      final idx = assets.indexWhere((a) => a.id == finalAsset.id);
      if (idx >= 0) {
        assets[idx] = finalAsset;
      } else {
        assets.add(finalAsset);
        assets.sort(
          (a, b) =>
              a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()),
        );
      }
      receipts.insert(0, receipt);
      logs.insert(0, logEntry);

      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate('facility_receipt_saved')} ($rcvCode)',
        );
      }
      return receipt;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Sinkronkan aset lama yang belum memiliki catatan di Buku Penerimaan Semester
  Future<void> syncLegacyAssetsToReceipts(BuildContext context) async {
    if (isSaving.value) return;
    final linkedIds = receipts
        .where((r) => !r.isReverted)
        .map((r) => r.assetId)
        .toSet();
    final targets = assets
        .where((a) => !linkedIds.contains(a.id) && a.status != 'disposed')
        .toList();
    if (targets.isEmpty) return;

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final List<FacilityReceiptModel> createdList = [];

      for (int start = 0; start < targets.length; start += 200) {
        final batch = FirebaseFirestore.instance.batch();
        final chunk = targets.skip(start).take(200);
        int seqOffset = 0;
        for (final a in chunk) {
          seqOffset++;
          final docRef = _receiptsRef.doc();
          final code =
              'RCV-INIT-${DateFormat('yyyyMMdd').format(DateTime.now())}-${(start + seqOffset).toString().padLeft(4, '0')}';
          final rMs = a.receivedAtMs > 0
              ? a.receivedAtMs
              : (a.createdAtMs > 0 ? a.createdAtMs : nowMs);
          final rec = FacilityReceiptModel(
            id: docRef.id,
            receiptCode: code,
            bastNumber: a.bastNumber,
            receiptMode: 'new_asset',
            academicYear: a.effectiveAcademicYear,
            semester: a.effectiveSemester,
            receivedAtMs: rMs,
            assetId: a.id,
            assetCode: a.assetCode,
            itemCode: a.itemCode,
            assetName: a.name,
            brandModel: a.brandModel,
            categoryId: a.categoryId,
            categoryName: a.categoryName,
            locationName: a.locationName,
            fundingSource: a.fundingSource,
            supplierName: a.supplierName,
            receivedQty: a.quantity,
            goodQty: a.goodQty,
            damagedQty: a.damagedMinorQty + a.damagedHeavyQty,
            unit: a.effectiveUnit,
            unitPrice: a.acquisitionPrice,
            totalPrice: a.acquisitionPrice * a.quantity,
            receiverName: a.createdByName.isNotEmpty
                ? a.createdByName
                : actorName,
            notes: 'Sinkronisasi buku penerimaan awal inventaris',
            evidenceImageUrls: a.allImageUrls,
            createdById: actorId,
            createdByName: actorName,
            createdAtMs: nowMs,
          );
          batch.set(docRef, rec.toFirestore());
          createdList.add(rec);
        }
        await batch.commit();
      }

      receipts.addAll(createdList);
      receipts.sort((a, b) => b.receivedAtMs.compareTo(a.receivedAtMs));
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${createdList.length} ${AppHelper.translate("facility_legacy_synced_success")}',
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> saveAsset({
    required BuildContext context,
    FacilityAssetModel? existing,
    required String assetCode,
    String itemCode = '',
    required String nup,
    required String name,
    required String brandModel,
    required String serialNumber,
    required String categoryId,
    required String categoryName,
    required String locationName,
    required String fundingSource,
    required int acquisitionYear,
    required double acquisitionPrice,
    required int quantity,
    required String condition,
    required String status,
    required String notes,
    String? academicYear,
    int? acquisitionSemester,
    int? receivedAtMs,
    String unit = 'Unit',
    String supplierName = '',
    String bastNumber = '',
    List<String> existingImageUrls = const [],
    List<XFile> newImageFiles = const [],
  }) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final docRef = existing != null
          ? dbRefs.facilityAssetsRef.doc(existing.id)
          : dbRefs.facilityAssetsRef.doc();

      final uploadedUrls = await uploadFacilityPhotos(
        files: newImageFiles,
        folder: 'assets',
        maxPhotos: 5,
      );
      final List<String> finalImages = [
        ...existingImageUrls.where((u) => u.trim().isNotEmpty),
        ...uploadedUrls,
      ].take(5).toList();

      final int resolvedRcvMs = receivedAtMs ?? existing?.receivedAtMs ?? nowMs;
      final DateTime rcvDt = DateTime.fromMillisecondsSinceEpoch(resolvedRcvMs);
      final String resolvedAy =
          academicYear != null && academicYear.trim().isNotEmpty
          ? FacilitySemesterHelper.normalizeAcademicYear(
              academicYear,
              fallbackYear: acquisitionYear,
            )
          : (existing != null
                ? existing.effectiveAcademicYear
                : FacilitySemesterHelper.academicYearFromDate(rcvDt));
      final int resolvedSem =
          acquisitionSemester ??
          (existing != null
              ? existing.effectiveSemester
              : FacilitySemesterHelper.semesterFromDate(rcvDt));
      final String cleanUnit = unit.trim().isNotEmpty
          ? unit.trim()
          : (existing?.effectiveUnit ?? 'Unit');

      final bool isCreate = existing == null;
      final String initRcvCode = isCreate
          ? generateReceiptCode()
          : (existing.lastReceiptCode);

      final model = FacilityAssetModel(
        id: docRef.id,
        assetCode: assetCode.trim().toUpperCase(),
        itemCode: itemCode.trim().toUpperCase(),
        nup: nup.trim(),
        name: name.trim(),
        brandModel: brandModel.trim(),
        serialNumber: serialNumber.trim(),
        categoryId: categoryId,
        categoryName: categoryName.trim(),
        locationName: locationName.trim(),
        fundingSource: fundingSource,
        acquisitionYear: acquisitionYear,
        acquisitionPrice: acquisitionPrice,
        academicYear: resolvedAy,
        acquisitionSemester: resolvedSem,
        receivedAtMs: resolvedRcvMs,
        unit: cleanUnit,
        supplierName: supplierName.trim(),
        bastNumber: bastNumber.trim(),
        lastReceiptCode: initRcvCode,
        imageUrl: finalImages.isNotEmpty ? finalImages.first : '',
        imageUrls: finalImages,
        quantity: quantity <= 0 ? 1 : quantity,
        borrowedQty: existing?.borrowedQty ?? 0,
        damagedMinorQty:
            existing?.damagedMinorQty ??
            (condition == 'minor_damage' ? (quantity <= 0 ? 1 : quantity) : 0),
        damagedHeavyQty:
            existing?.damagedHeavyQty ??
            (condition == 'heavy_damage' ? (quantity <= 0 ? 1 : quantity) : 0),
        lostQty:
            existing?.lostQty ??
            (condition == 'lost' ? (quantity <= 0 ? 1 : quantity) : 0),
        maintenanceQty:
            existing?.maintenanceQty ??
            (status == 'maintenance' ? (quantity <= 0 ? 1 : quantity) : 0),
        disposedQty: existing?.disposedQty ?? 0,
        condition: condition,
        status: status,
        currentLoanId: existing?.currentLoanId ?? '',
        currentBorrowerName: existing?.currentBorrowerName ?? '',
        notes: notes.trim(),
        createdById: existing?.createdById.isNotEmpty == true
            ? existing!.createdById
            : actorId,
        createdByName: existing?.createdByName.isNotEmpty == true
            ? existing!.createdByName
            : actorName,
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(docRef, model.toFirestore(), SetOptions(merge: true));

      FacilityReceiptModel? autoReceipt;
      String? receiptDocId;
      if (isCreate) {
        final rDoc = _receiptsRef.doc();
        receiptDocId = rDoc.id;
        autoReceipt = FacilityReceiptModel(
          id: rDoc.id,
          receiptCode: initRcvCode,
          bastNumber: bastNumber.trim(),
          receiptMode: 'new_asset',
          academicYear: resolvedAy,
          semester: resolvedSem,
          receivedAtMs: resolvedRcvMs,
          assetId: model.id,
          assetCode: model.assetCode,
          itemCode: model.itemCode,
          assetName: model.name,
          brandModel: model.brandModel,
          categoryId: model.categoryId,
          categoryName: model.categoryName,
          locationName: model.locationName,
          fundingSource: model.fundingSource,
          supplierName: supplierName.trim(),
          receivedQty: model.quantity,
          goodQty: model.goodQty,
          damagedQty: model.damagedMinorQty + model.damagedHeavyQty,
          unit: cleanUnit,
          unitPrice: model.acquisitionPrice,
          totalPrice: model.acquisitionPrice * model.quantity,
          receiverName: actorName,
          notes: notes.trim(),
          evidenceImageUrls: finalImages,
          createdById: actorId,
          createdByName: actorName,
          createdAtMs: nowMs,
        );
        batch.set(rDoc, autoReceipt.toFirestore());
      }

      final bool locChanged =
          !isCreate &&
          existing.locationName.trim() != model.locationName.trim();
      final bool condChanged =
          !isCreate && existing.condition != model.condition;
      final String logAction = isCreate
          ? 'create'
          : (locChanged
                ? 'move'
                : (condChanged ? 'condition_change' : 'update'));

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: model.id,
        assetCode: model.assetCode,
        itemCode: model.itemCode,
        assetName: model.name,
        actionType: logAction,
        affectedQty: model.quantity,
        referenceCode: isCreate ? initRcvCode : '',
        fromLocation: existing?.locationName ?? '',
        toLocation: model.locationName,
        fromCondition: existing?.condition ?? '',
        toCondition: model.condition,
        fromStatus: existing?.status ?? '',
        toStatus: model.status,
        notes: isCreate
            ? 'Penambahan inventaris (${model.semesterShortLabel}) di ${model.locationName}'
            : (notes.trim().isNotEmpty
                  ? notes.trim()
                  : 'Pembaruan data inventaris'),
        evidenceImageUrls: uploadedUrls,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: isCreate
            ? {
                'kind': 'create',
                if (receiptDocId != null) 'receiptId': receiptDocId,
              }
            : {'kind': 'asset_snapshot', 'before': existing.toFirestore()},
      );
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      final idx = assets.indexWhere((a) => a.id == model.id);
      if (idx >= 0) {
        assets[idx] = model;
      } else {
        assets.add(model);
      }
      assets.sort(
        (a, b) =>
            a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()),
      );
      if (autoReceipt != null) receipts.insert(0, autoReceipt);
      logs.insert(0, logEntry);

      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_asset_saved'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 4B. TEMPLATE EXCEL & IMPORT MASSAL (BULK IMPORT)
  // ===========================================================================
  Future<void> downloadImportTemplateExcel(BuildContext context) async {
    if (isExportingExcel.value) return;
    isExportingExcel.value = true;
    try {
      final excel = excel_package.Excel.createExcel();
      final defaultSheetName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel[defaultSheetName];

      final headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.blue,
        fontColorHex: excel_package.ExcelColor.white,
      );

      final headers = [
        'Nama Barang *',
        'Kode Kategori',
        'Lokasi / Ruangan *',
        'Qty *',
        'Satuan',
        'Harga Satuan',
        'Sumber Dana',
        'Tahun Ajaran',
        'Semester (1/2)',
        'Merek / Tipe',
        'Kode Barang KIB',
        'No BAST / Faktur',
        'Penyedia / Vendor',
        'Kondisi',
        'Catatan',
      ];
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
        );
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }

      final curAy = FacilitySemesterHelper.currentAcademicYear();
      final curSem = '${FacilitySemesterHelper.currentSemester()}';
      final sampleCat = categories.isNotEmpty
          ? categories.first.code
          : 'KTG-01';
      final sampleRoom = rooms.isNotEmpty ? rooms.first.name : 'Ruang 01';
      final sampleFunding = fundingSources.isNotEmpty
          ? fundingSources.first.code
          : '';

      final sampleRows = [
        [
          'Contoh Barang 1',
          sampleCat,
          sampleRoom,
          '10',
          'Unit',
          '1500000',
          sampleFunding,
          curAy,
          curSem,
          'Merek / Tipe',
          '',
          'BAST/001',
          'Nama Penyedia',
          'good',
          '',
        ],
      ];
      for (int r = 0; r < sampleRows.length; r++) {
        for (int c = 0; c < sampleRows[r].length; c++) {
          sheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: c,
                  rowIndex: 1 + r,
                ),
              )
              .value = excel_package.TextCellValue(
            sampleRows[r][c],
          );
        }
      }

      final refSheet = excel['Referensi Kode'];
      final refHeaders = [
        'Kode Kategori',
        'Nama Kategori',
        'Ruangan Terdaftar',
        'Kode Sumber Dana',
        'Nama Sumber Dana',
      ];
      for (int c = 0; c < refHeaders.length; c++) {
        final cell = refSheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0),
        );
        cell.value = excel_package.TextCellValue(refHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      final maxRows = [
        categories.length,
        rooms.length,
        fundingSources.length,
      ].reduce(math.max);
      for (int i = 0; i < maxRows; i++) {
        if (i < categories.length) {
          refSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: 0,
                  rowIndex: 1 + i,
                ),
              )
              .value = excel_package.TextCellValue(
            categories[i].code,
          );
          refSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: 1,
                  rowIndex: 1 + i,
                ),
              )
              .value = excel_package.TextCellValue(
            categories[i].name,
          );
        }
        if (i < rooms.length) {
          refSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: 2,
                  rowIndex: 1 + i,
                ),
              )
              .value = excel_package.TextCellValue(
            rooms[i].name,
          );
        }
        if (i < fundingSources.length) {
          refSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: 3,
                  rowIndex: 1 + i,
                ),
              )
              .value = excel_package.TextCellValue(
            fundingSources[i].code,
          );
          refSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: 4,
                  rowIndex: 1 + i,
                ),
              )
              .value = excel_package.TextCellValue(
            fundingSources[i].name,
          );
        }
      }

      final bytes = excel.encode();
      if (bytes == null) throw Exception('Gagal membuat template Excel');
      final fileBytes = Uint8List.fromList(bytes);
      const fileName = 'Template_Import_Inventaris_SARPRAS';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_template_downloaded'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingExcel.value = false;
    }
  }

  /// Parsing cerdas data Copy-Paste langsung dari blok sel Excel / Google Sheets (TSV) maupun CSV
  List<FacilityBulkImportDraft> parseBulkClipboardText(
    String rawText, {
    required String defaultAcademicYear,
    required int defaultSemester,
  }) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return const [];

    final List<FacilityBulkImportDraft> drafts = [];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final List<String> cols = line.contains('\t')
          ? line.split('\t').map((s) => s.trim()).toList()
          : (line.contains(';')
                ? line.split(';').map((s) => s.trim()).toList()
                : line.split(',').map((s) => s.trim()).toList());

      if (cols.isEmpty) continue;
      final firstLower = cols[0].toLowerCase();
      if (i == 0 &&
          (firstLower.contains('nama barang') ||
              firstLower == 'nama' ||
              firstLower == 'name')) {
        continue; // Lewati baris header
      }

      final name = cols[0].trim();
      if (name.isEmpty) continue;

      final catCode = cols.length > 1 && cols[1].isNotEmpty
          ? cols[1].toUpperCase()
          : 'GEN';
      final loc = cols.length > 2 && cols[2].isNotEmpty
          ? cols[2]
          : (rooms.isNotEmpty ? rooms.first.name : '-');
      final qty =
          (cols.length > 3
              ? int.tryParse(cols[3].replaceAll(RegExp(r'[^0-9]'), ''))
              : null) ??
          1;
      final unit = cols.length > 4 && cols[4].isNotEmpty ? cols[4] : 'Unit';
      final price =
          (cols.length > 5
              ? double.tryParse(cols[5].replaceAll(RegExp(r'[^0-9.]'), ''))
              : null) ??
          0.0;
      final funding = cols.length > 6 && cols[6].isNotEmpty
          ? cols[6].toLowerCase()
          : (fundingSources.isNotEmpty ? fundingSources.first.code : '');
      final ay = cols.length > 7 && cols[7].isNotEmpty
          ? FacilitySemesterHelper.normalizeAcademicYear(cols[7])
          : defaultAcademicYear;
      final sem = cols.length > 8 && cols[8].isNotEmpty
          ? FacilitySemesterHelper.normalizeSemester(cols[8])
          : defaultSemester;
      final brand = cols.length > 9 ? cols[9] : '';
      final itemCode = cols.length > 10 ? cols[10] : '';
      final bast = cols.length > 11 ? cols[11] : '';
      final supplier = cols.length > 12 ? cols[12] : '';
      final rawCond = cols.length > 13 ? cols[13].toLowerCase() : 'good';
      final cond =
          (rawCond == 'minor_damage' ||
              rawCond == 'heavy_damage' ||
              rawCond == 'lost')
          ? rawCond
          : 'good';
      final notes = cols.length > 14 ? cols[14] : '';

      drafts.add(
        FacilityBulkImportDraft(
          name: name,
          categoryCode: catCode,
          locationName: loc,
          quantity: qty <= 0 ? 1 : qty,
          unit: unit,
          unitPrice: price,
          fundingSource: funding,
          academicYear: ay,
          semester: sem,
          brandModel: brand,
          itemCode: itemCode,
          bastNumber: bast,
          supplierName: supplier,
          condition: cond,
          notes: notes,
        ),
      );
    }
    return drafts;
  }

  Future<bool> bulkImportAssets({
    required BuildContext context,
    required List<FacilityBulkImportDraft> drafts,
  }) async {
    if (isSaving.value || drafts.isEmpty) return false;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';

      final Set<String> reservedAssetCodes = {};
      final Set<String> reservedItemCodes = {};
      final List<FacilityAssetModel> newAssets = [];
      final List<FacilityReceiptModel> newReceipts = [];

      // Chunk 150 item per WriteBatch (setiap item menulis 2 dokumen = 300 operasi, aman di bawah batas 500 Firestore)
      for (int start = 0; start < drafts.length; start += 150) {
        final batch = FirebaseFirestore.instance.batch();
        final chunk = drafts.skip(start).take(150).toList();

        for (int i = 0; i < chunk.length; i++) {
          final d = chunk[i];
          final matchedCat = categories.firstWhereOrNull(
            (c) =>
                c.code.toUpperCase() == d.categoryCode.toUpperCase() ||
                c.name.toLowerCase() == d.categoryCode.toLowerCase(),
          );
          final catCode =
              matchedCat?.code ??
              (d.categoryCode.isNotEmpty
                  ? d.categoryCode.toUpperCase()
                  : 'GEN');
          final acqYear =
              int.tryParse(d.academicYear.split('/').first) ??
              DateTime.now().year;

          final genAssetCode = generateNextAssetCode(
            catCode,
            year: acqYear,
            reservedCodes: reservedAssetCodes,
          );
          reservedAssetCodes.add(genAssetCode);
          final genItemCode = d.itemCode.trim().isNotEmpty
              ? d.itemCode.trim().toUpperCase()
              : generateNextItemCode(catCode, reservedCodes: reservedItemCodes);
          reservedItemCodes.add(genItemCode);

          final rcvCode =
              'RCV-${DateFormat('yyyyMMdd').format(DateTime.now())}-B${(start + i + 1).toString().padLeft(3, '0')}';
          final assetDoc = dbRefs.facilityAssetsRef.doc();
          final receiptDoc = _receiptsRef.doc();

          final asset = FacilityAssetModel(
            id: assetDoc.id,
            assetCode: genAssetCode,
            itemCode: genItemCode,
            name: d.name,
            brandModel: d.brandModel,
            categoryId: matchedCat?.id ?? '',
            categoryName: matchedCat?.name ?? d.categoryCode,
            locationName: d.locationName,
            fundingSource: d.fundingSource,
            acquisitionYear: acqYear,
            acquisitionPrice: d.unitPrice,
            academicYear: d.academicYear,
            acquisitionSemester: d.semester,
            receivedAtMs: nowMs,
            unit: d.unit,
            supplierName: d.supplierName,
            bastNumber: d.bastNumber,
            lastReceiptCode: rcvCode,
            quantity: d.quantity,
            damagedMinorQty: d.condition == 'minor_damage' ? d.quantity : 0,
            damagedHeavyQty: d.condition == 'heavy_damage' ? d.quantity : 0,
            lostQty: d.condition == 'lost' ? d.quantity : 0,
            condition: d.condition,
            status: 'available',
            notes: d.notes,
            createdById: actorId,
            createdByName: actorName,
            createdAtMs: nowMs,
            updatedAtMs: nowMs,
          );

          final receipt = FacilityReceiptModel(
            id: receiptDoc.id,
            receiptCode: rcvCode,
            bastNumber: d.bastNumber,
            receiptMode: 'bulk_import',
            academicYear: d.academicYear,
            semester: d.semester,
            receivedAtMs: nowMs,
            assetId: asset.id,
            assetCode: asset.assetCode,
            itemCode: asset.itemCode,
            assetName: asset.name,
            brandModel: asset.brandModel,
            categoryId: asset.categoryId,
            categoryName: asset.categoryName,
            locationName: asset.locationName,
            fundingSource: asset.fundingSource,
            supplierName: d.supplierName,
            receivedQty: asset.quantity,
            goodQty: asset.goodQty,
            damagedQty: asset.damagedMinorQty + asset.damagedHeavyQty,
            unit: asset.effectiveUnit,
            unitPrice: asset.acquisitionPrice,
            totalPrice: asset.acquisitionPrice * asset.quantity,
            receiverName: actorName,
            notes: d.notes.isNotEmpty
                ? d.notes
                : 'Import massal inventaris SARPRAS',
            createdById: actorId,
            createdByName: actorName,
            createdAtMs: nowMs,
          );

          batch.set(assetDoc, asset.toFirestore());
          batch.set(receiptDoc, receipt.toFirestore());
          newAssets.add(asset);
          newReceipts.add(receipt);
        }

        await batch.commit();
      }

      final totalUnitsImported = newAssets.fold<int>(
        0,
        (s, a) => s + a.quantity,
      );
      final logDoc = dbRefs.facilityLogsRef.doc();
      await _recordMovementLog(
        FacilityMovementLogModel(
          id: logDoc.id,
          assetId: newAssets.first.id,
          assetCode: 'IMPORT-${newAssets.length}',
          assetName: 'Import Massal (${newAssets.length} jenis barang)',
          actionType: 'bulk_import',
          affectedQty: totalUnitsImported,
          notes:
              'Import massal ${newAssets.length} jenis barang ($totalUnitsImported unit) ke inventaris & buku penerimaan',
          actorId: actorId,
          actorName: actorName,
          timestampMs: nowMs,
        ),
      );

      assets.addAll(newAssets);
      assets.sort(
        (a, b) =>
            a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()),
      );
      receipts.insertAll(0, newReceipts);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate("facility_bulk_import_success")} (${newAssets.length} / $totalUnitsImported)',
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 4C. PERPINDAHAN / MUTASI LOKASI BARANG
  // ===========================================================================
  Future<bool> transferAssetLocation({
    required BuildContext context,
    required FacilityAssetModel asset,
    required String destinationLocation,
    required String newCondition,
    required String newStatus,
    int? transferQty,
    String responsiblePerson = '',
    required String notes,
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return false;
    final cleanDest = destinationLocation.trim();
    if (cleanDest.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return false;
    }

    final int qtyToMove = transferQty ?? asset.quantity;
    if (qtyToMove <= 0 || qtyToMove > asset.quantity) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('facility_qty_exceeds_available')} (Max ${asset.availableQty}/${asset.quantity})',
        );
      }
      return false;
    }

    final bool locChanged =
        asset.locationName.trim().toLowerCase() != cleanDest.toLowerCase();
    final bool isPartialSplit = locChanged && qtyToMove < asset.quantity;

    if (isPartialSplit && qtyToMove > asset.availableQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('facility_qty_exceeds_available')} (${asset.availableQty}/${asset.quantity})',
        );
      }
      return false;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final uploadedEvidence = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/transfers',
        maxPhotos: 5,
      );

      if (isPartialSplit) {
        var updatedSource = asset.copyWith(
          quantity: asset.quantity - qtyToMove,
          updatedAtMs: nowMs,
        );
        updatedSource = updatedSource.copyWith(
          status: _deriveAssetStatus(updatedSource),
        );

        final matchedCat = categories.firstWhereOrNull(
          (c) => c.id == asset.categoryId,
        );
        final catCode = matchedCat?.code ?? 'GEN';
        final newCode = generateNextAssetCode(
          catCode,
          year: asset.acquisitionYear,
        );
        final destDoc = dbRefs.facilityAssetsRef.doc();

        var destAsset = FacilityAssetModel(
          id: destDoc.id,
          assetCode: newCode,
          itemCode: asset.itemCode,
          nup: asset.nup,
          name: asset.name,
          brandModel: asset.brandModel,
          serialNumber: asset.serialNumber,
          categoryId: asset.categoryId,
          categoryName: asset.categoryName,
          locationName: cleanDest,
          fundingSource: asset.fundingSource,
          acquisitionYear: asset.acquisitionYear,
          acquisitionPrice: asset.acquisitionPrice,
          academicYear: asset.effectiveAcademicYear,
          acquisitionSemester: asset.effectiveSemester,
          receivedAtMs: asset.receivedAtMs,
          unit: asset.effectiveUnit,
          supplierName: asset.supplierName,
          bastNumber: asset.bastNumber,
          lastReceiptCode: asset.lastReceiptCode,
          imageUrl: asset.imageUrl,
          imageUrls: asset.imageUrls,
          quantity: qtyToMove,
          borrowedQty: 0,
          damagedMinorQty: newCondition == 'minor_damage' ? qtyToMove : 0,
          damagedHeavyQty: newCondition == 'heavy_damage' ? qtyToMove : 0,
          lostQty: newCondition == 'lost' ? qtyToMove : 0,
          maintenanceQty: newStatus == 'maintenance' ? qtyToMove : 0,
          condition: newCondition,
          status: newStatus,
          notes: notes.trim().isNotEmpty
              ? 'Mutasi $qtyToMove ${asset.effectiveUnit} dari ${asset.assetCode} (${asset.locationName}) - ${notes.trim()}'
              : 'Mutasi $qtyToMove ${asset.effectiveUnit} dari ${asset.assetCode} (${asset.locationName})',
          createdById: actorId,
          createdByName: actorName,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        destAsset = destAsset.copyWith(status: _deriveAssetStatus(destAsset));

        final logDoc = dbRefs.facilityLogsRef.doc();
        final logEntry = FacilityMovementLogModel(
          id: logDoc.id,
          assetId: asset.id,
          assetCode: asset.assetCode,
          itemCode: asset.itemCode,
          assetName: asset.name,
          actionType: 'move',
          affectedQty: qtyToMove,
          referenceCode: destAsset.assetCode,
          fromLocation: asset.locationName,
          toLocation: cleanDest,
          fromCondition: asset.condition,
          toCondition: newCondition,
          fromStatus: asset.status,
          toStatus: destAsset.status,
          relatedUserName: responsiblePerson.trim(),
          notes:
              'Mutasi $qtyToMove/${asset.quantity} ${asset.effectiveUnit} dari ${asset.locationName} ke $cleanDest (Kode baru: ${destAsset.assetCode})${notes.trim().isNotEmpty ? " - ${notes.trim()}" : ""}',
          evidenceImageUrls: uploadedEvidence,
          actorId: actorId,
          actorName: actorName,
          timestampMs: nowMs,
          revertData: {
            'kind': 'partial_transfer',
            'sourceBefore': asset.toFirestore(),
            'createdAssetId': destAsset.id,
            'transferQty': qtyToMove,
          },
        );

        final batch = FirebaseFirestore.instance.batch();
        batch.set(
          dbRefs.facilityAssetsRef.doc(updatedSource.id),
          updatedSource.toFirestore(),
          SetOptions(merge: true),
        );
        batch.set(destDoc, destAsset.toFirestore());
        batch.set(logDoc, logEntry.toFirestore());
        await batch.commit();

        final idx = assets.indexWhere((a) => a.id == asset.id);
        if (idx >= 0) assets[idx] = updatedSource;
        assets.add(destAsset);
        assets.sort(
          (a, b) =>
              a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()),
        );
        logs.insert(0, logEntry);
      } else {
        final updated = asset.copyWith(
          locationName: cleanDest,
          condition: newCondition,
          status: newStatus,
          updatedAtMs: nowMs,
        );
        await dbRefs.facilityAssetsRef
            .doc(asset.id)
            .set(updated.toFirestore(), SetOptions(merge: true));

        final String actionType = locChanged
            ? 'move'
            : (newStatus == 'maintenance'
                  ? 'maintenance'
                  : (newStatus == 'disposed' ? 'dispose' : 'condition_change'));

        final logDoc = dbRefs.facilityLogsRef.doc();
        await _recordMovementLog(
          FacilityMovementLogModel(
            id: logDoc.id,
            assetId: asset.id,
            assetCode: asset.assetCode,
            itemCode: asset.itemCode,
            assetName: asset.name,
            actionType: actionType,
            affectedQty: asset.quantity,
            fromLocation: asset.locationName,
            toLocation: cleanDest,
            fromCondition: asset.condition,
            toCondition: newCondition,
            fromStatus: asset.status,
            toStatus: newStatus,
            relatedUserName: responsiblePerson.trim(),
            notes: notes.trim().isNotEmpty
                ? notes.trim()
                : (locChanged
                      ? 'Perpindahan resmi ${asset.quantity} ${asset.effectiveUnit} dari ${asset.locationName} ke $cleanDest'
                      : 'Pembaruan kondisi/status barang'),
            evidenceImageUrls: uploadedEvidence,
            actorId: actorId,
            actorName: actorName,
            timestampMs: nowMs,
            revertData: {
              'kind': 'asset_snapshot',
              'before': asset.toFirestore(),
            },
          ),
        );

        final idx = assets.indexWhere((a) => a.id == asset.id);
        if (idx >= 0) assets[idx] = updated;
      }

      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_movement_saved'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Catat kerusakan / kehilangan / perbaikan cepat per-unit
  Future<bool> recordAssetDamage({
    required BuildContext context,
    required FacilityAssetModel asset,
    required String damageType,
    required int affectedQty,
    required String notes,
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return false;
    if (affectedQty <= 0) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return false;
    }

    int nextMinor = asset.damagedMinorQty;
    int nextHeavy = asset.damagedHeavyQty;
    int nextLost = asset.lostQty;
    int nextMaint = asset.maintenanceQty;

    if (damageType == 'found') {
      if (affectedQty > nextLost) {
        if (context.mounted)
          AppSnackbar.error(
            context,
            AppHelper.translate('facility_qty_exceeds_limit'),
          );
        return false;
      }
      nextLost -= affectedQty;
    } else if (damageType == 'repaired') {
      final int repairable = nextMinor + nextHeavy + nextMaint;
      if (affectedQty > repairable) {
        if (context.mounted)
          AppSnackbar.error(
            context,
            AppHelper.translate('facility_qty_exceeds_limit'),
          );
        return false;
      }
      int rem = affectedQty;
      final takeMaint = math.min(rem, nextMaint);
      nextMaint -= takeMaint;
      rem -= takeMaint;
      final takeMinor = math.min(rem, nextMinor);
      nextMinor -= takeMinor;
      rem -= takeMinor;
      final takeHeavy = math.min(rem, nextHeavy);
      nextHeavy -= takeHeavy;
    } else {
      if (affectedQty > asset.availableQty) {
        if (context.mounted)
          AppSnackbar.error(
            context,
            AppHelper.translate('facility_qty_exceeds_available'),
          );
        return false;
      }
      if (damageType == 'minor_damage') {
        nextMinor += affectedQty;
      } else if (damageType == 'heavy_damage') {
        nextHeavy += affectedQty;
      } else if (damageType == 'lost') {
        nextLost += affectedQty;
      } else if (damageType == 'maintenance') {
        nextMaint += affectedQty;
      }
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';

      final uploadedEvidence = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/damage',
        maxPhotos: 5,
      );
      final nextCond = _deriveDominantCondition(
        asset.quantity,
        nextMinor,
        nextHeavy,
        nextLost,
      );
      var updated = asset.copyWith(
        damagedMinorQty: nextMinor.clamp(0, asset.quantity),
        damagedHeavyQty: nextHeavy.clamp(0, asset.quantity),
        lostQty: nextLost.clamp(0, asset.quantity),
        maintenanceQty: nextMaint.clamp(0, asset.quantity),
        condition: nextCond,
        updatedAtMs: nowMs,
      );
      updated = updated.copyWith(status: _deriveAssetStatus(updated));

      await dbRefs.facilityAssetsRef
          .doc(asset.id)
          .set(updated.toFirestore(), SetOptions(merge: true));

      final logDoc = dbRefs.facilityLogsRef.doc();
      await _recordMovementLog(
        FacilityMovementLogModel(
          id: logDoc.id,
          assetId: asset.id,
          assetCode: asset.assetCode,
          itemCode: asset.itemCode,
          assetName: asset.name,
          actionType: damageType == 'found'
              ? 'found'
              : (damageType == 'maintenance' ? 'maintenance' : 'damage'),
          affectedQty: affectedQty,
          fromLocation: asset.locationName,
          toLocation: asset.locationName,
          fromCondition: asset.condition,
          toCondition: (damageType == 'repaired' || damageType == 'found')
              ? 'good'
              : damageType,
          notes: notes.trim().isNotEmpty
              ? '$affectedQty ${asset.effectiveUnit} (${damageType == "found" ? "Ditemukan" : (damageType == "repaired" ? "Diperbaiki" : conditionLabel(damageType))}): ${notes.trim()}'
              : 'Pencatatan $affectedQty ${asset.effectiveUnit} ${damageType == "found" ? "ditemukan kembali" : (damageType == "repaired" ? "selesai diperbaiki" : conditionLabel(damageType))}',
          evidenceImageUrls: uploadedEvidence,
          actorId: actorId,
          actorName: actorName,
          timestampMs: nowMs,
          revertData: {
            'kind': 'damage_delta',
            'damageType': damageType,
            'deltaMinor': nextMinor - asset.damagedMinorQty,
            'deltaHeavy': nextHeavy - asset.damagedHeavyQty,
            'deltaLost': nextLost - asset.lostQty,
            'deltaMaint': nextMaint - asset.maintenanceQty,
            'prevCondition': asset.condition,
            'prevStatus': asset.status,
          },
        ),
      );

      final idx = assets.indexWhere((a) => a.id == asset.id);
      if (idx >= 0) assets[idx] = updated;
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_damage_recorded'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteAsset(
    FacilityAssetModel asset,
    BuildContext context,
  ) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await dbRefs.facilityAssetsRef.doc(asset.id).delete();

      final logDoc = dbRefs.facilityLogsRef.doc();
      await _recordMovementLog(
        FacilityMovementLogModel(
          id: logDoc.id,
          assetId: asset.id,
          assetCode: asset.assetCode,
          assetName: asset.name,
          actionType: 'dispose',
          fromLocation: asset.locationName,
          fromCondition: asset.condition,
          fromStatus: asset.status,
          toStatus: 'disposed',
          notes: 'Menghapus data barang dari daftar inventaris',
          actorId: currentUser?.id ?? 'unknown',
          actorName: currentUser?.name ?? 'Petugas SARPRAS',
          timestampMs: nowMs,
          revertData: {'kind': 'delete_asset', 'before': asset.toFirestore()},
        ),
      );

      assets.removeWhere((a) => a.id == asset.id);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_asset_deleted'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5. PEMINJAMAN & PENGEMBALIAN BARANG
  // ===========================================================================
  Future<FacilityLoanModel?> borrowAsset({
    required BuildContext context,
    required FacilityAssetModel asset,
    required int borrowQty,
    required String borrowerType,
    String borrowerUserId = '',
    required String borrowerName,
    String borrowerRole = '',
    String borrowerContact = '',
    required String purpose,
    int? dueAtMs,
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return null;
    if (borrowQty <= 0 || borrowQty > asset.availableQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('facility_qty_exceeds_available')} (${asset.availableQty}/${asset.quantity})',
        );
      }
      return null;
    }
    if (borrowerName.trim().isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return null;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final String loanCode = generateLoanCode();
      final uploadedEvidence = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/borrow',
        maxPhotos: 5,
      );

      final loanRef = dbRefs.facilityLoansRef.doc();
      final loan = FacilityLoanModel(
        id: loanRef.id,
        loanCode: loanCode,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        assetLocation: asset.locationName,
        assetImageUrl: asset.primaryImageUrl,
        borrowedQty: borrowQty,
        borrowerType: borrowerType,
        borrowerUserId: borrowerUserId,
        borrowerName: borrowerName.trim(),
        borrowerRole: borrowerRole.trim(),
        borrowerContact: borrowerContact.trim(),
        purpose: purpose.trim(),
        borrowedAtMs: nowMs,
        dueAtMs: dueAtMs ?? 0,
        status: 'borrowed',
        conditionBefore: asset.condition,
        borrowImageUrls: uploadedEvidence,
        officerId: actorId,
        officerName: actorName,
      );

      final int nextBorrowedQty = (asset.borrowedQty + borrowQty).clamp(
        0,
        asset.quantity,
      );
      var updatedAsset = asset.copyWith(
        borrowedQty: nextBorrowedQty,
        currentLoanId: loan.id,
        currentBorrowerName: nextBorrowedQty > borrowQty
            ? '${borrowerName.trim()} (+lainnya)'
            : borrowerName.trim(),
        updatedAtMs: nowMs,
      );
      updatedAsset = updatedAsset.copyWith(
        status: _deriveAssetStatus(updatedAsset),
      );

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        actionType: 'borrow',
        affectedQty: borrowQty,
        referenceCode: loanCode,
        fromLocation: asset.locationName,
        toLocation:
            'Dipinjam ($borrowQty ${asset.effectiveUnit}): ${borrowerName.trim()}',
        fromStatus: asset.status,
        toStatus: updatedAsset.status,
        relatedUserName: borrowerName.trim(),
        notes:
            '[$loanCode] Pinjam $borrowQty ${asset.effectiveUnit}${purpose.trim().isNotEmpty ? " - ${purpose.trim()}" : ""}',
        evidenceImageUrls: uploadedEvidence,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: {
          'kind': 'borrow',
          'loanId': loan.id,
          'borrowedQty': borrowQty,
        },
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(loanRef, loan.toFirestore());
      batch.set(
        dbRefs.facilityAssetsRef.doc(asset.id),
        updatedAsset.toFirestore(),
        SetOptions(merge: true),
      );
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      loans.insert(0, loan);
      logs.insert(0, logEntry);
      final idx = assets.indexWhere((a) => a.id == asset.id);
      if (idx >= 0) assets[idx] = updatedAsset;
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate('facility_borrow_success')} ($loanCode)',
        );
      }
      return loan;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<FacilityLoanModel?> returnLoan({
    required BuildContext context,
    required FacilityLoanModel loan,
    required int returnedGoodQty,
    required int returnedMinorDamageQty,
    required int returnedHeavyDamageQty,
    required int returnedLostQty,
    required String returnNotes,
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return null;
    final int sumReturned =
        returnedGoodQty +
        returnedMinorDamageQty +
        returnedHeavyDamageQty +
        returnedLostQty;
    if (sumReturned != loan.borrowedQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('facility_return_qty_mismatch')} ($sumReturned / ${loan.borrowedQty})',
        );
      }
      return null;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final String retCode = generateReturnCode();
      final uploadedEvidence = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/return',
        maxPhotos: 5,
      );

      final String dominantAfter = returnedLostQty > 0
          ? 'lost'
          : (returnedHeavyDamageQty > 0
                ? 'heavy_damage'
                : (returnedMinorDamageQty > 0 ? 'minor_damage' : 'good'));

      final updatedLoan = loan.copyWith(
        returnCode: retCode,
        returnedGoodQty: returnedGoodQty,
        returnedMinorDamageQty: returnedMinorDamageQty,
        returnedHeavyDamageQty: returnedHeavyDamageQty,
        returnedLostQty: returnedLostQty,
        returnedAtMs: nowMs,
        status: 'returned',
        conditionAfter: dominantAfter,
        returnNotes: returnNotes.trim(),
        returnImageUrls: uploadedEvidence,
        returnOfficerName: actorName,
      );

      final assetIdx = assets.indexWhere((a) => a.id == loan.assetId);
      final FacilityAssetModel? targetAsset = assetIdx >= 0
          ? assets[assetIdx]
          : null;

      FacilityAssetModel? updatedAsset;
      if (targetAsset != null) {
        final int nextBorrowed = (targetAsset.borrowedQty - loan.borrowedQty)
            .clamp(0, targetAsset.quantity);
        final int nextMinor =
            (targetAsset.damagedMinorQty + returnedMinorDamageQty).clamp(
              0,
              targetAsset.quantity,
            );
        final int nextHeavy =
            (targetAsset.damagedHeavyQty + returnedHeavyDamageQty).clamp(
              0,
              targetAsset.quantity,
            );
        final int nextLost = (targetAsset.lostQty + returnedLostQty).clamp(
          0,
          targetAsset.quantity,
        );
        final String nextCond = _deriveDominantCondition(
          targetAsset.quantity,
          nextMinor,
          nextHeavy,
          nextLost,
        );
        final otherLoan = loans.firstWhereOrNull(
          (l) =>
              l.assetId == targetAsset.id &&
              l.id != loan.id &&
              l.status == 'borrowed',
        );

        updatedAsset = targetAsset.copyWith(
          borrowedQty: nextBorrowed,
          damagedMinorQty: nextMinor,
          damagedHeavyQty: nextHeavy,
          lostQty: nextLost,
          condition: nextCond,
          currentLoanId: otherLoan?.id ?? '',
          currentBorrowerName: otherLoan?.borrowerName ?? '',
          updatedAtMs: nowMs,
        );
        updatedAsset = updatedAsset.copyWith(
          status: _deriveAssetStatus(updatedAsset),
        );
      }

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: loan.assetId,
        assetCode: loan.assetCode,
        itemCode: loan.itemCode,
        assetName: loan.assetName,
        actionType: 'return',
        affectedQty: loan.borrowedQty,
        referenceCode: retCode,
        fromLocation: 'Dipinjam: ${loan.borrowerName}',
        toLocation: targetAsset?.locationName ?? loan.assetLocation,
        fromCondition: loan.conditionBefore,
        toCondition: dominantAfter,
        fromStatus: 'borrowed',
        toStatus: updatedAsset?.status ?? 'available',
        relatedUserName: loan.borrowerName,
        notes:
            '[$retCode | Ref ${loan.loanCode}] Kembali ${loan.borrowedQty} unit (Baik:$returnedGoodQty, R.Ringan:$returnedMinorDamageQty, R.Berat:$returnedHeavyDamageQty, Hilang:$returnedLostQty)${returnNotes.trim().isNotEmpty ? " - ${returnNotes.trim()}" : ""}',
        evidenceImageUrls: uploadedEvidence,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: {
          'kind': 'return',
          'loanId': loan.id,
          'loanBefore': loan.toFirestore(),
          'borrowedQty': loan.borrowedQty,
          'returnedMinor': returnedMinorDamageQty,
          'returnedHeavy': returnedHeavyDamageQty,
          'returnedLost': returnedLostQty,
        },
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(
        dbRefs.facilityLoansRef.doc(loan.id),
        updatedLoan.toFirestore(),
        SetOptions(merge: true),
      );
      if (updatedAsset != null) {
        batch.set(
          dbRefs.facilityAssetsRef.doc(updatedAsset.id),
          updatedAsset.toFirestore(),
          SetOptions(merge: true),
        );
        assets[assetIdx] = updatedAsset;
      }
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      final lIdx = loans.indexWhere((l) => l.id == loan.id);
      if (lIdx >= 0) loans[lIdx] = updatedLoan;
      logs.insert(0, logEntry);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate('facility_return_success')} ($retCode)',
        );
      }
      return updatedLoan;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5B. PEMELIHARAAN / SERVIS BERKALA & BIAYA PERBAIKAN
  // ===========================================================================
  Future<FacilityMaintenanceModel?> createMaintenanceTicket({
    required BuildContext context,
    required FacilityAssetModel asset,
    required int servicedQty,
    required String sourcePool, // 'damaged' | 'available'
    required String issueDescription,
    String vendorName = '',
    String vendorContact = '',
    String fundingSource = '',
    double estimatedCost = 0,
    int? estimatedDoneAtMs,
    int? nextScheduleAtMs,
    List<XFile> beforePhotos = const [],
  }) async {
    if (isSaving.value || servicedQty <= 0) return null;

    final int damagedPool = asset.damagedMinorQty + asset.damagedHeavyQty;
    int takeMinor = 0, takeHeavy = 0, takeGood = 0;

    if (sourcePool == 'damaged') {
      if (servicedQty > damagedPool) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${AppHelper.translate("facility_qty_exceeds_limit")} ($damagedPool)',
          );
        }
        return null;
      }
      takeMinor = math.min(servicedQty, asset.damagedMinorQty);
      takeHeavy = servicedQty - takeMinor;
    } else {
      if (servicedQty > asset.availableQty) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${AppHelper.translate("facility_qty_exceeds_available")} (${asset.availableQty})',
          );
        }
        return null;
      }
      takeGood = servicedQty;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final nowDt = DateTime.now();
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final srvCode = generateMaintenanceCode();

      final uploadedPhotos = await uploadFacilityPhotos(
        files: beforePhotos,
        folder: 'transactions/maintenance',
        maxPhotos: 5,
      );

      final int nextMinor = (asset.damagedMinorQty - takeMinor).clamp(
        0,
        asset.quantity,
      );
      final int nextHeavy = (asset.damagedHeavyQty - takeHeavy).clamp(
        0,
        asset.quantity,
      );
      final int nextMaint = (asset.maintenanceQty + servicedQty).clamp(
        0,
        asset.quantity,
      );
      final String nextCond = _deriveDominantCondition(
        asset.quantity,
        nextMinor,
        nextHeavy,
        asset.lostQty,
      );

      var updatedAsset = asset.copyWith(
        damagedMinorQty: nextMinor,
        damagedHeavyQty: nextHeavy,
        maintenanceQty: nextMaint,
        condition: nextCond,
        updatedAtMs: nowMs,
      );
      updatedAsset = updatedAsset.copyWith(
        status: _deriveAssetStatus(updatedAsset),
      );

      final docRef = _maintenancesRef.doc();
      final ticket = FacilityMaintenanceModel(
        id: docRef.id,
        maintenanceCode: srvCode,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        locationName: asset.locationName,
        academicYear: FacilitySemesterHelper.academicYearFromDate(nowDt),
        semester: FacilitySemesterHelper.semesterFromDate(nowDt),
        servicedQty: servicedQty,
        sourcePool: sourcePool,
        takenMinorQty: takeMinor,
        takenHeavyQty: takeHeavy,
        takenGoodQty: takeGood,
        issueDescription: issueDescription.trim(),
        vendorName: vendorName.trim(),
        vendorContact: vendorContact.trim(),
        fundingSource: fundingSource,
        estimatedCost: estimatedCost,
        startedAtMs: nowMs,
        estimatedDoneAtMs: estimatedDoneAtMs ?? 0,
        nextScheduleAtMs: nextScheduleAtMs ?? 0,
        status: 'in_progress',
        beforeImageUrls: uploadedPhotos,
        officerId: actorId,
        officerName: actorName,
      );

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        actionType: 'maintenance',
        affectedQty: servicedQty,
        referenceCode: srvCode,
        fromLocation: asset.locationName,
        toLocation: vendorName.trim().isNotEmpty
            ? 'Servis: ${vendorName.trim()}'
            : 'Dalam Pemeliharaan',
        fromCondition: asset.condition,
        toCondition: 'maintenance',
        relatedUserName: vendorName.trim(),
        notes:
            '[$srvCode] Masuk servis $servicedQty ${asset.effectiveUnit}: ${issueDescription.trim()}',
        evidenceImageUrls: uploadedPhotos,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: {
          'kind': 'maintenance_start',
          'ticketId': ticket.id,
          'assetBefore': asset.toFirestore(),
        },
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(docRef, ticket.toFirestore());
      batch.set(
        dbRefs.facilityAssetsRef.doc(asset.id),
        updatedAsset.toFirestore(),
        SetOptions(merge: true),
      );
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      maintenances.insert(0, ticket);
      logs.insert(0, logEntry);
      final idx = assets.indexWhere((a) => a.id == asset.id);
      if (idx >= 0) assets[idx] = updatedAsset;
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate("facility_maintenance_saved")} ($srvCode)',
        );
      }
      return ticket;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> completeMaintenanceTicket({
    required BuildContext context,
    required FacilityMaintenanceModel ticket,
    required String resultCondition, // 'good' | 'heavy_damage'
    required double actualCost,
    required String resolutionNotes,
    int? nextScheduleAtMs,
    List<XFile> afterPhotos = const [],
  }) async {
    if (isSaving.value || ticket.status == 'completed') return false;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';

      final uploadedPhotos = await uploadFacilityPhotos(
        files: afterPhotos,
        folder: 'transactions/maintenance_done',
        maxPhotos: 5,
      );

      final updatedTicket = ticket.copyWith(
        actualCost: actualCost,
        completedAtMs: nowMs,
        nextScheduleAtMs: nextScheduleAtMs ?? ticket.nextScheduleAtMs,
        status: 'completed',
        resultCondition: resultCondition,
        resolutionNotes: resolutionNotes.trim(),
        afterImageUrls: uploadedPhotos,
      );

      final assetIdx = assets.indexWhere((a) => a.id == ticket.assetId);
      final FacilityAssetModel? currentAsset = assetIdx >= 0
          ? assets[assetIdx]
          : null;
      FacilityAssetModel? updatedAsset;

      if (currentAsset != null) {
        final int nextMaint = (currentAsset.maintenanceQty - ticket.servicedQty)
            .clamp(0, currentAsset.quantity);
        final int nextHeavy = resultCondition == 'heavy_damage'
            ? (currentAsset.damagedHeavyQty + ticket.servicedQty).clamp(
                0,
                currentAsset.quantity,
              )
            : currentAsset.damagedHeavyQty;
        final String nextCond = _deriveDominantCondition(
          currentAsset.quantity,
          currentAsset.damagedMinorQty,
          nextHeavy,
          currentAsset.lostQty,
        );
        updatedAsset = currentAsset.copyWith(
          maintenanceQty: nextMaint,
          damagedHeavyQty: nextHeavy,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        updatedAsset = updatedAsset.copyWith(
          status: _deriveAssetStatus(updatedAsset),
        );
      }

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: ticket.assetId,
        assetCode: ticket.assetCode,
        itemCode: ticket.itemCode,
        assetName: ticket.assetName,
        actionType: 'service_done',
        affectedQty: ticket.servicedQty,
        referenceCode: ticket.maintenanceCode,
        fromLocation: ticket.vendorName.isNotEmpty
            ? 'Servis: ${ticket.vendorName}'
            : 'Dalam Pemeliharaan',
        toLocation: ticket.locationName,
        fromCondition: 'maintenance',
        toCondition: resultCondition,
        relatedUserName: ticket.vendorName,
        notes:
            '[${ticket.maintenanceCode}] Selesai servis ${ticket.servicedQty} unit (${resultCondition == "good" ? "Kembali Baik" : "Tidak Dapat Diperbaiki"}) • Biaya: ${formatRupiah(actualCost)}${resolutionNotes.trim().isNotEmpty ? " - ${resolutionNotes.trim()}" : ""}',
        evidenceImageUrls: uploadedPhotos,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: {
          'kind': 'maintenance_done',
          'ticketId': ticket.id,
          'ticketBefore': ticket.toFirestore(),
          if (currentAsset != null) 'assetBefore': currentAsset.toFirestore(),
        },
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(
        _maintenancesRef.doc(ticket.id),
        updatedTicket.toFirestore(),
        SetOptions(merge: true),
      );
      if (updatedAsset != null) {
        batch.set(
          dbRefs.facilityAssetsRef.doc(updatedAsset.id),
          updatedAsset.toFirestore(),
          SetOptions(merge: true),
        );
        assets[assetIdx] = updatedAsset;
      }
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      final tIdx = maintenances.indexWhere((m) => m.id == ticket.id);
      if (tIdx >= 0) maintenances[tIdx] = updatedTicket;
      logs.insert(0, logEntry);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate("facility_maintenance_completed")} (${ticket.maintenanceCode})',
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5C. STOCK OPNAME / CEK FISIK BERKALA PER SEMESTER
  // ===========================================================================
  Future<FacilityStockOpnameModel?> saveStockOpname({
    required BuildContext context,
    required String academicYear,
    required int semester,
    required String scopeLocation,
    required int opnameDateMs,
    required bool autoAdjust,
    required List<FacilityStockOpnameItem> items,
    required String auditorName,
    String notes = '',
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value || items.isEmpty) return null;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final opCode = generateOpnameCode();

      final uploadedPhotos = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/opname',
        maxPhotos: 5,
      );

      int sysUnits = 0, physGood = 0, dmgLost = 0, diffCount = 0;
      for (final it in items) {
        sysUnits += it.systemQty;
        physGood += it.physicalGoodQty;
        dmgLost +=
            (it.physicalMinorDamageQty +
            it.physicalHeavyDamageQty +
            it.physicalLostQty);
        if (it.hasDiscrepancy) diffCount++;
      }

      final docRef = _opnamesRef.doc();
      final model = FacilityStockOpnameModel(
        id: docRef.id,
        opnameCode: opCode,
        academicYear: FacilitySemesterHelper.normalizeAcademicYear(
          academicYear,
        ),
        semester: semester == 2 ? 2 : 1,
        scopeLocation: scopeLocation,
        opnameDateMs: opnameDateMs,
        autoAdjusted: autoAdjust,
        totalAssetsChecked: items.length,
        totalSystemUnits: sysUnits,
        totalPhysicalGoodUnits: physGood,
        totalDamagedOrLostUnits: dmgLost,
        discrepancyAssetCount: diffCount,
        items: items,
        auditorName: auditorName.trim().isNotEmpty
            ? auditorName.trim()
            : actorName,
        notes: notes.trim(),
        evidenceImageUrls: uploadedPhotos,
        createdById: actorId,
        createdAtMs: nowMs,
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(docRef, model.toFirestore());

      if (autoAdjust) {
        for (final it in items) {
          if (!it.hasDiscrepancy) continue;
          final aIdx = assets.indexWhere((a) => a.id == it.assetId);
          if (aIdx < 0) continue;
          final curA = assets[aIdx];
          final int newTotal = math.max(1, it.totalAccountedQty);
          final int newMinor = it.physicalMinorDamageQty.clamp(0, newTotal);
          final int newHeavy = it.physicalHeavyDamageQty.clamp(0, newTotal);
          final int newLost = it.physicalLostQty.clamp(0, newTotal);
          final String nextCond = _deriveDominantCondition(
            newTotal,
            newMinor,
            newHeavy,
            newLost,
          );

          var adjusted = curA.copyWith(
            quantity: newTotal,
            damagedMinorQty: newMinor,
            damagedHeavyQty: newHeavy,
            lostQty: newLost,
            condition: nextCond,
            updatedAtMs: nowMs,
          );
          adjusted = adjusted.copyWith(status: _deriveAssetStatus(adjusted));
          batch.set(
            dbRefs.facilityAssetsRef.doc(adjusted.id),
            adjusted.toFirestore(),
            SetOptions(merge: true),
          );
          assets[aIdx] = adjusted;
        }
      }

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: items.first.assetId,
        assetCode: opCode,
        assetName:
            'Stock Opname (${scopeLocation == "all" ? "Semua Ruangan" : scopeLocation})',
        actionType: 'opname',
        affectedQty: sysUnits,
        referenceCode: opCode,
        toLocation: scopeLocation == 'all' ? 'Seluruh Sekolah' : scopeLocation,
        relatedUserName: model.auditorName,
        notes:
            '[$opCode | ${model.semesterShortLabel}] Audit ${items.length} jenis aset ($diffCount selisih)${autoAdjust ? " • Stok disesuaikan" : ""}',
        evidenceImageUrls: uploadedPhotos,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
      );
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      opnames.insert(0, model);
      logs.insert(0, logEntry);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate("facility_opname_saved")} ($opCode)',
        );
      }
      return model;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5D. BERITA ACARA PENGHAPUSAN ASET RESMI (DISPOSAL)
  // ===========================================================================
  Future<FacilityDisposalModel?> recordAssetDisposal({
    required BuildContext context,
    required FacilityAssetModel asset,
    required int disposedQty,
    required String academicYear,
    required int semester,
    required int disposedAtMs,
    String skOrBaNumber = '',
    required String reason,
    required String method,
    String approvedByName = '',
    String notes = '',
    List<XFile> evidencePhotos = const [],
  }) async {
    if (isSaving.value) return null;
    final int maxDisposable = (asset.quantity - asset.borrowedQty).clamp(
      0,
      asset.quantity,
    );
    if (disposedQty <= 0 || disposedQty > maxDisposable) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("facility_qty_exceeds_limit")} (1 - $maxDisposable)',
        );
      }
      return null;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final dspCode = generateDisposalCode();

      final uploadedPhotos = await uploadFacilityPhotos(
        files: evidencePhotos,
        folder: 'transactions/disposals',
        maxPhotos: 5,
      );

      late FacilityAssetModel updatedAsset;
      if (disposedQty >= asset.quantity) {
        updatedAsset = asset.copyWith(
          status: 'disposed',
          disposedQty: asset.disposedQty + disposedQty,
          updatedAtMs: nowMs,
        );
      } else {
        // Penghapusan sebagian: kurangi prioritas dari Rusak Berat -> Hilang -> Rusak Ringan -> Servis -> Baik
        int rem = disposedQty;
        int nextHeavy = asset.damagedHeavyQty;
        int nextLost = asset.lostQty;
        int nextMinor = asset.damagedMinorQty;
        int nextMaint = asset.maintenanceQty;

        final dHeavy = math.min(rem, nextHeavy);
        nextHeavy -= dHeavy;
        rem -= dHeavy;

        final dLost = math.min(rem, nextLost);
        nextLost -= dLost;
        rem -= dLost;

        final dMinor = math.min(rem, nextMinor);
        nextMinor -= dMinor;
        rem -= dMinor;

        final dMaint = math.min(rem, nextMaint);
        nextMaint -= dMaint;

        final int nextQty = (asset.quantity - disposedQty).clamp(
          1,
          asset.quantity,
        );
        final String nextCond = _deriveDominantCondition(
          nextQty,
          nextMinor,
          nextHeavy,
          nextLost,
        );

        updatedAsset = asset.copyWith(
          quantity: nextQty,
          damagedHeavyQty: nextHeavy.clamp(0, nextQty),
          lostQty: nextLost.clamp(0, nextQty),
          damagedMinorQty: nextMinor.clamp(0, nextQty),
          maintenanceQty: nextMaint.clamp(0, nextQty),
          disposedQty: asset.disposedQty + disposedQty,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        updatedAsset = updatedAsset.copyWith(
          status: _deriveAssetStatus(updatedAsset),
        );
      }

      final docRef = _disposalsRef.doc();
      final disposal = FacilityDisposalModel(
        id: docRef.id,
        disposalCode: dspCode,
        skOrBaNumber: skOrBaNumber.trim(),
        academicYear: FacilitySemesterHelper.normalizeAcademicYear(
          academicYear,
        ),
        semester: semester == 2 ? 2 : 1,
        disposedAtMs: disposedAtMs,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        categoryName: asset.categoryName,
        locationName: asset.locationName,
        disposedQty: disposedQty,
        unit: asset.effectiveUnit,
        unitPrice: asset.acquisitionPrice,
        totalDisposedValue: asset.acquisitionPrice * disposedQty,
        reason: reason,
        method: method,
        approvedByName: approvedByName.trim(),
        notes: notes.trim(),
        evidenceImageUrls: uploadedPhotos,
        officerId: actorId,
        officerName: actorName,
        createdAtMs: nowMs,
      );

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: asset.id,
        assetCode: asset.assetCode,
        itemCode: asset.itemCode,
        assetName: asset.name,
        actionType: 'dispose',
        affectedQty: disposedQty,
        referenceCode: dspCode,
        fromLocation: asset.locationName,
        toLocation: 'Dihapuskan (${disposalMethodLabel(method)})',
        fromCondition: asset.condition,
        toStatus: updatedAsset.status,
        relatedUserName: approvedByName.trim(),
        notes:
            '[$dspCode | ${disposal.semesterShortLabel}] Penghapusan $disposedQty ${asset.effectiveUnit} (${disposalReasonLabel(reason)})${skOrBaNumber.trim().isNotEmpty ? " • SK/BA: ${skOrBaNumber.trim()}" : ""}',
        evidenceImageUrls: uploadedPhotos,
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
        revertData: {
          'kind': 'disposal',
          'disposalId': disposal.id,
          'assetBefore': asset.toFirestore(),
        },
      );

      final batch = FirebaseFirestore.instance.batch();
      batch.set(docRef, disposal.toFirestore());
      batch.set(
        dbRefs.facilityAssetsRef.doc(asset.id),
        updatedAsset.toFirestore(),
        SetOptions(merge: true),
      );
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      final idx = assets.indexWhere((a) => a.id == asset.id);
      if (idx >= 0) assets[idx] = updatedAsset;
      disposals.insert(0, disposal);
      logs.insert(0, logEntry);
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          '${AppHelper.translate("facility_disposal_saved")} ($dspCode)',
        );
      }
      return disposal;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5E. UNDO / REVERT SEGALA AKTIVITAS DARI LOG (AUDIT-SAFE)
  // ===========================================================================
  Future<bool> revertLogAction(
    BuildContext context,
    FacilityMovementLogModel log,
  ) async {
    if (isSaving.value || !log.canRevert) return false;

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';

      final rd = log.revertData;
      final String kind = (rd['kind'] ?? '').toString();
      final batch = FirebaseFirestore.instance.batch();

      FacilityAssetModel? restoredAsset;
      bool deletedAsset = false;
      FacilityLoanModel? restoredLoan;
      String? deletedLoanId;

      final int existingAssetIdx = assets.indexWhere(
        (a) => a.id == log.assetId,
      );
      final FacilityAssetModel? currentAsset = existingAssetIdx >= 0
          ? assets[existingAssetIdx]
          : null;

      if (kind == 'create' ||
          kind == 'receive_new' ||
          (kind.isEmpty && log.actionType == 'create')) {
        if (currentAsset == null) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        if (currentAsset.borrowedQty > 0) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_cannot_active_loan'),
            );
          return false;
        }
        batch.delete(dbRefs.facilityAssetsRef.doc(currentAsset.id));
        final String rcvId = (rd['receiptId'] ?? '').toString();
        if (rcvId.isNotEmpty) {
          batch.set(_receiptsRef.doc(rcvId), {
            'is_reverted': true,
          }, SetOptions(merge: true));
          final rIdx = receipts.indexWhere((r) => r.id == rcvId);
          if (rIdx >= 0)
            receipts[rIdx] = receipts[rIdx].copyWith(isReverted: true);
        }
        deletedAsset = true;
      } else if (kind == 'receive_restock') {
        final rawBefore = rd['assetBefore'];
        final String rcvId = (rd['receiptId'] ?? '').toString();
        if (rawBefore is! Map) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
          SetOptions(merge: true),
        );
        if (rcvId.isNotEmpty) {
          batch.set(_receiptsRef.doc(rcvId), {
            'is_reverted': true,
          }, SetOptions(merge: true));
          final rIdx = receipts.indexWhere((r) => r.id == rcvId);
          if (rIdx >= 0)
            receipts[rIdx] = receipts[rIdx].copyWith(isReverted: true);
        }
      } else if (kind == 'maintenance_start') {
        final rawBefore = rd['assetBefore'];
        final String ticketId = (rd['ticketId'] ?? '').toString();
        if (rawBefore is Map) {
          restoredAsset = FacilityAssetModel.fromMap(
            Map<String, dynamic>.from(rawBefore),
            fallbackId: log.assetId,
          ).copyWith(updatedAtMs: nowMs);
          batch.set(
            dbRefs.facilityAssetsRef.doc(restoredAsset.id),
            restoredAsset.toFirestore(),
            SetOptions(merge: true),
          );
        }
        if (ticketId.isNotEmpty) {
          batch.delete(_maintenancesRef.doc(ticketId));
          maintenances.removeWhere((m) => m.id == ticketId);
        }
      } else if (kind == 'maintenance_done') {
        final rawTicketBefore = rd['ticketBefore'];
        final rawAssetBefore = rd['assetBefore'];
        final String ticketId = (rd['ticketId'] ?? '').toString();
        if (rawTicketBefore is Map && ticketId.isNotEmpty) {
          final restoredTicket = FacilityMaintenanceModel.fromMap(
            Map<String, dynamic>.from(rawTicketBefore),
            fallbackId: ticketId,
          );
          batch.set(
            _maintenancesRef.doc(ticketId),
            restoredTicket.toFirestore(),
            SetOptions(merge: true),
          );
          final tIdx = maintenances.indexWhere((m) => m.id == ticketId);
          if (tIdx >= 0) maintenances[tIdx] = restoredTicket;
        }
        if (rawAssetBefore is Map) {
          restoredAsset = FacilityAssetModel.fromMap(
            Map<String, dynamic>.from(rawAssetBefore),
            fallbackId: log.assetId,
          ).copyWith(updatedAtMs: nowMs);
          batch.set(
            dbRefs.facilityAssetsRef.doc(restoredAsset.id),
            restoredAsset.toFirestore(),
            SetOptions(merge: true),
          );
        }
      } else if (kind == 'disposal') {
        final rawAssetBefore = rd['assetBefore'];
        final String dspId = (rd['disposalId'] ?? '').toString();
        if (rawAssetBefore is Map) {
          restoredAsset = FacilityAssetModel.fromMap(
            Map<String, dynamic>.from(rawAssetBefore),
            fallbackId: log.assetId,
          ).copyWith(updatedAtMs: nowMs);
          batch.set(
            dbRefs.facilityAssetsRef.doc(restoredAsset.id),
            restoredAsset.toFirestore(),
            SetOptions(merge: true),
          );
        }
        if (dspId.isNotEmpty) {
          batch.set(_disposalsRef.doc(dspId), {
            'is_reverted': true,
          }, SetOptions(merge: true));
          final dIdx = disposals.indexWhere((d) => d.id == dspId);
          if (dIdx >= 0)
            disposals[dIdx] = disposals[dIdx].copyWith(isReverted: true);
        }
      } else if (kind == 'delete_asset') {
        final rawBefore = rd['before'];
        if (rawBefore is! Map) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
        );
      } else if (kind == 'partial_transfer') {
        final rawSourceBefore = rd['sourceBefore'];
        final String createdId = (rd['createdAssetId'] ?? '').toString();
        if (rawSourceBefore is! Map || createdId.isEmpty) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        final createdAsset = assets.firstWhereOrNull((a) => a.id == createdId);
        if (createdAsset != null && createdAsset.borrowedQty > 0) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_cannot_active_loan'),
            );
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawSourceBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
          SetOptions(merge: true),
        );
        batch.delete(dbRefs.facilityAssetsRef.doc(createdId));
        assets.removeWhere((a) => a.id == createdId);
      } else if (kind == 'asset_snapshot') {
        final rawBefore = rd['before'];
        if (rawBefore is! Map) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
          SetOptions(merge: true),
        );
      } else if (kind == 'damage_delta') {
        if (currentAsset == null) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        final int dMinor = (rd['deltaMinor'] as num?)?.toInt() ?? 0;
        final int dHeavy = (rd['deltaHeavy'] as num?)?.toInt() ?? 0;
        final int dLost = (rd['deltaLost'] as num?)?.toInt() ?? 0;
        final int dMaint = (rd['deltaMaint'] as num?)?.toInt() ?? 0;

        final int nextMinor = (currentAsset.damagedMinorQty - dMinor).clamp(
          0,
          currentAsset.quantity,
        );
        final int nextHeavy = (currentAsset.damagedHeavyQty - dHeavy).clamp(
          0,
          currentAsset.quantity,
        );
        final int nextLost = (currentAsset.lostQty - dLost).clamp(
          0,
          currentAsset.quantity,
        );
        final int nextMaint = (currentAsset.maintenanceQty - dMaint).clamp(
          0,
          currentAsset.quantity,
        );
        final String nextCond = _deriveDominantCondition(
          currentAsset.quantity,
          nextMinor,
          nextHeavy,
          nextLost,
        );

        restoredAsset = currentAsset.copyWith(
          damagedMinorQty: nextMinor,
          damagedHeavyQty: nextHeavy,
          lostQty: nextLost,
          maintenanceQty: nextMaint,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        restoredAsset = restoredAsset.copyWith(
          status: _deriveAssetStatus(restoredAsset),
        );
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
          SetOptions(merge: true),
        );
      } else if (kind == 'borrow' ||
          (kind.isEmpty && log.actionType == 'borrow')) {
        final String loanId = (rd['loanId'] ?? '').toString();
        final targetLoan = loanId.isNotEmpty
            ? loans.firstWhereOrNull((l) => l.id == loanId)
            : loans.firstWhereOrNull((l) => l.loanCode == log.referenceCode);
        if (targetLoan == null || targetLoan.status != 'borrowed') {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_cannot_active_loan'),
            );
          return false;
        }
        final int qty =
            (rd['borrowedQty'] as num?)?.toInt() ?? targetLoan.borrowedQty;
        batch.delete(dbRefs.facilityLoansRef.doc(targetLoan.id));
        deletedLoanId = targetLoan.id;

        if (currentAsset != null) {
          final int nextBorrowed = (currentAsset.borrowedQty - qty).clamp(
            0,
            currentAsset.quantity,
          );
          final otherLoan = loans.firstWhereOrNull(
            (l) =>
                l.assetId == currentAsset.id &&
                l.id != targetLoan.id &&
                l.status == 'borrowed',
          );
          restoredAsset = currentAsset.copyWith(
            borrowedQty: nextBorrowed,
            currentLoanId: otherLoan?.id ?? '',
            currentBorrowerName: otherLoan?.borrowerName ?? '',
            updatedAtMs: nowMs,
          );
          restoredAsset = restoredAsset.copyWith(
            status: _deriveAssetStatus(restoredAsset),
          );
          batch.set(
            dbRefs.facilityAssetsRef.doc(restoredAsset.id),
            restoredAsset.toFirestore(),
            SetOptions(merge: true),
          );
        }
      } else if (kind == 'return' ||
          (kind.isEmpty && log.actionType == 'return')) {
        final String loanId = (rd['loanId'] ?? '').toString();
        final targetLoan = loanId.isNotEmpty
            ? loans.firstWhereOrNull((l) => l.id == loanId)
            : loans.firstWhereOrNull((l) => l.returnCode == log.referenceCode);
        if (targetLoan == null) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        final rawLoanBefore = rd['loanBefore'];
        restoredLoan = rawLoanBefore is Map
            ? FacilityLoanModel.fromMap(
                Map<String, dynamic>.from(rawLoanBefore),
                fallbackId: targetLoan.id,
              )
            : targetLoan.copyWith(
                returnCode: '',
                returnedGoodQty: 0,
                returnedMinorDamageQty: 0,
                returnedHeavyDamageQty: 0,
                returnedLostQty: 0,
                returnedAtMs: 0,
                status: 'borrowed',
                conditionAfter: '',
                returnNotes: '',
              );
        batch.set(
          dbRefs.facilityLoansRef.doc(restoredLoan.id),
          restoredLoan.toFirestore(),
          SetOptions(merge: true),
        );

        if (currentAsset != null) {
          final int qty =
              (rd['borrowedQty'] as num?)?.toInt() ?? targetLoan.borrowedQty;
          final int rMinor =
              (rd['returnedMinor'] as num?)?.toInt() ??
              targetLoan.returnedMinorDamageQty;
          final int rHeavy =
              (rd['returnedHeavy'] as num?)?.toInt() ??
              targetLoan.returnedHeavyDamageQty;
          final int rLost =
              (rd['returnedLost'] as num?)?.toInt() ??
              targetLoan.returnedLostQty;

          final int nextBorrowed = (currentAsset.borrowedQty + qty).clamp(
            0,
            currentAsset.quantity,
          );
          final int nextMinor = (currentAsset.damagedMinorQty - rMinor).clamp(
            0,
            currentAsset.quantity,
          );
          final int nextHeavy = (currentAsset.damagedHeavyQty - rHeavy).clamp(
            0,
            currentAsset.quantity,
          );
          final int nextLost = (currentAsset.lostQty - rLost).clamp(
            0,
            currentAsset.quantity,
          );
          final String nextCond = _deriveDominantCondition(
            currentAsset.quantity,
            nextMinor,
            nextHeavy,
            nextLost,
          );

          restoredAsset = currentAsset.copyWith(
            borrowedQty: nextBorrowed,
            damagedMinorQty: nextMinor,
            damagedHeavyQty: nextHeavy,
            lostQty: nextLost,
            condition: nextCond,
            currentLoanId: restoredLoan.id,
            currentBorrowerName: restoredLoan.borrowerName,
            updatedAtMs: nowMs,
          );
          restoredAsset = restoredAsset.copyWith(
            status: _deriveAssetStatus(restoredAsset),
          );
          batch.set(
            dbRefs.facilityAssetsRef.doc(restoredAsset.id),
            restoredAsset.toFirestore(),
            SetOptions(merge: true),
          );
        }
      } else {
        if (currentAsset == null) {
          if (context.mounted)
            AppSnackbar.error(
              context,
              AppHelper.translate('facility_revert_asset_missing'),
            );
          return false;
        }
        int nextMinor = currentAsset.damagedMinorQty;
        int nextHeavy = currentAsset.damagedHeavyQty;
        int nextLost = currentAsset.lostQty;
        int nextMaint = currentAsset.maintenanceQty;
        if (log.actionType == 'damage' || log.actionType == 'maintenance') {
          if (log.toCondition == 'minor_damage')
            nextMinor = (nextMinor - log.affectedQty).clamp(
              0,
              currentAsset.quantity,
            );
          if (log.toCondition == 'heavy_damage')
            nextHeavy = (nextHeavy - log.affectedQty).clamp(
              0,
              currentAsset.quantity,
            );
          if (log.toCondition == 'lost')
            nextLost = (nextLost - log.affectedQty).clamp(
              0,
              currentAsset.quantity,
            );
          if (log.toCondition == 'maintenance')
            nextMaint = (nextMaint - log.affectedQty).clamp(
              0,
              currentAsset.quantity,
            );
        }
        final String nextLoc =
            (log.actionType == 'move' && log.fromLocation.isNotEmpty)
            ? log.fromLocation
            : currentAsset.locationName;
        final String nextCond = _deriveDominantCondition(
          currentAsset.quantity,
          nextMinor,
          nextHeavy,
          nextLost,
        );
        restoredAsset = currentAsset.copyWith(
          locationName: nextLoc,
          damagedMinorQty: nextMinor,
          damagedHeavyQty: nextHeavy,
          lostQty: nextLost,
          maintenanceQty: nextMaint,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        restoredAsset = restoredAsset.copyWith(
          status: _deriveAssetStatus(restoredAsset),
        );
        batch.set(
          dbRefs.facilityAssetsRef.doc(restoredAsset.id),
          restoredAsset.toFirestore(),
          SetOptions(merge: true),
        );
      }

      final updatedOrigLog = log.copyWith(
        isReverted: true,
        revertedAtMs: nowMs,
        revertedByName: actorName,
      );
      batch.set(dbRefs.facilityLogsRef.doc(log.id), {
        'is_reverted': true,
        'reverted_at_ms': nowMs,
        'reverted_by_name': actorName,
      }, SetOptions(merge: true));

      final auditDoc = dbRefs.facilityLogsRef.doc();
      final auditLog = FacilityMovementLogModel(
        id: auditDoc.id,
        assetId: log.assetId,
        assetCode: log.assetCode,
        assetName: log.assetName,
        actionType: 'revert',
        affectedQty: log.affectedQty,
        referenceCode: log.referenceCode,
        fromLocation: log.toLocation,
        toLocation: log.fromLocation,
        fromCondition: log.toCondition,
        toCondition: log.fromCondition,
        notes: 'Undo aksi "${actionTypeLabel(log.actionType)}": ${log.notes}',
        actorId: actorId,
        actorName: actorName,
        timestampMs: nowMs,
      );
      batch.set(auditDoc, auditLog.toFirestore());

      await batch.commit();

      if (deletedAsset) {
        assets.removeWhere((a) => a.id == log.assetId);
      } else if (restoredAsset != null) {
        if (existingAssetIdx >= 0) {
          assets[existingAssetIdx] = restoredAsset;
        } else {
          assets.add(restoredAsset);
          assets.sort(
            (a, b) =>
                a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()),
          );
        }
      }
      if (deletedLoanId != null) {
        loans.removeWhere((l) => l.id == deletedLoanId);
      } else if (restoredLoan != null) {
        final lIdx = loans.indexWhere((l) => l.id == restoredLoan!.id);
        if (lIdx >= 0) loans[lIdx] = restoredLoan;
      }

      final logIdx = logs.indexWhere((l) => l.id == log.id);
      if (logIdx >= 0) logs[logIdx] = updatedOrigLog;
      logs.insert(0, auditLog);

      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_revert_success'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 6. LABEL HELPERS (100% AppHelper.translate)
  // ===========================================================================
  String semesterNameLabel(int semester, {bool shortLabel = false}) {
    if (semester == 2) {
      return AppHelper.translate(
        shortLabel
            ? 'facility_semester_genap_short'
            : 'facility_semester_genap',
      );
    }
    return AppHelper.translate(
      shortLabel
          ? 'facility_semester_ganjil_short'
          : 'facility_semester_ganjil',
    );
  }

  String formatSemesterLabel(
    String academicYear,
    int semester, {
    bool shortLabel = false,
  }) {
    final ay = FacilitySemesterHelper.normalizeAcademicYear(academicYear);
    return '$ay • ${semesterNameLabel(semester, shortLabel: shortLabel)}';
  }

  String formatSemesterKeyLabel(String key, {bool shortLabel = false}) {
    if (key.trim().isEmpty || key == 'all') {
      return AppHelper.translate('facility_all_semesters');
    }
    final parsed = FacilitySemesterHelper.parseSemesterKey(key);
    return formatSemesterLabel(
      parsed.academicYear,
      parsed.semester,
      shortLabel: shortLabel,
    );
  }

  String conditionLabel(String c) {
    switch (c) {
      case 'good':
        return AppHelper.translate('facility_cond_good');
      case 'minor_damage':
        return AppHelper.translate('facility_cond_minor');
      case 'heavy_damage':
        return AppHelper.translate('facility_cond_heavy');
      case 'lost':
        return AppHelper.translate('facility_cond_lost');
      default:
        return c;
    }
  }

  String statusLabel(String s) {
    switch (s) {
      case 'available':
        return AppHelper.translate('facility_status_available');
      case 'borrowed':
        return AppHelper.translate('facility_status_borrowed');
      case 'maintenance':
        return AppHelper.translate('facility_status_maintenance');
      case 'lost':
        return AppHelper.translate('facility_cond_lost');
      case 'disposed':
        return AppHelper.translate('facility_status_disposed');
      default:
        return s;
    }
  }

  String fundingLabel(String f) {
    final key = f.trim().toLowerCase();
    if (key.isEmpty) return '-';
    final matched = fundingSources.firstWhereOrNull(
      (s) =>
          s.code.toLowerCase() == key ||
          s.id.toLowerCase() == key ||
          s.name.toLowerCase() == key,
    );
    if (matched != null) return matched.name;
    return f.trim();
  }

  String roomTypeLabel(String type) {
    switch (type) {
      case 'classroom':
        return AppHelper.translate('facility_room_type_classroom');
      case 'lab':
        return AppHelper.translate('facility_room_type_lab');
      case 'office':
        return AppHelper.translate('facility_room_type_office');
      case 'library':
        return AppHelper.translate('facility_room_type_library');
      case 'warehouse':
        return AppHelper.translate('facility_room_type_warehouse');
      default:
        return AppHelper.translate('facility_room_type_other');
    }
  }

  String disposalReasonLabel(String r) {
    switch (r) {
      case 'heavy_damage':
        return AppHelper.translate('facility_disposal_reason_heavy_damage');
      case 'lost':
        return AppHelper.translate('facility_disposal_reason_lost');
      case 'donated':
        return AppHelper.translate('facility_disposal_reason_donated');
      case 'obsolete':
        return AppHelper.translate('facility_disposal_reason_obsolete');
      default:
        return AppHelper.translate('facility_disposal_reason_other');
    }
  }

  String disposalMethodLabel(String m) {
    switch (m) {
      case 'stored_warehouse':
        return AppHelper.translate('facility_disposal_method_warehouse');
      case 'destroyed':
        return AppHelper.translate('facility_disposal_method_destroyed');
      case 'donated':
        return AppHelper.translate('facility_disposal_method_donated');
      case 'auctioned':
        return AppHelper.translate('facility_disposal_method_auctioned');
      default:
        return AppHelper.translate('facility_disposal_method_written_off');
    }
  }

  String actionTypeLabel(String action) {
    switch (action) {
      case 'create':
        return AppHelper.translate('facility_log_create');
      case 'receive':
        return AppHelper.translate('facility_log_receive');
      case 'move':
        return AppHelper.translate('facility_log_move');
      case 'borrow':
        return AppHelper.translate('facility_log_borrow');
      case 'return':
        return AppHelper.translate('facility_log_return');
      case 'damage':
        return AppHelper.translate('facility_log_damage');
      case 'found':
        return AppHelper.translate('facility_log_found');
      case 'revert':
        return AppHelper.translate('facility_log_revert');
      case 'condition_change':
        return AppHelper.translate('facility_log_condition');
      case 'maintenance':
        return AppHelper.translate('facility_log_maintenance');
      case 'service_done':
        return AppHelper.translate('facility_log_service_done');
      case 'opname':
        return AppHelper.translate('facility_log_opname');
      case 'dispose':
        return AppHelper.translate('facility_log_dispose');
      case 'bulk_import':
        return AppHelper.translate('facility_log_bulk_import');
      default:
        return AppHelper.translate('facility_log_update');
    }
  }

  String formatRupiah(double value) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(value);
  }

  Future<void> _savePdfFile(String fileName, Uint8List pdfBytes) async {
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
    } else {
      await FileSaver.instance.saveAs(
        name: fileName,
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
    }
  }

  // ===========================================================================
  // 7. CETAK DOKUMEN RESMI PDF (STIKER QR, BUKTI PINJAM, BAST TERIMA, KIR, OPNAME, DISPOSAL)
  // ===========================================================================
  Future<void> printAssetQrLabelsPdf(
    BuildContext context,
    List<FacilityAssetModel> targetAssets,
  ) async {
    if (isPrintingLabels.value) return;
    if (targetAssets.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final pdfBytes = FacilityPdfBuilder.buildQrStickerSheetPdf(
        schoolName: schoolName,
        assets: targetAssets,
      );

      final fileName = targetAssets.length == 1
          ? 'QR_SARPRAS_${targetAssets.first.assetCode}'
          : 'Stiker_QR_SARPRAS_${targetAssets.length}_Barang_${DateFormat('yyyyMMdd').format(DateTime.now())}';

      await _savePdfFile(fileName, pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('facility_qr_labels_printed_success'),
        );
      }
    } catch (e) {
      debugPrint('Error printing QR sticker PDF: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }

  Future<void> printLoanQrReceiptPdf(
    BuildContext context,
    FacilityLoanModel loan,
  ) async {
    if (isPrintingLabels.value) return;
    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final pdfBytes = FacilityPdfBuilder.buildLoanHandoverReceiptPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        printedAt: printedAt,
        loan: loan,
      );
      final prefix = loan.status == 'returned'
          ? 'Bukti_Kembali_${loan.returnCode}'
          : 'Bukti_Pinjam_${loan.loanCode}';
      await _savePdfFile(prefix, pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }

  Future<void> printReceiptBastPdf(
    BuildContext context,
    FacilityReceiptModel receipt,
  ) async {
    if (isPrintingLabels.value) return;
    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final pdfBytes = FacilityPdfBuilder.buildReceiptBastPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        printedAt: printedAt,
        receipt: receipt,
        fundingLabelFn: fundingLabel,
        formatPriceFn: formatRupiah,
      );
      await _savePdfFile('BAST_Penerimaan_${receipt.receiptCode}', pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }

  Future<void> printSemesterReceiptReportPdf(
    BuildContext context, {
    String? semesterKey,
  }) async {
    if (isExportingPdf.value) return;
    final String filterKey = semesterKey ?? receiptSemesterFilter.value;
    final list = receipts
        .where(
          (r) =>
              !r.isReverted &&
              (filterKey == 'all' || r.semesterKey == filterKey),
        )
        .toList();
    if (list.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final periodTitle = filterKey == 'all'
          ? 'Seluruh Semester'
          : FacilitySemesterHelper.formatSemesterKeyLabel(filterKey);

      final pdfBytes = FacilityPdfBuilder.buildSemesterReceiptReportPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        periodTitle: periodTitle,
        printedAt: printedAt,
        receipts: list,
        fundingLabelFn: fundingLabel,
        formatPriceFn: formatRupiah,
      );
      final slug = filterKey == 'all'
          ? 'Semua_Semester'
          : filterKey.replaceAll('/', '-');
      await _savePdfFile('Buku_Penerimaan_SARPRAS_$slug', pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingPdf.value = false;
    }
  }

  Future<void> printStockOpnamePdf(
    BuildContext context,
    FacilityStockOpnameModel opname,
  ) async {
    if (isExportingPdf.value) return;
    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final pdfBytes = FacilityPdfBuilder.buildStockOpnameBastPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        printedAt: printedAt,
        opname: opname,
      );
      await _savePdfFile('BA_Stock_Opname_${opname.opnameCode}', pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingPdf.value = false;
    }
  }

  Future<void> printDisposalBastPdf(
    BuildContext context,
    FacilityDisposalModel disposal,
  ) async {
    if (isPrintingLabels.value) return;
    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final pdfBytes = FacilityPdfBuilder.buildDisposalBastPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        printedAt: printedAt,
        disposal: disposal,
        reasonLabel: disposalReasonLabel(disposal.reason),
        methodLabel: disposalMethodLabel(disposal.method),
        formatPriceFn: formatRupiah,
      );
      await _savePdfFile('BA_Penghapusan_${disposal.disposalCode}', pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }

  Future<void> printRoomInventoryPdf(
    BuildContext context, {
    String? specificRoom,
  }) async {
    if (isExportingPdf.value || isExportingExcel.value) return;
    final source = specificRoom != null && specificRoom.trim().isNotEmpty
        ? assets
              .where(
                (a) =>
                    a.status != 'disposed' &&
                    a.locationName.trim().toLowerCase() ==
                        specificRoom.trim().toLowerCase(),
              )
              .toList()
        : filteredAssets.where((a) => a.status != 'disposed').toList();
    if (source.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final Map<String, FacilityRoomModel> roomLookup = {
        for (final r in rooms) r.name.trim().toLowerCase(): r,
      };
      final pdfBytes = FacilityPdfBuilder.buildRoomInventoryKirPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        printedAt: printedAt,
        assets: source,
        roomLookup: roomLookup,
        fundingLabelFn: fundingLabel,
        formatPriceFn: formatRupiah,
      );
      final slug = specificRoom != null && specificRoom.trim().isNotEmpty
          ? specificRoom.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
          : 'Semua_Ruangan';
      final fileName =
          'KIR_SARPRAS_${slug}_${DateFormat('yyyyMMdd').format(DateTime.now())}';
      await _savePdfFile(fileName, pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      debugPrint('Error exporting KIR PDF: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingPdf.value = false;
    }
  }

  // ===========================================================================
  // 8. EXPORT LAPORAN SARPRAS (DAFTAR INVENTARIS PDF & 8-SHEET EXCEL LENGKAP)
  // ===========================================================================
  Future<void> exportReportPdf(
    BuildContext context, {
    bool onlyFiltered = true,
    String? semesterOverride,
  }) async {
    if (isExportingPdf.value || isExportingExcel.value) return;
    List<FacilityAssetModel> targetList = onlyFiltered
        ? filteredAssets.toList()
        : assets.where((a) => a.status != 'disposed').toList();

    final semFilter =
        semesterOverride ??
        (!onlyFiltered
            ? reportSemesterFilter.value
            : selectedSemesterFilter.value);
    if (semFilter != 'all') {
      targetList = targetList.where((a) => a.semesterKey == semFilter).toList();
    }

    if (targetList.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName =
          settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolAddress =
          settingController.schoolSetting.value?.address ?? '';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      int totQty = 0,
          good = 0,
          minor = 0,
          heavy = 0,
          lost = 0,
          avail = 0,
          borrowed = 0,
          maint = 0;
      double totVal = 0;
      for (final a in targetList) {
        totQty += a.quantity;
        totVal += a.acquisitionPrice * a.quantity;
        good += a.goodQty;
        minor += a.damagedMinorQty;
        heavy += a.damagedHeavyQty;
        lost += a.lostQty;
        avail += a.availableQty;
        borrowed += a.borrowedQty;
        maint += a.maintenanceQty;
      }

      final filterNotes = <String>[];
      if (semFilter != 'all') {
        filterNotes.add(
          'Periode Terima: ${FacilitySemesterHelper.formatSemesterKeyLabel(semFilter, shortLabel: true)}',
        );
      }
      if (onlyFiltered) {
        if (selectedCategoryId.value != 'all') {
          final cat = categories.firstWhereOrNull(
            (c) => c.id == selectedCategoryId.value,
          );
          if (cat != null) filterNotes.add('Kategori: ${cat.name}');
        }
        if (selectedLocationFilter.value != 'all') {
          filterNotes.add('Lokasi: ${selectedLocationFilter.value}');
        }
        if (selectedConditionFilter.value != 'all') {
          filterNotes.add(
            'Kondisi: ${conditionLabel(selectedConditionFilter.value)}',
          );
        }
      }

      final pdfBytes = FacilityPdfBuilder.buildInventoryReportPdf(
        schoolName: schoolName,
        schoolAddress: schoolAddress,
        filterSummary: filterNotes.isEmpty
            ? 'Seluruh Inventaris Sekolah'
            : filterNotes.join('  |  '),
        printedAt: printedAt,
        totalAssets: totQty,
        totalValueFormatted: formatRupiah(totVal),
        goodCount: good,
        minorDamageCount: minor,
        heavyDamageCount: heavy,
        lostCount: lost,
        availableCount: avail,
        borrowedCount: borrowed,
        maintenanceCount: maint,
        categorySummaries: categorySummaries.toList(),
        assets: targetList,
        conditionLabelFn: conditionLabel,
        statusLabelFn: statusLabel,
        fundingLabelFn: fundingLabel,
        formatPriceFn: formatRupiah,
      );

      final fileName =
          'Daftar_Inventaris_SARPRAS_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
      await _savePdfFile(fileName, pdfBytes);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      debugPrint('Error exporting SARPRAS PDF: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingPdf.value = false;
    }
  }

  Future<void> exportReportExcel(BuildContext context) async {
    if (isExportingExcel.value || isExportingPdf.value) return;
    if (filteredAssets.isEmpty && receipts.isEmpty) {
      if (context.mounted)
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isExportingExcel.value = true;
    try {
      final excel = excel_package.Excel.createExcel();
      final defaultName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel[defaultName];

      final headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.blue,
        fontColorHex: excel_package.ExcelColor.white,
      );
      final centerStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final leftStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      // Sheet 1: Inventaris Barang (lengkap dengan Tahun Ajaran, Semester Penerimaan, Satuan, Penyedia, & No BAST)
      sheet
          .cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 0,
              rowIndex: 0,
            ),
          )
          .value = excel_package.TextCellValue(
        'LAPORAN INVENTARIS SARANA & PRASARANA (${settingController.schoolSetting.value?.name ?? ""})',
      );
      final headers = [
        'No',
        'Kode Barang',
        'Kode Inventaris / QR',
        'NUP',
        'Nama Barang',
        'Merek / Tipe',
        'No Seri',
        'Jenis / Kategori',
        'Lokasi / Ruangan',
        'Tahun Ajaran',
        'Semester Penerimaan',
        'Tgl Terima',
        'No BAST / Faktur',
        'Penyedia / Vendor',
        'Sumber Dana',
        'Qty',
        'Satuan',
        'Tersedia',
        'Dipinjam',
        'Servis',
        'Rusak',
        'Hilang',
        'Harga Satuan (Rp)',
        'Total Nilai (Rp)',
        'Kondisi',
        'Status',
      ];
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2),
        );
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }
      for (int i = 0; i < filteredAssets.length; i++) {
        final a = filteredAssets[i];
        final rcvDateStr = a.receivedAtMs > 0
            ? DateFormat('dd/MM/yyyy')
                  .format(DateTime.fromMillisecondsSinceEpoch(a.receivedAtMs))
            : '${a.acquisitionYear}';
        final vals = [
          '${i + 1}',
          a.itemCode,
          a.assetCode,
          a.nup,
          a.name,
          a.brandModel,
          a.serialNumber,
          a.categoryName,
          a.locationName,
          a.effectiveAcademicYear,
          FacilitySemesterHelper.semesterName(a.effectiveSemester),
          rcvDateStr,
          a.bastNumber,
          a.supplierName,
          fundingLabel(a.fundingSource),
          '${a.quantity}',
          a.effectiveUnit,
          '${a.availableQty}',
          '${a.borrowedQty}',
          '${a.maintenanceQty}',
          '${a.damagedMinorQty + a.damagedHeavyQty}',
          '${a.lostQty}',
          '${a.acquisitionPrice.toInt()}',
          '${(a.acquisitionPrice * a.quantity).toInt()}',
          conditionLabel(a.condition),
          statusLabel(a.status),
        ];
        for (int c = 0; c < vals.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 3 + i,
            ),
          );
          cell.value = excel_package.TextCellValue(vals[c]);
          cell.cellStyle = (c == 0 || c == 9 || (c >= 15 && c <= 21))
              ? centerStyle
              : leftStyle;
        }
      }

      // Sheet 2: Buku Penerimaan Semester (BAST Masuk)
      final activeReceipts = receipts.where((r) => !r.isReverted).toList();
      if (activeReceipts.isNotEmpty) {
        final rSheet = excel['Penerimaan Semester'];
        final rHeaders = [
          'No',
          'Kode Penerimaan',
          'No BAST / Faktur',
          'Tgl Terima',
          'Tahun Ajaran',
          'Semester',
          'Jenis',
          'Kode Inventaris',
          'Nama Barang',
          'Lokasi Tujuan',
          'Sumber Dana',
          'Penyedia / Vendor',
          'Qty Diterima',
          'Satuan',
          'Baik',
          'Cacat',
          'Harga Satuan (Rp)',
          'Total Nilai (Rp)',
          'Penerima',
        ];
        for (int c = 0; c < rHeaders.length; c++) {
          final cell = rSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(rHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < activeReceipts.length; i++) {
          final r = activeReceipts[i];
          final dt = r.receivedAtMs > 0
              ? DateFormat('dd/MM/yyyy')
                    .format(DateTime.fromMillisecondsSinceEpoch(r.receivedAtMs))
              : '-';
          final vals = [
            '${i + 1}',
            r.receiptCode,
            r.bastNumber,
            dt,
            r.academicYear,
            FacilitySemesterHelper.semesterName(r.semester),
            r.receiptMode == 'restock' ? 'Restock' : 'Barang Baru',
            r.assetCode,
            r.assetName,
            r.locationName,
            fundingLabel(r.fundingSource),
            r.supplierName,
            '${r.receivedQty}',
            r.unit,
            '${r.goodQty}',
            '${r.damagedQty}',
            '${r.unitPrice.toInt()}',
            '${r.totalPrice.toInt()}',
            r.receiverName,
          ];
          for (int c = 0; c < vals.length; c++) {
            final cell = rSheet.cell(
              excel_package.CellIndex.indexByColumnRow(
                columnIndex: c,
                rowIndex: 1 + i,
              ),
            );
            cell.value = excel_package.TextCellValue(vals[c]);
          }
        }
      }

      // Sheet 3: Master Ruangan & PJ
      if (rooms.isNotEmpty) {
        final rmSheet = excel['Master Ruangan'];
        final rmHeaders = [
          'No',
          'Kode Ruang',
          'Nama Ruangan',
          'Gedung / Lantai',
          'Jenis Ruang',
          'PJ Ruangan',
          'NIP / ID PJ',
          'Kapasitas',
          'Kondisi',
        ];
        for (int c = 0; c < rmHeaders.length; c++) {
          final cell = rmSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(rmHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < rooms.length; i++) {
          final rm = rooms[i];
          final vals = [
            '${i + 1}',
            rm.code,
            rm.name,
            rm.buildingName,
            roomTypeLabel(rm.roomType),
            rm.picName,
            rm.picNip,
            '${rm.capacity}',
            conditionLabel(rm.condition),
          ];
          for (int c = 0; c < vals.length; c++) {
            rmSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      // Sheet 4: Perpindahan / Mutasi Barang
      final moveLogs = logs
          .where((l) => l.actionType == 'move' && !l.isReverted)
          .toList();
      if (moveLogs.isNotEmpty) {
        final mSheet = excel['Perpindahan Barang'];
        final mHeaders = [
          'No',
          'Waktu',
          'Kode Barang',
          'Nama Barang',
          'Qty',
          'Dari Lokasi',
          'Ke Lokasi',
          'Penanggung Jawab',
          'Keterangan',
          'Petugas',
        ];
        for (int c = 0; c < mHeaders.length; c++) {
          final cell = mSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(mHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < moveLogs.length; i++) {
          final lg = moveLogs[i];
          final dt = lg.timestampMs > 0
              ? DateFormat('dd/MM/yyyy HH:mm')
                    .format(DateTime.fromMillisecondsSinceEpoch(lg.timestampMs))
              : '-';
          final vals = [
            '${i + 1}',
            dt,
            lg.assetCode,
            lg.assetName,
            '${lg.affectedQty}',
            lg.fromLocation,
            lg.toLocation,
            lg.relatedUserName,
            lg.notes,
            lg.actorName,
          ];
          for (int c = 0; c < vals.length; c++) {
            mSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      // Sheet 5: Peminjaman
      if (loans.isNotEmpty) {
        final lSheet = excel['Peminjaman'];
        final lHeaders = [
          'No',
          'Kode Pinjam',
          'Kode Barang',
          'Nama Barang',
          'Qty',
          'Peminjam',
          'Kontak/Unit',
          'Keperluan',
          'Tgl Pinjam',
          'Tgl Kembali',
          'Status',
          'Petugas',
        ];
        for (int c = 0; c < lHeaders.length; c++) {
          final cell = lSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(lHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < loans.length; i++) {
          final l = loans[i];
          final bDate = l.borrowedAtMs > 0
              ? DateFormat('dd/MM/yyyy HH:mm')
                    .format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs))
              : '-';
          final rDate = l.returnedAtMs > 0
              ? DateFormat('dd/MM/yyyy HH:mm')
                    .format(DateTime.fromMillisecondsSinceEpoch(l.returnedAtMs))
              : '-';
          final vals = [
            '${i + 1}',
            l.loanCode,
            l.assetCode,
            l.assetName,
            '${l.borrowedQty}',
            l.borrowerName,
            l.borrowerContact,
            l.purpose,
            bDate,
            rDate,
            l.status.toUpperCase(),
            l.officerName,
          ];
          for (int c = 0; c < vals.length; c++) {
            lSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      // Sheet 6: Pemeliharaan & Servis
      if (maintenances.isNotEmpty) {
        final sSheet = excel['Pemeliharaan Servis'];
        final sHeaders = [
          'No',
          'Kode Servis',
          'Semester',
          'Kode Barang',
          'Nama Barang',
          'Qty',
          'Keluhan',
          'Vendor / Teknisi',
          'Sumber Dana',
          'Biaya (Rp)',
          'Status',
          'Hasil',
        ];
        for (int c = 0; c < sHeaders.length; c++) {
          final cell = sSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(sHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < maintenances.length; i++) {
          final m = maintenances[i];
          final cost = m.status == 'completed' && m.actualCost > 0
              ? m.actualCost
              : m.estimatedCost;
          final vals = [
            '${i + 1}',
            m.maintenanceCode,
            m.semesterShortLabel,
            m.assetCode,
            m.assetName,
            '${m.servicedQty}',
            m.issueDescription,
            m.vendorName,
            fundingLabel(m.fundingSource),
            '${cost.toInt()}',
            m.status == 'completed' ? 'SELESAI' : 'PROSES',
            m.resultCondition.isNotEmpty
                ? conditionLabel(m.resultCondition)
                : '-',
          ];
          for (int c = 0; c < vals.length; c++) {
            sSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      // Sheet 7: Stock Opname Semester
      if (opnames.isNotEmpty) {
        final oSheet = excel['Stock Opname'];
        final oHeaders = [
          'No',
          'Kode Opname',
          'Semester',
          'Tgl Audit',
          'Cakupan Ruang',
          'Jml Aset Dicek',
          'Total Unit Sistem',
          'Fisik Baik',
          'Rusak/Hilang',
          'Jml Selisih',
          'Auditor',
        ];
        for (int c = 0; c < oHeaders.length; c++) {
          final cell = oSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(oHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < opnames.length; i++) {
          final o = opnames[i];
          final dt = o.opnameDateMs > 0
              ? DateFormat('dd/MM/yyyy')
                    .format(DateTime.fromMillisecondsSinceEpoch(o.opnameDateMs))
              : '-';
          final vals = [
            '${i + 1}',
            o.opnameCode,
            o.semesterLabel,
            dt,
            o.scopeLocation == 'all' ? 'Seluruh Sekolah' : o.scopeLocation,
            '${o.totalAssetsChecked}',
            '${o.totalSystemUnits}',
            '${o.totalPhysicalGoodUnits}',
            '${o.totalDamagedOrLostUnits}',
            '${o.discrepancyAssetCount}',
            o.auditorName,
          ];
          for (int c = 0; c < vals.length; c++) {
            oSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      // Sheet 8: Penghapusan Aset (Disposal)
      final activeDisposals = disposals.where((d) => !d.isReverted).toList();
      if (activeDisposals.isNotEmpty) {
        final dSheet = excel['Penghapusan Aset'];
        final dHeaders = [
          'No',
          'Kode Disposal',
          'No SK / BA',
          'Semester',
          'Tgl Hapus',
          'Kode Barang',
          'Nama Barang',
          'Qty Dihapus',
          'Total Nilai (Rp)',
          'Alasan',
          'Tindak Lanjut',
          'Disetujui Oleh',
        ];
        for (int c = 0; c < dHeaders.length; c++) {
          final cell = dSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: 0,
            ),
          );
          cell.value = excel_package.TextCellValue(dHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < activeDisposals.length; i++) {
          final d = activeDisposals[i];
          final dt = d.disposedAtMs > 0
              ? DateFormat('dd/MM/yyyy')
                    .format(DateTime.fromMillisecondsSinceEpoch(d.disposedAtMs))
              : '-';
          final vals = [
            '${i + 1}',
            d.disposalCode,
            d.skOrBaNumber,
            d.semesterShortLabel,
            dt,
            d.assetCode,
            d.assetName,
            '${d.disposedQty} ${d.unit}',
            '${d.totalDisposedValue.toInt()}',
            disposalReasonLabel(d.reason),
            disposalMethodLabel(d.method),
            d.approvedByName,
          ];
          for (int c = 0; c < vals.length; c++) {
            dSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: 1 + i,
                  ),
                )
                .value = excel_package.TextCellValue(
              vals[c],
            );
          }
        }
      }

      final bytes = excel.encode();
      if (bytes == null) throw Exception('Failed to encode Excel');
      final fileBytes = Uint8List.fromList(bytes);
      final fileName =
          'Laporan_Lengkap_SARPRAS_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('export_excel_success'),
        );
      }
    } catch (e) {
      debugPrint('Error exporting SARPRAS Excel: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingExcel.value = false;
    }
  }
}
