import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/school_facility/facility_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

class _FacilityHubCache {
  final DateTime cachedAt;
  final List<FacilityCategoryModel> categories;
  final List<FacilityAssetModel> assets;
  final List<FacilityLoanModel> loans;
  final List<FacilityMovementLogModel> logs;

  _FacilityHubCache({
    required this.cachedAt,
    required this.categories,
    required this.assets,
    required this.loans,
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
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  // --- Session Caches (Cepat & Hemat Firestore Read) ---
  static _FacilityHubCache? _hubCache;
  static _SchoolUsersCache? _usersCache;

  // --- Access Guard ---
  bool get canAccessFacilities => userController.canAccessSchoolFacilities;
  UserModel? get currentUser => userController.userData.value;

  // --- Main Hub State ---
  final isLoading = true.obs;
  final isSaving = false.obs;
  final isExportingExcel = false.obs;
  final isExportingPdf = false.obs;
  final isPrintingLabels = false.obs;
  final isLoadingUsers = false.obs;

  /// 0 = Inventaris, 1 = Perpindahan (Mutasi), 2 = Peminjaman, 3 = Riwayat Log, 4 = Jenis Barang, 5 = Laporan
  final activeTab = 0.obs;

  // --- Master & Operational Lists ---
  final categories = <FacilityCategoryModel>[].obs;
  final assets = <FacilityAssetModel>[].obs;
  final loans = <FacilityLoanModel>[].obs;
  final logs = <FacilityMovementLogModel>[].obs;
  final schoolUsers = <UserModel>[].obs;

  // --- Filters ---
  final searchQuery = ''.obs;
  final selectedCategoryId = 'all'.obs;
  final selectedConditionFilter = 'all'.obs;
  final selectedStatusFilter = 'all'.obs;
  final selectedLocationFilter = 'all'.obs;
  final loanFilter = 'borrowed'.obs; // 'borrowed' | 'overdue' | 'returned' | 'all'
  final loanMonthFilter = 'all'.obs; // 'all' | 'yyyy-MM'
  final loanBorrowerTypeFilter = 'all'.obs; // 'all' | 'user' | 'manual'
  final loanSearchQuery = ''.obs;
  final logActionFilter = 'all'.obs;

  // --- Monthly Report Filter & Chart Analytics ---
  final reportSelectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1).obs;
  final reportAllTime = false.obs;
  final reportBorrowedTxCount = 0.obs;
  final reportBorrowedUnits = 0.obs;
  final reportReturnedTxCount = 0.obs;
  final reportReturnedUnits = 0.obs;
  final reportActiveLoanUnits = 0.obs;
  final reportOverdueUnits = 0.obs;
  final reportTransfersInPeriod = 0.obs;
  final reportLoanChartSeries = <FacilityChartPoint>[].obs;
  final reportTopBorrowedAssets = <FacilityTopBorrowedItem>[].obs;
  final availableLoanMonths = <String>[].obs; // ['2026-11', '2026-10', ...]

  // --- Filtered & Computed Outputs ---
  final filteredAssets = <FacilityAssetModel>[].obs;
  final filteredTransfers = <FacilityMovementLogModel>[].obs;
  final filteredLoans = <FacilityLoanModel>[].obs;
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

  @override
  void onInit() {
    super.onInit();
    if (canAccessFacilities) {
      loadHubData();
    } else {
      isLoading.value = false;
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
      assets.assignAll(_hubCache!.assets);
      loans.assignAll(_hubCache!.loans);
      logs.assignAll(_hubCache!.logs);
      _recomputeAll();
      isLoading.value = false;
      return;
    }

    isLoading.value = true;
    try {
      final results = await Future.wait<QuerySnapshot>([
        dbRefs.facilityCategoriesRef.get(),
        dbRefs.facilityAssetsRef.get(),
        dbRefs.facilityLoansRef.orderBy('borrowed_at_ms', descending: true).limit(200).get(),
        dbRefs.facilityLogsRef.orderBy('timestamp_ms', descending: true).limit(200).get(),
      ]);

      final loadedCats = results[0].docs.map((d) => FacilityCategoryModel.fromFirestore(d)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final loadedAssets = results[1].docs.map((d) => FacilityAssetModel.fromFirestore(d)).toList()
        ..sort((a, b) => a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()));
      final loadedLoans = results[2].docs.map((d) => FacilityLoanModel.fromFirestore(d)).toList();
      final loadedLogs = results[3].docs.map((d) => FacilityMovementLogModel.fromFirestore(d)).toList();

      categories.assignAll(loadedCats);
      assets.assignAll(loadedAssets);
      loans.assignAll(loadedLoans);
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
      assets: assets.toList(),
      loans: loans.toList(),
      logs: logs.toList(),
    );
  }

  /// Lazy-load seluruh user sekolah (Guru, Staf, Siswa) untuk pemilih peminjam/penanggung jawab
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
        ..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      schoolUsers.assignAll(list);
      _usersCache = _SchoolUsersCache(cachedAt: DateTime.now(), users: list);
    } catch (e) {
      debugPrint('Error loading school users: $e');
    } finally {
      isLoadingUsers.value = false;
    }
  }

  // ===========================================================================
  // 2. COMPUTED ANALYTICS & FILTERS
  // ===========================================================================
  void _recomputeAll() {
    int total = 0, good = 0, minor = 0, heavy = 0, lost = 0;
    int avail = 0, borrowed = 0, maint = 0;
    double totalVal = 0.0;
    double lostVal = 0.0;

    final Set<String> locs = {};
    final Map<String, FacilityCategorySummary> catSumMap = {};

    for (final a in assets) {
      total += a.quantity;
      totalVal += (a.acquisitionPrice * a.quantity);
      lostVal += (a.acquisitionPrice * a.lostQty);
      if (a.locationName.trim().isNotEmpty) locs.add(a.locationName.trim());

      good += a.goodQty;
      minor += a.damagedMinorQty;
      heavy += a.damagedHeavyQty;
      lost += a.lostQty;
      avail += a.availableQty;
      borrowed += a.borrowedQty;
      maint += a.maintenanceQty;

      final cid = a.categoryId.isNotEmpty ? a.categoryId : 'uncategorized';
      final cname = a.categoryName.isNotEmpty ? a.categoryName : AppHelper.translate('facility_uncategorized');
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

    kpiTotalAssets.value = total;
    kpiGoodCount.value = good;
    kpiMinorDamageCount.value = minor;
    kpiHeavyDamageCount.value = heavy;
    kpiLostCount.value = lost;
    kpiAvailableCount.value = avail;
    kpiBorrowedCount.value = borrowed;
    kpiMaintenanceCount.value = maint;
    kpiTransfersCount.value = logs.where((l) => l.actionType == 'move').length;
    kpiTotalAssetValue.value = totalVal;
    kpiLostAssetValue.value = lostVal;
    kpiOverdueLoansCount.value = loans.where((l) => l.isOverdue).length;

    final sortedLocs = locs.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    uniqueLocations.assignAll(sortedLocs);

    final sortedCatSums = catSumMap.values.toList()..sort((a, b) => b.count.compareTo(a.count));
    categorySummaries.assignAll(sortedCatSums);

    // Kumpulkan daftar bulan unik untuk filter Peminjaman
    final Set<String> monthSet = {DateFormat('yyyy-MM').format(DateTime.now())};
    for (final l in loans) {
      if (l.borrowedAtMs > 0) {
        monthSet.add(DateFormat('yyyy-MM').format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs)));
      }
    }
    final sortedMonths = monthSet.toList()..sort((a, b) => b.compareTo(a));
    availableLoanMonths.assignAll(sortedMonths);

    applyAssetFilters();
    applyTransferFilters();
    applyLoanFilters();
    applyLogFilters();
    recomputeReportAnalytics();
  }

  void applyAssetFilters() {
    final q = searchQuery.value.trim().toLowerCase();
    final cat = selectedCategoryId.value;
    final cond = selectedConditionFilter.value;
    final st = selectedStatusFilter.value;
    final loc = selectedLocationFilter.value;

    final res = assets.where((a) {
      if (cat != 'all' && a.categoryId != cat) return false;
      if (cond != 'all') {
        if (cond == 'lost' && a.lostQty <= 0 && a.condition != 'lost') return false;
        if (cond == 'minor_damage' && a.damagedMinorQty <= 0 && a.condition != 'minor_damage') return false;
        if (cond == 'heavy_damage' && a.damagedHeavyQty <= 0 && a.condition != 'heavy_damage') return false;
        if (cond == 'good' && a.goodQty <= 0 && a.condition != 'good') return false;
      }
      if (st != 'all') {
        if (st == 'available' && a.availableQty <= 0) return false;
        if (st == 'borrowed' && a.borrowedQty <= 0 && a.status != 'borrowed') return false;
        if (st == 'maintenance' && a.maintenanceQty <= 0 && a.damagedMinorQty <= 0 && a.damagedHeavyQty <= 0 && a.status != 'maintenance') return false;
        if (st == 'disposed' && a.status != 'disposed') return false;
      }
      if (loc != 'all' && a.locationName.trim() != loc) return false;
      if (q.isNotEmpty) {
        final hay =
        '${a.assetCode} ${a.nup} ${a.name} ${a.brandModel} ${a.serialNumber} ${a.categoryName} ${a.locationName} ${a.currentBorrowerName}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    filteredAssets.assignAll(res);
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
    final q = (loanSearchQuery.value.trim().isNotEmpty ? loanSearchQuery.value : searchQuery.value).trim().toLowerCase();

    final res = loans.where((l) {
      if (lf == 'borrowed' && l.status != 'borrowed') return false;
      if (lf == 'overdue' && !l.isOverdue) return false;
      if (lf == 'returned' && l.status != 'returned') return false;
      if (bt != 'all' && l.borrowerType != bt) return false;
      if (mf != 'all') {
        if (l.borrowedAtMs <= 0) return false;
        final ym = DateFormat('yyyy-MM').format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs));
        if (ym != mf) return false;
      }
      if (q.isNotEmpty) {
        final hay =
        '${l.loanCode} ${l.returnCode} ${l.assetCode} ${l.assetName} ${l.borrowerName} ${l.purpose} ${l.borrowerContact}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredLoans.assignAll(res);
  }

  void setLoanSearchQuery(String val) {
    loanSearchQuery.value = val;
    applyLoanFilters();
  }

  void resetLoanFilters() {
    loanFilter.value = 'all';
    loanMonthFilter.value = 'all';
    loanBorrowerTypeFilter.value = 'all';
    loanSearchQuery.value = '';
    applyLoanFilters();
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
    final int endMs = DateTime(sel.year, sel.month + 1, 1).millisecondsSinceEpoch;

    int bTx = 0, bUnits = 0, rTx = 0, rUnits = 0, activeUnits = 0, overdueUnits = 0;
    final Map<String, ({String name, int count, int units})> topMap = {};

    for (final l in loans) {
      final bool borrowedInPeriod = allTime || (l.borrowedAtMs >= startMs && l.borrowedAtMs < endMs);
      final bool returnedInPeriod = l.status == 'returned' &&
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

    final topList = topMap.entries
        .map((e) => FacilityTopBorrowedItem(
      assetCode: e.key,
      assetName: e.value.name,
      borrowCount: e.value.count,
      totalUnits: e.value.units,
    ))
        .toList()
      ..sort((a, b) => b.totalUnits.compareTo(a.totalUnits));
    reportTopBorrowedAssets.assignAll(topList.take(5).toList());

    // Bangun data grafik batang: 4 minggu untuk filter bulanan, atau 6 bulan terakhir untuk mode Semua
    final List<FacilityChartPoint> series = [];
    if (!allTime) {
      final ranges = [(1, 7, 'W1'), (8, 14, 'W2'), (15, 21, 'W3'), (22, 31, 'W4')];
      for (final rg in ranges) {
        int wb = 0, wr = 0;
        for (final l in loans) {
          if (l.borrowedAtMs >= startMs && l.borrowedAtMs < endMs) {
            final d = DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs).day;
            if (d >= rg.$1 && d <= rg.$2) wb += l.borrowedQty;
          }
          if (l.status == 'returned' && l.returnedAtMs >= startMs && l.returnedAtMs < endMs) {
            final d = DateTime.fromMillisecondsSinceEpoch(l.returnedAtMs).day;
            if (d >= rg.$1 && d <= rg.$2) wr += l.borrowedQty;
          }
        }
        series.add(FacilityChartPoint(label: rg.$3, borrowedUnits: wb, returnedUnits: wr));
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
          if (l.borrowedAtMs >= sMs && l.borrowedAtMs < eMs) mb += l.borrowedQty;
          if (l.status == 'returned' && l.returnedAtMs >= sMs && l.returnedAtMs < eMs) mr += l.borrowedQty;
        }
        series.add(FacilityChartPoint(
          label: DateFormat('MMM').format(mStart),
          borrowedUnits: mb,
          returnedUnits: mr,
        ));
      }
    }
    reportLoanChartSeries.assignAll(series);
  }

  void applyLogFilters() {
    final af = logActionFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final res = logs.where((l) {
      if (af != 'all' && l.actionType != af) return false;
      if (q.isNotEmpty) {
        final hay =
        '${l.assetCode} ${l.assetName} ${l.fromLocation} ${l.toLocation} ${l.relatedUserName} ${l.actorName} ${l.notes}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    filteredLogs.assignAll(res);
  }

  void setSearchQuery(String val) {
    searchQuery.value = val;
    applyAssetFilters();
    applyTransferFilters();
    applyLoanFilters();
    applyLogFilters();
  }

  FacilityAssetModel? findAssetByScannedCode(String rawCode) {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;
    return assets.firstWhereOrNull(
          (a) => a.assetCode.trim().toUpperCase() == clean || a.serialNumber.trim().toUpperCase() == clean,
    );
  }

  /// Cari peminjaman aktif berdasarkan Kode Peminjaman QR (`LOAN-...`)
  FacilityLoanModel? findActiveLoanByCode(String rawCode) {
    final clean = rawCode.trim().toUpperCase();
    if (clean.isEmpty) return null;
    return loans.firstWhereOrNull(
          (l) => l.status == 'borrowed' && l.loanCode.trim().toUpperCase() == clean,
    );
  }

  /// Smart Search barang berdasarkan kode inventaris, nama barang, merek, atau lokasi
  List<FacilityAssetModel> searchAssetsSmart(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return assets.where((a) {
      final hay = '${a.assetCode} ${a.name} ${a.brandModel} ${a.locationName} ${a.categoryName}'.toLowerCase();
      return hay.contains(q);
    }).take(8).toList();
  }

  /// Smart Search peminjaman aktif berdasarkan kode pinjam, nama barang, atau nama peminjam
  List<FacilityLoanModel> searchActiveLoansSmart(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return loans.where((l) {
      if (l.status != 'borrowed') return false;
      final hay = '${l.loanCode} ${l.assetCode} ${l.assetName} ${l.borrowerName}'.toLowerCase();
      return hay.contains(q);
    }).take(8).toList();
  }

  String generateLoanCode() {
    final dayPrefix = 'LOAN-${DateFormat('yyyyMMdd').format(DateTime.now())}-';
    int maxSeq = 0;
    for (final l in loans) {
      if (l.loanCode.toUpperCase().startsWith(dayPrefix)) {
        final parsed = int.tryParse(l.loanCode.substring(dayPrefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$dayPrefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  String generateReturnCode() {
    final dayPrefix = 'RET-${DateFormat('yyyyMMdd').format(DateTime.now())}-';
    int maxSeq = 0;
    for (final l in loans) {
      if (l.returnCode.toUpperCase().startsWith(dayPrefix)) {
        final parsed = int.tryParse(l.returnCode.substring(dayPrefix.length));
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$dayPrefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  String _deriveDominantCondition(int qty, int minor, int heavy, int lost) {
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
    if (a.maintenanceQty > 0 || a.damagedHeavyQty > 0 || a.damagedMinorQty > 0) return 'maintenance';
    if (a.lostQty > 0) return 'lost';
    return 'disposed';
  }

  String generateNextAssetCode(String categoryCode, {int? year}) {
    final cleanCat = categoryCode.trim().isEmpty ? 'GEN' : categoryCode.trim().toUpperCase();
    final y = year ?? DateTime.now().year;
    final prefix = 'INV-$cleanCat-$y-';
    int maxSeq = 0;
    for (final a in assets) {
      if (a.assetCode.toUpperCase().startsWith(prefix)) {
        final tail = a.assetCode.substring(prefix.length);
        final parsed = int.tryParse(tail);
        if (parsed != null && parsed > maxSeq) maxSeq = parsed;
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  // ===========================================================================
  // 3. CATEGORY (JENIS BARANG) CRUD
  // ===========================================================================
  Future<void> seedDefaultCategories(BuildContext context) async {
    if (isSaving.value) return;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final defaults = [
        (code: 'ELK', name: 'Elektronik & TIK', desc: 'Laptop, Proyektor, PC, Printer, Audio', hex: '#5B8DEF'),
        (code: 'MBL', name: 'Mebelair', desc: 'Meja, Kursi, Lemari, Papan Tulis', hex: '#F6C23E'),
        (code: 'LAB', name: 'Alat Laboratorium', desc: 'Mikroskop, Kit Praktikum IPA/Kimia/Fisika', hex: '#8B5CF6'),
        (code: 'OLG', name: 'Sarana Olahraga', desc: 'Bola, Matras, Net, Alat Atletik', hex: '#23C16B'),
        (code: 'PRP', name: 'Perpustakaan & Media', desc: 'Rak Buku, Alat Peraga, Koleksi Media', hex: '#0D9488'),
        (code: 'KND', name: 'Kendaraan & Operasional', desc: 'Kendaraan Dinas, Mesin Rumput, Genset', hex: '#E56A63'),
        (code: 'GDG', name: 'Ruangan & Prasarana', desc: 'AC, Kipas, Lampu, Kunci Ruangan', hex: '#94A3B8'),
      ];

      final batch = FirebaseFirestore.instance.batch();
      final List<FacilityCategoryModel> created = [];
      for (final d in defaults) {
        if (categories.any((c) => c.code.toUpperCase() == d.code)) continue;
        final docRef = dbRefs.facilityCategoriesRef.doc();
        final model = FacilityCategoryModel(
          id: docRef.id,
          code: d.code,
          name: d.name,
          description: d.desc,
          colorHex: d.hex,
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        );
        batch.set(docRef, model.toFirestore());
        created.add(model);
      }

      if (created.isNotEmpty) {
        await batch.commit();
        categories.addAll(created);
        categories.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _syncHubCache();
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_default_categories_added'));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> saveCategory({
    required BuildContext context,
    FacilityCategoryModel? existing,
    required String code,
    required String name,
    required String description,
    String colorHex = '#5B8DEF',
  }) async {
    if (isSaving.value) return false;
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
      categories.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _syncHubCache();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_category_saved'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteCategory(FacilityCategoryModel cat, BuildContext context) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      await dbRefs.facilityCategoriesRef.doc(cat.id).delete();
      categories.removeWhere((c) => c.id == cat.id);
      _syncHubCache();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_category_deleted'));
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
  // 4. ASSET CRUD & PERPINDAHAN BARANG (MUTASI LOKASI — TERPISAH DARI PEMINJAMAN)
  // ===========================================================================
  Future<void> _recordMovementLog(FacilityMovementLogModel log) async {
    await dbRefs.facilityLogsRef.doc(log.id).set(log.toFirestore());
    logs.insert(0, log);
    if (logs.length > 250) {
      logs.removeRange(250, logs.length);
    }
  }

  Future<bool> saveAsset({
    required BuildContext context,
    FacilityAssetModel? existing,
    required String assetCode,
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

      final model = FacilityAssetModel(
        id: docRef.id,
        assetCode: assetCode.trim().toUpperCase(),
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
        quantity: quantity <= 0 ? 1 : quantity,
        borrowedQty: existing?.borrowedQty ?? 0,
        damagedMinorQty: existing?.damagedMinorQty ?? (condition == 'minor_damage' ? (quantity <= 0 ? 1 : quantity) : 0),
        damagedHeavyQty: existing?.damagedHeavyQty ?? (condition == 'heavy_damage' ? (quantity <= 0 ? 1 : quantity) : 0),
        lostQty: existing?.lostQty ?? (condition == 'lost' ? (quantity <= 0 ? 1 : quantity) : 0),
        maintenanceQty: existing?.maintenanceQty ?? (status == 'maintenance' ? (quantity <= 0 ? 1 : quantity) : 0),
        condition: condition,
        status: status,
        currentLoanId: existing?.currentLoanId ?? '',
        currentBorrowerName: existing?.currentBorrowerName ?? '',
        notes: notes.trim(),
        createdById: existing?.createdById.isNotEmpty == true ? existing!.createdById : actorId,
        createdByName: existing?.createdByName.isNotEmpty == true ? existing!.createdByName : actorName,
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );

      await docRef.set(model.toFirestore(), SetOptions(merge: true));

      final bool isCreate = existing == null;
      final bool locChanged = !isCreate && existing.locationName.trim() != model.locationName.trim();
      final bool condChanged = !isCreate && existing.condition != model.condition;
      final String logAction = isCreate
          ? 'create'
          : (locChanged ? 'move' : (condChanged ? 'condition_change' : 'update'));

      final logDoc = dbRefs.facilityLogsRef.doc();
      await _recordMovementLog(
        FacilityMovementLogModel(
          id: logDoc.id,
          assetId: model.id,
          assetCode: model.assetCode,
          assetName: model.name,
          actionType: logAction,
          fromLocation: existing?.locationName ?? '',
          toLocation: model.locationName,
          fromCondition: existing?.condition ?? '',
          toCondition: model.condition,
          fromStatus: existing?.status ?? '',
          toStatus: model.status,
          notes: isCreate
              ? 'Penambahan inventaris baru (${model.categoryName}) di ${model.locationName}'
              : (notes.trim().isNotEmpty ? notes.trim() : 'Pembaruan data inventaris'),
          actorId: actorId,
          actorName: actorName,
          timestampMs: nowMs,
          revertData: isCreate
              ? {'kind': 'create'}
              : {'kind': 'asset_snapshot', 'before': existing.toFirestore()},
        ),
      );

      final idx = assets.indexWhere((a) => a.id == model.id);
      if (idx >= 0) {
        assets[idx] = model;
      } else {
        assets.add(model);
      }
      assets.sort((a, b) => a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()));
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_asset_saved'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Perpindahan / Mutasi Lokasi Barang Resmi (Fleksibel: pindah seluruh Qty atau sebagian Qty mis. 10 dari 40)
  Future<bool> transferAssetLocation({
    required BuildContext context,
    required FacilityAssetModel asset,
    required String destinationLocation,
    required String newCondition,
    required String newStatus,
    int? transferQty,
    String responsiblePerson = '',
    required String notes,
  }) async {
    if (isSaving.value) return false;
    final cleanDest = destinationLocation.trim();
    if (cleanDest.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return false;
    }

    final int qtyToMove = transferQty ?? asset.quantity;
    if (qtyToMove <= 0 || qtyToMove > asset.quantity) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("facility_qty_exceeds_available")} (Max ${asset.availableQty}/${asset.quantity})',
        );
      }
      return false;
    }

    final bool locChanged = asset.locationName.trim().toLowerCase() != cleanDest.toLowerCase();
    final bool isPartialSplit = locChanged && qtyToMove < asset.quantity;

    if (isPartialSplit && qtyToMove > asset.availableQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("facility_qty_exceeds_available")} (${AppHelper.translate("facility_status_available")}: ${asset.availableQty}/${asset.quantity})',
        );
      }
      return false;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';

      if (isPartialSplit) {
        // Mutasi sebagian Qty (mis. 10 dari 40): kurangi stok asal & buat stok baru di lokasi tujuan
        var updatedSource = asset.copyWith(
          quantity: asset.quantity - qtyToMove,
          updatedAtMs: nowMs,
        );
        updatedSource = updatedSource.copyWith(status: _deriveAssetStatus(updatedSource));

        final matchedCat = categories.firstWhereOrNull((c) => c.id == asset.categoryId);
        final catCode = matchedCat?.code ?? 'GEN';
        final newCode = generateNextAssetCode(catCode, year: asset.acquisitionYear);
        final destDoc = dbRefs.facilityAssetsRef.doc();

        var destAsset = FacilityAssetModel(
          id: destDoc.id,
          assetCode: newCode,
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
          quantity: qtyToMove,
          borrowedQty: 0,
          damagedMinorQty: newCondition == 'minor_damage' ? qtyToMove : 0,
          damagedHeavyQty: newCondition == 'heavy_damage' ? qtyToMove : 0,
          lostQty: newCondition == 'lost' ? qtyToMove : 0,
          maintenanceQty: newStatus == 'maintenance' ? qtyToMove : 0,
          condition: newCondition,
          status: newStatus,
          notes: notes.trim().isNotEmpty
              ? 'Mutasi $qtyToMove unit dari ${asset.assetCode} (${asset.locationName}) - ${notes.trim()}'
              : 'Mutasi $qtyToMove unit dari ${asset.assetCode} (${asset.locationName})',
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
          notes: 'Mutasi $qtyToMove/${asset.quantity} unit dari ${asset.locationName} ke $cleanDest (Kode baru: ${destAsset.assetCode})${notes.trim().isNotEmpty ? " - ${notes.trim()}" : ""}',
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
        batch.set(dbRefs.facilityAssetsRef.doc(updatedSource.id), updatedSource.toFirestore(), SetOptions(merge: true));
        batch.set(destDoc, destAsset.toFirestore());
        batch.set(logDoc, logEntry.toFirestore());
        await batch.commit();

        final idx = assets.indexWhere((a) => a.id == asset.id);
        if (idx >= 0) assets[idx] = updatedSource;
        assets.add(destAsset);
        assets.sort((a, b) => a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()));
        logs.insert(0, logEntry);
      } else {
        // Mutasi seluruh Qty ke lokasi tujuan
        final updated = asset.copyWith(
          locationName: cleanDest,
          condition: newCondition,
          status: newStatus,
          updatedAtMs: nowMs,
        );
        await dbRefs.facilityAssetsRef.doc(asset.id).set(updated.toFirestore(), SetOptions(merge: true));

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
                ? 'Perpindahan resmi ${asset.quantity} unit dari ${asset.locationName} ke $cleanDest'
                : 'Pembaruan kondisi/status barang'),
            actorId: actorId,
            actorName: actorName,
            timestampMs: nowMs,
            revertData: {'kind': 'asset_snapshot', 'before': asset.toFirestore()},
          ),
        );

        final idx = assets.indexWhere((a) => a.id == asset.id);
        if (idx >= 0) assets[idx] = updated;
      }

      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_movement_saved'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Catat kerusakan / kehilangan / perbaikan sejumlah unit pada kode inventaris tertentu
  Future<bool> recordAssetDamage({
    required BuildContext context,
    required FacilityAssetModel asset,
    required String damageType, // 'minor_damage' | 'heavy_damage' | 'lost' | 'maintenance' | 'repaired'
    required int affectedQty,
    required String notes,
  }) async {
    if (isSaving.value) return false;
    if (affectedQty <= 0) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return false;
    }

    int nextMinor = asset.damagedMinorQty;
    int nextHeavy = asset.damagedHeavyQty;
    int nextLost = asset.lostQty;
    int nextMaint = asset.maintenanceQty;

    if (damageType == 'found') {
      if (affectedQty > nextLost) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_qty_exceeds_limit'));
        return false;
      }
      nextLost -= affectedQty;
    } else if (damageType == 'repaired') {
      final int repairable = nextMinor + nextHeavy + nextMaint;
      if (affectedQty > repairable) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_qty_exceeds_limit'));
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
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_qty_exceeds_available'));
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

      final nextCond = _deriveDominantCondition(asset.quantity, nextMinor, nextHeavy, nextLost);
      var updated = asset.copyWith(
        damagedMinorQty: nextMinor.clamp(0, asset.quantity),
        damagedHeavyQty: nextHeavy.clamp(0, asset.quantity),
        lostQty: nextLost.clamp(0, asset.quantity),
        maintenanceQty: nextMaint.clamp(0, asset.quantity),
        condition: nextCond,
        updatedAtMs: nowMs,
      );
      updated = updated.copyWith(status: _deriveAssetStatus(updated));

      await dbRefs.facilityAssetsRef.doc(asset.id).set(updated.toFirestore(), SetOptions(merge: true));

      final logDoc = dbRefs.facilityLogsRef.doc();
      await _recordMovementLog(
        FacilityMovementLogModel(
          id: logDoc.id,
          assetId: asset.id,
          assetCode: asset.assetCode,
          assetName: asset.name,
          actionType: damageType == 'found'
              ? 'found'
              : (damageType == 'maintenance' ? 'maintenance' : 'damage'),
          affectedQty: affectedQty,
          fromLocation: asset.locationName,
          toLocation: asset.locationName,
          fromCondition: asset.condition,
          toCondition: (damageType == 'repaired' || damageType == 'found') ? 'good' : damageType,
          notes: notes.trim().isNotEmpty
              ? '$affectedQty unit (${damageType == "found" ? "Ditemukan" : (damageType == "repaired" ? "Diperbaiki" : conditionLabel(damageType))}): ${notes.trim()}'
              : 'Pencatatan $affectedQty unit ${damageType == "found" ? "ditemukan kembali" : (damageType == "repaired" ? "selesai diperbaiki" : conditionLabel(damageType))}',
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
        AppSnackbar.success(context, AppHelper.translate('facility_damage_recorded'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> deleteAsset(FacilityAssetModel asset, BuildContext context) async {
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
          notes: 'Menghapus barang dari daftar inventaris',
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
        AppSnackbar.success(context, AppHelper.translate('facility_asset_deleted'));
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
  // 5. PEMINJAMAN & PENGEMBALIAN BARANG (QTY REAL-WORLD + KODE PINJAM & KEMBALI)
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
  }) async {
    if (isSaving.value) return null;
    if (borrowQty <= 0 || borrowQty > asset.availableQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("facility_qty_exceeds_available")} (${AppHelper.translate("facility_status_available")}: ${asset.availableQty}/${asset.quantity})',
        );
      }
      return null;
    }
    if (borrowerName.trim().isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return null;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUser?.id ?? 'unknown';
      final actorName = currentUser?.name ?? 'Petugas SARPRAS';
      final String loanCode = generateLoanCode();

      final loanRef = dbRefs.facilityLoansRef.doc();
      final loan = FacilityLoanModel(
        id: loanRef.id,
        loanCode: loanCode,
        assetId: asset.id,
        assetCode: asset.assetCode,
        assetName: asset.name,
        assetLocation: asset.locationName,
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
        officerId: actorId,
        officerName: actorName,
      );

      final int nextBorrowedQty = (asset.borrowedQty + borrowQty).clamp(0, asset.quantity);
      var updatedAsset = asset.copyWith(
        borrowedQty: nextBorrowedQty,
        currentLoanId: loan.id,
        currentBorrowerName: nextBorrowedQty > borrowQty
            ? '${borrowerName.trim()} (+lainnya)'
            : borrowerName.trim(),
        updatedAtMs: nowMs,
      );
      updatedAsset = updatedAsset.copyWith(status: _deriveAssetStatus(updatedAsset));

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: asset.id,
        assetCode: asset.assetCode,
        assetName: asset.name,
        actionType: 'borrow',
        affectedQty: borrowQty,
        referenceCode: loanCode,
        fromLocation: asset.locationName,
        toLocation: 'Dipinjam ($borrowQty unit): ${borrowerName.trim()}',
        fromStatus: asset.status,
        toStatus: updatedAsset.status,
        relatedUserName: borrowerName.trim(),
        notes: '[$loanCode] Pinjam $borrowQty unit${purpose.trim().isNotEmpty ? " - ${purpose.trim()}" : ""}',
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
      batch.set(dbRefs.facilityAssetsRef.doc(asset.id), updatedAsset.toFirestore(), SetOptions(merge: true));
      batch.set(logDoc, logEntry.toFirestore());
      await batch.commit();

      loans.insert(0, loan);
      logs.insert(0, logEntry);
      final idx = assets.indexWhere((a) => a.id == asset.id);
      if (idx >= 0) assets[idx] = updatedAsset;
      _syncHubCache();
      _recomputeAll();

      if (context.mounted) {
        AppSnackbar.success(context, '${AppHelper.translate("facility_borrow_success")} ($loanCode)');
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
  }) async {
    if (isSaving.value) return null;
    final int sumReturned = returnedGoodQty + returnedMinorDamageQty + returnedHeavyDamageQty + returnedLostQty;
    if (sumReturned != loan.borrowedQty) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("facility_return_qty_mismatch")} ($sumReturned / ${loan.borrowedQty})',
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
      );

      final assetIdx = assets.indexWhere((a) => a.id == loan.assetId);
      final FacilityAssetModel? targetAsset = assetIdx >= 0 ? assets[assetIdx] : null;

      FacilityAssetModel? updatedAsset;
      if (targetAsset != null) {
        final int nextBorrowed = (targetAsset.borrowedQty - loan.borrowedQty).clamp(0, targetAsset.quantity);
        final int nextMinor = (targetAsset.damagedMinorQty + returnedMinorDamageQty).clamp(0, targetAsset.quantity);
        final int nextHeavy = (targetAsset.damagedHeavyQty + returnedHeavyDamageQty).clamp(0, targetAsset.quantity);
        final int nextLost = (targetAsset.lostQty + returnedLostQty).clamp(0, targetAsset.quantity);
        final String nextCond = _deriveDominantCondition(targetAsset.quantity, nextMinor, nextHeavy, nextLost);
        final otherLoan = loans.firstWhereOrNull((l) => l.assetId == targetAsset.id && l.id != loan.id && l.status == 'borrowed');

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
        updatedAsset = updatedAsset.copyWith(status: _deriveAssetStatus(updatedAsset));
      }

      final logDoc = dbRefs.facilityLogsRef.doc();
      final logEntry = FacilityMovementLogModel(
        id: logDoc.id,
        assetId: loan.assetId,
        assetCode: loan.assetCode,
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
        notes: '[$retCode | Ref ${loan.loanCode}] Kembali ${loan.borrowedQty} unit (Baik:$returnedGoodQty, R.Ringan:$returnedMinorDamageQty, R.Berat:$returnedHeavyDamageQty, Hilang:$returnedLostQty)${returnNotes.trim().isNotEmpty ? " - ${returnNotes.trim()}" : ""}',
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
      batch.set(dbRefs.facilityLoansRef.doc(loan.id), updatedLoan.toFirestore(), SetOptions(merge: true));
      if (updatedAsset != null) {
        batch.set(dbRefs.facilityAssetsRef.doc(updatedAsset.id), updatedAsset.toFirestore(), SetOptions(merge: true));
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
        AppSnackbar.success(context, '${AppHelper.translate("facility_return_success")} ($retCode)');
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
  // 5B. UNDO / REVERT SEGALA AKTIVITAS DARI LOG (AUDIT-SAFE)
  // ===========================================================================
  Future<bool> revertLogAction(BuildContext context, FacilityMovementLogModel log) async {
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

      final int existingAssetIdx = assets.indexWhere((a) => a.id == log.assetId);
      final FacilityAssetModel? currentAsset = existingAssetIdx >= 0 ? assets[existingAssetIdx] : null;

      if (kind == 'create' || (kind.isEmpty && log.actionType == 'create')) {
        if (currentAsset == null) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        if (currentAsset.borrowedQty > 0) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_cannot_active_loan'));
          return false;
        }
        batch.delete(dbRefs.facilityAssetsRef.doc(currentAsset.id));
        deletedAsset = true;
      } else if (kind == 'delete_asset') {
        final rawBefore = rd['before'];
        if (rawBefore is! Map) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore());
      } else if (kind == 'partial_transfer') {
        final rawSourceBefore = rd['sourceBefore'];
        final String createdId = (rd['createdAssetId'] ?? '').toString();
        if (rawSourceBefore is! Map || createdId.isEmpty) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        final createdAsset = assets.firstWhereOrNull((a) => a.id == createdId);
        if (createdAsset != null && createdAsset.borrowedQty > 0) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_cannot_active_loan'));
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawSourceBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
        batch.delete(dbRefs.facilityAssetsRef.doc(createdId));
        assets.removeWhere((a) => a.id == createdId);
      } else if (kind == 'asset_snapshot') {
        final rawBefore = rd['before'];
        if (rawBefore is! Map) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        restoredAsset = FacilityAssetModel.fromMap(
          Map<String, dynamic>.from(rawBefore),
          fallbackId: log.assetId,
        ).copyWith(updatedAtMs: nowMs);
        batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
      } else if (kind == 'damage_delta') {
        if (currentAsset == null) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        final int dMinor = (rd['deltaMinor'] as num?)?.toInt() ?? 0;
        final int dHeavy = (rd['deltaHeavy'] as num?)?.toInt() ?? 0;
        final int dLost = (rd['deltaLost'] as num?)?.toInt() ?? 0;
        final int dMaint = (rd['deltaMaint'] as num?)?.toInt() ?? 0;

        final int nextMinor = (currentAsset.damagedMinorQty - dMinor).clamp(0, currentAsset.quantity);
        final int nextHeavy = (currentAsset.damagedHeavyQty - dHeavy).clamp(0, currentAsset.quantity);
        final int nextLost = (currentAsset.lostQty - dLost).clamp(0, currentAsset.quantity);
        final int nextMaint = (currentAsset.maintenanceQty - dMaint).clamp(0, currentAsset.quantity);
        final String nextCond = _deriveDominantCondition(currentAsset.quantity, nextMinor, nextHeavy, nextLost);

        restoredAsset = currentAsset.copyWith(
          damagedMinorQty: nextMinor,
          damagedHeavyQty: nextHeavy,
          lostQty: nextLost,
          maintenanceQty: nextMaint,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        restoredAsset = restoredAsset.copyWith(status: _deriveAssetStatus(restoredAsset));
        batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
      } else if (kind == 'borrow' || (kind.isEmpty && log.actionType == 'borrow')) {
        final String loanId = (rd['loanId'] ?? '').toString();
        final targetLoan = loanId.isNotEmpty
            ? loans.firstWhereOrNull((l) => l.id == loanId)
            : loans.firstWhereOrNull((l) => l.loanCode == log.referenceCode);
        if (targetLoan == null || targetLoan.status != 'borrowed') {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_cannot_active_loan'));
          return false;
        }
        final int qty = (rd['borrowedQty'] as num?)?.toInt() ?? targetLoan.borrowedQty;
        batch.delete(dbRefs.facilityLoansRef.doc(targetLoan.id));
        deletedLoanId = targetLoan.id;

        if (currentAsset != null) {
          final int nextBorrowed = (currentAsset.borrowedQty - qty).clamp(0, currentAsset.quantity);
          final otherLoan = loans.firstWhereOrNull(
                (l) => l.assetId == currentAsset.id && l.id != targetLoan.id && l.status == 'borrowed',
          );
          restoredAsset = currentAsset.copyWith(
            borrowedQty: nextBorrowed,
            currentLoanId: otherLoan?.id ?? '',
            currentBorrowerName: otherLoan?.borrowerName ?? '',
            updatedAtMs: nowMs,
          );
          restoredAsset = restoredAsset.copyWith(status: _deriveAssetStatus(restoredAsset));
          batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
        }
      } else if (kind == 'return' || (kind.isEmpty && log.actionType == 'return')) {
        final String loanId = (rd['loanId'] ?? '').toString();
        final targetLoan = loanId.isNotEmpty
            ? loans.firstWhereOrNull((l) => l.id == loanId)
            : loans.firstWhereOrNull((l) => l.returnCode == log.referenceCode);
        if (targetLoan == null) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        final rawLoanBefore = rd['loanBefore'];
        restoredLoan = rawLoanBefore is Map
            ? FacilityLoanModel.fromMap(Map<String, dynamic>.from(rawLoanBefore), fallbackId: targetLoan.id)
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
        batch.set(dbRefs.facilityLoansRef.doc(restoredLoan.id), restoredLoan.toFirestore(), SetOptions(merge: true));

        if (currentAsset != null) {
          final int qty = (rd['borrowedQty'] as num?)?.toInt() ?? targetLoan.borrowedQty;
          final int rMinor = (rd['returnedMinor'] as num?)?.toInt() ?? targetLoan.returnedMinorDamageQty;
          final int rHeavy = (rd['returnedHeavy'] as num?)?.toInt() ?? targetLoan.returnedHeavyDamageQty;
          final int rLost = (rd['returnedLost'] as num?)?.toInt() ?? targetLoan.returnedLostQty;

          final int nextBorrowed = (currentAsset.borrowedQty + qty).clamp(0, currentAsset.quantity);
          final int nextMinor = (currentAsset.damagedMinorQty - rMinor).clamp(0, currentAsset.quantity);
          final int nextHeavy = (currentAsset.damagedHeavyQty - rHeavy).clamp(0, currentAsset.quantity);
          final int nextLost = (currentAsset.lostQty - rLost).clamp(0, currentAsset.quantity);
          final String nextCond = _deriveDominantCondition(currentAsset.quantity, nextMinor, nextHeavy, nextLost);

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
          restoredAsset = restoredAsset.copyWith(status: _deriveAssetStatus(restoredAsset));
          batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
        }
      } else {
        // Fallback aman untuk log lama (move / damage / maintenance / condition_change)
        if (currentAsset == null) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate('facility_revert_asset_missing'));
          return false;
        }
        int nextMinor = currentAsset.damagedMinorQty;
        int nextHeavy = currentAsset.damagedHeavyQty;
        int nextLost = currentAsset.lostQty;
        int nextMaint = currentAsset.maintenanceQty;
        if (log.actionType == 'damage' || log.actionType == 'maintenance') {
          if (log.toCondition == 'minor_damage') nextMinor = (nextMinor - log.affectedQty).clamp(0, currentAsset.quantity);
          if (log.toCondition == 'heavy_damage') nextHeavy = (nextHeavy - log.affectedQty).clamp(0, currentAsset.quantity);
          if (log.toCondition == 'lost') nextLost = (nextLost - log.affectedQty).clamp(0, currentAsset.quantity);
          if (log.toCondition == 'maintenance') nextMaint = (nextMaint - log.affectedQty).clamp(0, currentAsset.quantity);
        }
        final String nextLoc = (log.actionType == 'move' && log.fromLocation.isNotEmpty)
            ? log.fromLocation
            : currentAsset.locationName;
        final String nextCond = _deriveDominantCondition(currentAsset.quantity, nextMinor, nextHeavy, nextLost);
        restoredAsset = currentAsset.copyWith(
          locationName: nextLoc,
          damagedMinorQty: nextMinor,
          damagedHeavyQty: nextHeavy,
          lostQty: nextLost,
          maintenanceQty: nextMaint,
          condition: nextCond,
          updatedAtMs: nowMs,
        );
        restoredAsset = restoredAsset.copyWith(status: _deriveAssetStatus(restoredAsset));
        batch.set(dbRefs.facilityAssetsRef.doc(restoredAsset.id), restoredAsset.toFirestore(), SetOptions(merge: true));
      }

      // Tandai log asli sebagai is_reverted agar tidak bisa di-undo dua kali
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

      // Catat log audit baru untuk transparansi undo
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

      // Sinkronkan state lokal
      if (deletedAsset) {
        assets.removeWhere((a) => a.id == log.assetId);
      } else if (restoredAsset != null) {
        if (existingAssetIdx >= 0) {
          assets[existingAssetIdx] = restoredAsset;
        } else {
          assets.add(restoredAsset);
          assets.sort((a, b) => a.assetCode.toLowerCase().compareTo(b.assetCode.toLowerCase()));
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
        AppSnackbar.success(context, AppHelper.translate('facility_revert_success'));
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
  // 6. LABEL HELPERS
  // ===========================================================================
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
    switch (f) {
      case 'bos':
        return 'Dana BOS';
      case 'apbd':
        return 'APBD';
      case 'apbn':
        return 'APBN';
      case 'komite':
        return 'Komite Sekolah';
      case 'hibah':
        return 'Hibah / Bantuan';
      default:
        return AppHelper.translate('other');
    }
  }

  String actionTypeLabel(String action) {
    switch (action) {
      case 'create':
        return AppHelper.translate('facility_log_create');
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
      case 'dispose':
        return AppHelper.translate('facility_log_dispose');
      default:
        return AppHelper.translate('facility_log_update');
    }
  }

  String formatRupiah(double value) {
    return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(value);
  }

  // ===========================================================================
  // 7. PRINT STIKER QR CODE PDF (A4 PORTRAIT 3x7 = 21 STIKER/HALAMAN)
  // ===========================================================================
  Future<void> printAssetQrLabelsPdf(
      BuildContext context,
      List<FacilityAssetModel> targetAssets,
      ) async {
    if (isPrintingLabels.value) return;
    if (targetAssets.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final pdfBytes = _PureDartFacilityPdfBuilder.buildQrStickerSheetPdf(
        schoolName: schoolName,
        assets: targetAssets,
      );

      final fileName = targetAssets.length == 1
          ? 'QR_SARPRAS_${targetAssets.first.assetCode}'
          : 'Stiker_QR_SARPRAS_${targetAssets.length}_Barang_${DateFormat('yyyyMMdd').format(DateTime.now())}';

      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_qr_labels_printed_success'));
      }
    } catch (e) {
      debugPrint('Error printing QR sticker PDF: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }


  /// Cetak Bukti QR Peminjaman PDF (bisa discan langsung saat pengembalian!)
  Future<void> printLoanQrReceiptPdf(BuildContext context, FacilityLoanModel loan) async {
    if (isPrintingLabels.value) return;
    isPrintingLabels.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final fakeAsset = FacilityAssetModel(
        id: loan.id,
        assetCode: loan.loanCode,
        name: '${loan.assetName} (${loan.borrowedQty} unit)',
        categoryId: '',
        categoryName: loan.borrowerName,
        locationName: loan.assetCode,
        acquisitionYear: DateTime.now().year,
      );
      final pdfBytes = _PureDartFacilityPdfBuilder.buildQrStickerSheetPdf(
        schoolName: '$schoolName - BUKTI PINJAM',
        assets: [fakeAsset],
      );
      final fileName = 'Bukti_Pinjam_${loan.loanCode}';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('facility_qr_labels_printed_success'));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isPrintingLabels.value = false;
    }
  }

  // ===========================================================================
  // 8. EXPORT LAPORAN SARPRAS (VECTOR PDF & MULTI-SHEET EXCEL)
  // ===========================================================================
  Future<void> exportReportPdf(BuildContext context) async {
    if (isExportingPdf.value || isExportingExcel.value) return;
    if (filteredAssets.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final pdfBytes = _PureDartFacilityPdfBuilder.buildInventoryReportPdf(
        schoolName: schoolName,
        printedAt: printedAt,
        totalAssets: kpiTotalAssets.value,
        totalValueFormatted: formatRupiah(kpiTotalAssetValue.value),
        goodCount: kpiGoodCount.value,
        minorDamageCount: kpiMinorDamageCount.value,
        heavyDamageCount: kpiHeavyDamageCount.value,
        lostCount: kpiLostCount.value,
        availableCount: kpiAvailableCount.value,
        borrowedCount: kpiBorrowedCount.value,
        maintenanceCount: kpiMaintenanceCount.value,
        categorySummaries: categorySummaries.toList(),
        assets: filteredAssets.toList(),
        conditionLabelFn: conditionLabel,
        statusLabelFn: statusLabel,
        fundingLabelFn: fundingLabel,
        formatPriceFn: formatRupiah,
      );

      final fileName = 'Laporan_SARPRAS_PDF_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: pdfBytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('pdf_report_printed_successfully'));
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
    if (filteredAssets.isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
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
      final centerStyle = excel_package.CellStyle(horizontalAlign: excel_package.HorizontalAlign.Center);
      final leftStyle = excel_package.CellStyle(horizontalAlign: excel_package.HorizontalAlign.Left);

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value =
          excel_package.TextCellValue('LAPORAN INVENTARIS SARANA & PRASARANA (${settingController.schoolSetting.value?.name ?? ""})');
      final headers = [
        'No', 'Kode Inventaris / QR', 'NUP', 'Nama Barang', 'Merek / Tipe', 'No Seri',
        'Jenis / Kategori', 'Lokasi / Ruangan', 'Sumber Dana', 'Tahun', 'Qty',
        'Tersedia', 'Dipinjam', 'Rusak', 'Hilang', 'Harga (Rp)', 'Kondisi', 'Status', 'Peminjam Aktif'
      ];
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2));
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }
      for (int i = 0; i < filteredAssets.length; i++) {
        final a = filteredAssets[i];
        final vals = [
          '${i + 1}', a.assetCode, a.nup, a.name, a.brandModel, a.serialNumber,
          a.categoryName, a.locationName, fundingLabel(a.fundingSource), '${a.acquisitionYear}',
          '${a.quantity}', '${a.availableQty}', '${a.borrowedQty}', '${a.damagedMinorQty + a.damagedHeavyQty}', '${a.lostQty}',
          '${a.acquisitionPrice.toInt()}', conditionLabel(a.condition), statusLabel(a.status), a.currentBorrowerName
        ];
        for (int c = 0; c < vals.length; c++) {
          final cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3 + i));
          cell.value = excel_package.TextCellValue(vals[c]);
          cell.cellStyle = (c == 0 || c == 2 || (c >= 9 && c <= 15)) ? centerStyle : leftStyle;
        }
      }

      // Sheet 2: Perpindahan / Mutasi Barang
      final moveLogs = logs.where((l) => l.actionType == 'move').toList();
      if (moveLogs.isNotEmpty) {
        final mSheet = excel['Perpindahan Barang'];
        final mHeaders = ['No', 'Waktu', 'Kode Barang', 'Nama Barang', 'Dari Lokasi', 'Ke Lokasi', 'Penanggung Jawab', 'Keterangan', 'Petugas'];
        for (int c = 0; c < mHeaders.length; c++) {
          final cell = mSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0));
          cell.value = excel_package.TextCellValue(mHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < moveLogs.length; i++) {
          final lg = moveLogs[i];
          final dt = lg.timestampMs > 0 ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(lg.timestampMs)) : '-';
          final vals = ['${i + 1}', dt, lg.assetCode, lg.assetName, lg.fromLocation, lg.toLocation, lg.relatedUserName, lg.notes, lg.actorName];
          for (int c = 0; c < vals.length; c++) {
            final cell = mSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1 + i));
            cell.value = excel_package.TextCellValue(vals[c]);
            cell.cellStyle = c == 0 ? centerStyle : leftStyle;
          }
        }
      }

      // Sheet 3: Peminjaman
      if (loans.isNotEmpty) {
        final lSheet = excel['Peminjaman'];
        final lHeaders = ['No', 'Kode Barang', 'Nama Barang', 'Peminjam', 'Kontak/Unit', 'Keperluan', 'Tgl Pinjam', 'Tgl Kembali', 'Status', 'Petugas'];
        for (int c = 0; c < lHeaders.length; c++) {
          final cell = lSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0));
          cell.value = excel_package.TextCellValue(lHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < loans.length; i++) {
          final l = loans[i];
          final bDate = l.borrowedAtMs > 0 ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(l.borrowedAtMs)) : '-';
          final rDate = l.returnedAtMs > 0 ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(l.returnedAtMs)) : '-';
          final vals = ['${i + 1}', l.assetCode, l.assetName, l.borrowerName, l.borrowerContact, l.purpose, bDate, rDate, l.status.toUpperCase(), l.officerName];
          for (int c = 0; c < vals.length; c++) {
            final cell = lSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1 + i));
            cell.value = excel_package.TextCellValue(vals[c]);
            cell.cellStyle = (c == 0 || c == 8) ? centerStyle : leftStyle;
          }
        }
      }

      final bytes = excel.encode();
      if (bytes == null) throw Exception('Failed to encode Excel');
      final fileBytes = Uint8List.fromList(bytes);
      final fileName = 'Laporan_SARPRAS_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: fileBytes, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: fileBytes, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('export_excel_success'));
      }
    } catch (e) {
      debugPrint('Error exporting SARPRAS Excel: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isExportingExcel.value = false;
    }
  }
}

// =============================================================================
// PURE DART ISO/IEC 18004 QR CODE ENCODER (VERSION 2 & 3, ECC-L, MASK 0)
// 100% SCANNABLE BY MOBILE CAMERA & HARDWARE QR SCANNERS — ZERO DEPENDENCIES!
// =============================================================================
class FacilityQrEncoder {
  static List<List<bool>> encode(String input) {
    final bytes = utf8.encode(input.trim().isEmpty ? 'INV-0001' : input.trim());
    // Version 2-L: 34 data codewords (max 32 bytes payload), 10 EC codewords, 25x25
    // Version 3-L: 55 data codewords (max 53 bytes payload), 15 EC codewords, 29x29
    final bool useV3 = bytes.length > 32;
    final int version = useV3 ? 3 : 2;
    final int size = version * 4 + 17;
    final int dataCw = useV3 ? 55 : 34;
    final int ecCw = useV3 ? 15 : 10;
    final List<int> payload = bytes.length > (dataCw - 2) ? bytes.sublist(0, dataCw - 2) : bytes;

    // 1. Build bit stream: Mode (0100) + 8-bit length + payload bytes + terminator + pad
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

    // 2. Reed-Solomon ECC over GF(256), poly 0x11D
    final List<int> ecBytes = _reedSolomon(dataBytes, ecCw);
    final List<int> allCodewords = [...dataBytes, ...ecBytes];

    // 3. Allocate matrix & function mask
    final List<List<bool>> mat = List.generate(size, (_) => List.filled(size, false));
    final List<List<bool>> isFunc = List.generate(size, (_) => List.filled(size, false));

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
          final bool dark = !inSep &&
              (dy == 0 || dy == 6 || dx == 0 || dx == 6 || (dy >= 2 && dy <= 4 && dx >= 2 && dx <= 4));
          setFunc(r, c, dark);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    // Alignment pattern (V2: 18,18 | V3: 22,22)
    final int alignCenter = useV3 ? 22 : 18;
    for (int dy = -2; dy <= 2; dy++) {
      for (int dx = -2; dx <= 2; dx++) {
        final bool dark = dy.abs() == 2 || dx.abs() == 2 || (dy == 0 && dx == 0);
        setFunc(alignCenter + dy, alignCenter + dx, dark);
      }
    }

    // Timing patterns
    for (int i = 8; i < size - 8; i++) {
      setFunc(6, i, i.isEven);
      setFunc(i, 6, i.isEven);
    }

    // Reserve format info cells & dark module
    for (int i = 0; i <= 8; i++) {
      if (!isFunc[8][i]) setFunc(8, i, false);
      if (!isFunc[i][8]) setFunc(i, 8, false);
    }
    for (int i = 0; i < 8; i++) {
      setFunc(8, size - 1 - i, false);
      setFunc(size - 1 - i, 8, false);
    }
    setFunc(size - 8, 8, true); // Dark module

    // 4. Place data + ECC bits in zig-zag order with Mask 0: (r + c) % 2 == 0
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
              bit = ((allCodewords[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) == 1;
              bitIdx++;
            }
            if ((r + c) % 2 == 0) bit = !bit; // Mask 0
            mat[r][c] = bit;
          }
        }
      }
      upward = !upward;
    }

    // 5. Write 15-bit format info for ECC-L (01) + Mask 0 (000) => 0x77C4 (111011111000100)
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
// PURE DART VECTOR PDF 1.4 BUILDER (STIKER QR CODE & LAPORAN SARPRAS)
// =============================================================================
class _PureDartFacilityPdfBuilder {
  static String _esc(String input) {
    final sanitized = input
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('•', '|')
        .replaceAll('…', '..')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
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
    sb.writeln('BT /$font $size Tf ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_esc(text)}) Tj ET');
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
          sb.writeln('${px.toStringAsFixed(2)} ${py.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} ${cell.toStringAsFixed(2)} re f');
        }
      }
    }
  }

  /// Cetak Lembar Stiker QR Code Minimalis ala Label Toko (Hitam-Putih, 3 kolom x 9 baris = 27 stiker/halaman A4)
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

        // Label putih polos dengan garis potong tipis (gaya stiker toko, hemat tinta)
        sb.writeln('1 1 1 rg 0.78 0.80 0.84 RG 0.5 w [2 2] 0 d');
        sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${cardW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B [] 0 d');

        // Kiri: QR Code hitam pekat tajam
        final double qrSize = cardH - 16.0;
        _drawVectorQr(sb, code: a.assetCode, x: x + 8, y: y + 8, size: qrSize);

        // Kanan: Hanya 3 baris bersih (Nama Barang, Kode, Nama Sekolah)
        final double tx = x + 8 + qrSize + 8;
        sb.writeln('0 0 0 rg');
        _drawText(sb, font: 'F2', size: 7.8, x: tx, y: y + cardH - 22, text: _clip(a.name, 16));
        _drawText(sb, font: 'F2', size: 7.0, x: tx, y: y + cardH - 35, text: _clip(a.assetCode, 18));
        sb.writeln('0.35 0.35 0.35 rg');
        _drawText(sb, font: 'F1', size: 6.2, x: tx, y: y + 12, text: _clip(schoolName, 20));
      }
      pages.add(sb.toString());
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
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
    sb.write('${(cx + r * math.cos(a1)).toStringAsFixed(2)} ${(cy + r * math.sin(a1)).toStringAsFixed(2)} m ');
    for (int i = 0; i < segments; i++) {
      final double a2 = a1 + segAngle;
      final double c1 = math.cos(a1), s1 = math.sin(a1);
      final double c2 = math.cos(a2), s2 = math.sin(a2);
      final double x0 = cx + r * c1, y0 = cy + r * s1;
      final double x3 = cx + r * c2, y3 = cy + r * s2;
      final double x1 = x0 - k * r * s1, y1 = y0 + k * r * c1;
      final double x2 = x3 + k * r * s2, y2 = y3 - k * r * c2;
      sb.write('${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} ${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c ');
      a1 = a2;
    }
    sb.writeln('S');
  }

  static Uint8List buildInventoryReportPdf({
    required String schoolName,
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
    const double margin = 30.0;
    final double contentW = pageW - margin * 2;
    final List<String> pages = [];

    final cols = [
      (title: 'No', width: 22.0),
      (title: 'Kode Inventaris', width: 92.0),
      (title: 'Nama Barang', width: 126.0),
      (title: 'Merek / Tipe', width: 82.0),
      (title: 'Kategori', width: 80.0),
      (title: 'Lokasi', width: 84.0),
      (title: 'Sumber', width: 54.0),
      (title: 'Thn', width: 32.0),
      (title: 'Harga', width: 76.0),
      (title: 'Kondisi', width: 68.0),
      (title: 'Status', width: 65.89),
    ];

    int idx = 0;
    bool firstPage = true;
    while (idx < assets.length || firstPage) {
      final sb = StringBuffer();
      double curY = pageH - margin;

      sb.writeln('0.96 0.97 0.99 rg');
      sb.writeln('$margin ${curY - 44} $contentW 44 re f');
      sb.writeln('0.36 0.55 0.94 rg');
      sb.writeln('$margin ${curY - 44} 4 44 re f');
      sb.writeln('0.10 0.14 0.22 rg');
      _drawText(sb, font: 'F2', size: 11.2, x: margin + 14, y: curY - 15, text: '$schoolName - LAPORAN INVENTARIS SARANA & PRASARANA');
      sb.writeln('0.39 0.45 0.55 rg');
      _drawText(sb, font: 'F1', size: 7.8, x: margin + 14, y: curY - 28, text: 'Total Aset: $totalAssets barang   |   Total Nilai Perolehan: $totalValueFormatted   |   Dicetak: $printedAt');
      sb.writeln('0.15 0.23 0.36 rg');
      _drawText(sb, font: 'F2', size: 7.8, x: margin + 14, y: curY - 39, text: 'Tersedia: $availableCount  |  Dipinjam: $borrowedCount  |  Baik: $goodCount  |  Rusak: ${minorDamageCount + heavyDamageCount}  |  Perbaikan: $maintenanceCount  |  Hilang: $lostCount');

      curY -= 54;

      if (firstPage) {
        const double cardH = 112.0;
        const double gap = 12.0;
        final double c1W = 240.0;
        final double c2W = contentW - c1W - gap;

        final double c1y = curY - cardH;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln('$margin ${c1y.toStringAsFixed(1)} ${c1W.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B');
        sb.writeln('0.12 0.16 0.24 rg');
        _drawText(sb, font: 'F2', size: 8.3, x: margin + 12, y: curY - 15, text: 'DISTRIBUSI KONDISI BARANG');

        final double cx = margin + 52;
        final double cy = c1y + (cardH - 14) / 2;
        _drawVectorArc(sb, cx: cx, cy: cy, r: 30, startAngle: 0, sweepAngle: math.pi * 2, strokeWidth: 9, rgbStroke: '0.90 0.92 0.95');
        final segs = [
          (label: 'Baik', count: goodCount, rgb: '0.14 0.76 0.42'),
          (label: 'Rusak Ringan', count: minorDamageCount, rgb: '0.96 0.76 0.24'),
          (label: 'Rusak Berat', count: heavyDamageCount, rgb: '0.90 0.42 0.39'),
          (label: 'Hilang', count: lostCount, rgb: '0.58 0.64 0.72'),
        ];
        final totC = segs.fold(0, (a, b) => a + b.count);
        if (totC > 0) {
          double ang = math.pi / 2;
          for (final s in segs) {
            if (s.count <= 0) continue;
            final sweep = -(s.count / totC) * math.pi * 2;
            _drawVectorArc(sb, cx: cx, cy: cy, r: 30, startAngle: ang, sweepAngle: sweep, strokeWidth: 9, rgbStroke: s.rgb);
            ang += sweep;
          }
        }
        final goodPct = totC > 0 ? ((goodCount / totC) * 100).toStringAsFixed(0) : '0';
        sb.writeln('0.08 0.12 0.20 rg');
        _drawText(sb, font: 'F2', size: 10.2, x: cx - 12, y: cy + 1, text: '$goodPct%');
        sb.writeln('0.45 0.50 0.58 rg');
        _drawText(sb, font: 'F1', size: 6.5, x: cx - 10, y: cy - 8, text: 'Baik');

        double ly = curY - 34;
        for (final s in segs) {
          sb.writeln('${s.rgb} rg');
          sb.writeln('${(margin + 96).toStringAsFixed(1)} ${(ly + 1).toStringAsFixed(1)} 5.5 5.5 re f');
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(sb, font: 'F2', size: 7.2, x: margin + 105, y: ly + 1, text: '${s.label}: ${s.count}');
          ly -= 16;
        }

        final double c2x = margin + c1W + gap;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln('${c2x.toStringAsFixed(1)} ${c1y.toStringAsFixed(1)} ${c2W.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B');
        sb.writeln('0.12 0.16 0.24 rg');
        _drawText(sb, font: 'F2', size: 8.3, x: c2x + 12, y: curY - 15, text: 'REKAPITULASI ASET PER KATEGORI');

        final topCats = categorySummaries.take(5).toList();
        final int maxCat = topCats.isNotEmpty ? topCats.map((e) => e.count).reduce(math.max) : 1;
        double by = curY - 34;
        for (final c in topCats) {
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(sb, font: 'F2', size: 7.2, x: c2x + 12, y: by + 1, text: _clip(c.categoryName, 22));
          final double barX = c2x + 130;
          final double barMaxW = c2W - 245;
          final double fillW = maxCat > 0 ? (barMaxW * (c.count / maxCat)).clamp(2.0, barMaxW) : 2.0;
          sb.writeln('0.91 0.93 0.96 rg');
          sb.writeln('${barX.toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${barMaxW.toStringAsFixed(1)} 7 re f');
          sb.writeln('0.36 0.55 0.94 rg');
          sb.writeln('${barX.toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${fillW.toStringAsFixed(1)} 7 re f');
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(sb, font: 'F1', size: 7.0, x: barX + barMaxW + 8, y: by + 1, text: '${c.count} unit (${formatPriceFn(c.totalValue)})');
          by -= 16;
        }

        curY -= (cardH + 14);
        firstPage = false;
      }

      const double headerH = 18.0;
      sb.writeln('0.14 0.22 0.38 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in cols) {
        _drawText(sb, font: 'F2', size: 6.9, x: colX + 3, y: curY - 12, text: col.title);
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 16.5;
      while (idx < assets.length && curY - rowH >= margin + 22) {
        final a = assets[idx];
        if (idx.isOdd) {
          sb.writeln('0.97 0.98 1.00 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.90 0.92 0.95 RG 0.45 w');
        sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

        final vals = [
          '${idx + 1}',
          _clip(a.assetCode, 18),
          _clip(a.name, 24),
          _clip(a.brandModel.isNotEmpty ? a.brandModel : '-', 16),
          _clip(a.categoryName, 15),
          _clip(a.locationName, 16),
          _clip(fundingLabelFn(a.fundingSource), 10),
          '${a.acquisitionYear}',
          _clip(formatPriceFn(a.acquisitionPrice), 15),
          _clip(conditionLabelFn(a.condition), 13),
          _clip(statusLabelFn(a.status), 12),
        ];
        sb.writeln('0.15 0.20 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(sb, font: i == 1 || i == 2 ? 'F2' : 'F1', size: 6.7, x: rx + 3, y: curY - 11.5, text: vals[i]);
          rx += cols[i].width;
        }
        curY -= rowH;
        idx++;
      }
      pages.add(sb.toString());
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(fSb, font: 'F1', size: 7.2, x: margin, y: 16, text: 'Laporan Inventaris SARPRAS - $schoolName ($printedAt)');
      _drawText(fSb, font: 'F2', size: 7.2, x: pageW - margin - 62, y: 16, text: 'Halaman ${i + 1} / ${pages.length}');
      pages[i] = fSb.toString();
    }

    return _compilePdf(pages, pageW: pageW, pageH: pageH);
  }

  static Uint8List _compilePdf(List<String> pageContents, {required double pageW, required double pageH}) {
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
    writeObj(3, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
    writeObj(4, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>');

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
      writeObj(contentObjId, '<< /Length ${streamData.length} >>\nstream\n$streamData\nendstream');
    }

    final int xrefOffset = out.length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n');
    out.write('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write('trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF');

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}