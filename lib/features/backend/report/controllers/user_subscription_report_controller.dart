// user_subscription_report_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/package/package_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Mode Skema Pembagian Hasil (Dinamis sesuai kesepakatan MoU Sekolah)
enum FeeSharingSchemeMode {
  /// Skema Persentase Bagi Hasil (Default Skema Awal: 30% Sekolah : 70% Platform, AI, & Server)
  percentage,

  /// Skema Nominal Tetap per Pengguna/Siswa Berlangganan (Misal: Rp 10.000 / siswa)
  fixedPerSubscriber,
}

/// Rincian 1 transaksi pembayaran langganan (di bulan tersebut atau riwayat user)
class SubscriptionTransactionRow {
  final String id;
  final String userId;
  final String userName;
  final String userRole;
  final String packageName;
  final double grossAmount;
  final double schoolShareAmount;
  final String status; // 'succeeded', 'pending', 'failed', 'canceled'
  final DateTime createdAt;
  final String paymentMethod;

  SubscriptionTransactionRow({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.packageName,
    required this.grossAmount,
    required this.schoolShareAmount,
    required this.status,
    required this.createdAt,
    required this.paymentMethod,
  });
}

/// Rekapitulasi Langganan & Kontribusi Bagi Hasil per User di Sekolah pada Bulan Terpilih
class SchoolUserSubscriptionRecord {
  final String userId;
  final String userName;
  final String userEmail;
  final String userRole; // 'student', 'teacher', 'parent', 'staff'
  final String packageId;
  final String packageName;
  final String tier; // 'premium', 'pro', 'free'
  final SubscriptionStatus subscriptionStatus;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final String grantedBy; // 'payment_gateway', 'admin_manual', 'system'

  /// Nominal harga paket aktif (dari PackageModel atau transaksi)
  final double packagePrice;

  /// Total pembayaran berhasil (succeeded) yang dilakukan user pada bulan terpilih
  final double monthlyPaidAmount;

  /// Jumlah transaksi sukses pada bulan terpilih
  final int monthlyTxCount;

  /// Estimasi nilai berlangganan bulanan yang masuk perhitungan bagi hasil
  final double effectiveMonthlyRevenue;

  /// Riwayat transaksi user terkait langganan
  final List<SubscriptionTransactionRow> transactions;

  SchoolUserSubscriptionRecord({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.packageId,
    required this.packageName,
    required this.tier,
    required this.subscriptionStatus,
    this.periodStart,
    this.periodEnd,
    required this.grantedBy,
    required this.packagePrice,
    required this.monthlyPaidAmount,
    required this.monthlyTxCount,
    required this.effectiveMonthlyRevenue,
    this.transactions = const [],
  });

  bool get isPremium => tier.toLowerCase() != 'free' && (subscriptionStatus == SubscriptionStatus.active || subscriptionStatus == SubscriptionStatus.trialing || subscriptionStatus == SubscriptionStatus.pastDue);

  bool get hasPaidInSelectedMonth => monthlyPaidAmount > 0 || effectiveMonthlyRevenue > 0;
}

/// Titik data grafik tren pendapatan & alokasi dana sekolah (Per Tanggal atau Per Paket)
class SubscriptionChartPoint {
  final String label;
  final String fullLabel;
  final double grossRevenue;
  final double principalFee;
  final int subscriberCount;

  SubscriptionChartPoint({
    required this.label,
    required this.fullLabel,
    required this.grossRevenue,
    required this.principalFee,
    required this.subscriberCount,
  });

  double get schoolShare => principalFee;
}

class UserSubscriptionReportController extends GetxController {
  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // --- UI & Loading State ---
  final isLoading = true.obs;
  final isExporting = false.obs;

  /// Filter Bulan (Default: Bulan berjalan, karena pembagian hasil dilakukan per bulan)
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1).obs;

  /// Mode Skema Pembagian Hasil (Default: Persentase 30% ke Sekolah : 70% Operasional Server, AI, & Maintenance)
  final schemeMode = FeeSharingSchemeMode.percentage.obs;

  /// Persentase bagi hasil ke Sekolah (Default Skema Awal: 30% Bersih ke Sekolah)
  final feeSharePercentage = 30.0.obs;

  /// Nominal Fixed Fee per Siswa/User Berlangganan jika sekolah memilih skema Fixed (Default: Rp 10.000)
  final fixedFeePerSubscriber = 10000.0.obs;

  /// Mode tampilan grafik: 0 = Tren Harian di Bulan Ini, 1 = Perbandingan per Paket Langganan
  final chartViewMode = 0.obs;

  /// Filter Tabel:
  /// 'all' = Semua Pengguna Sekolah
  /// 'paid_month' = Berbayar / Aktif Bagi Hasil Bulan Ini
  /// 'active_premium' = Semua User Premium Aktif
  /// 'expired_free' = Berakhir / Free Plan
  final statusFilter = 'paid_month'.obs;

  /// Filter Role: 'all', 'student', 'teacher', 'parent'
  final roleFilter = 'all'.obs;
  final searchQuery = ''.obs;

  // --- Smart View Pagination & Lazy Virtualization ---
  final showAllRows = false.obs;
  final currentPage = 0.obs;
  final pageSize = 20.obs;

  // --- Master Caches ---
  final packages = <PackageModel>[].obs;
  final Map<String, PackageModel> _packageMap = {};
  List<UserModel> _schoolUsers = [];
  final Map<String, UserModel> _schoolUserMap = {};
  List<UserSubscriptionModel> _schoolSubscriptions = [];
  List<GlobalTransactionModel> _schoolSubscriptionTransactions = [];

  // --- Computed Data for UI ---
  final allRecords = <SchoolUserSubscriptionRecord>[].obs;
  final filteredRecords = <SchoolUserSubscriptionRecord>[].obs;
  final monthlyTransactions = <SubscriptionTransactionRow>[].obs;

  final timelineChartPoints = <SubscriptionChartPoint>[].obs;
  final packageChartPoints = <SubscriptionChartPoint>[].obs;

  // --- Global KPI Counters (Bulan Terpilih) ---
  final kpiMonthlyGrossRevenue = 0.0.obs;

  /// Alokasi Dana Bersih ke Sekolah (30% default atau Fixed Rp 10.000/user — penggunaannya bebas diatur oleh Sekolah)
  final kpiMonthlyPrincipalFee = 0.0.obs;

  /// Alokasi Biaya Operasional Sistem (70% default — mencakup Cloud Server, Token AI, Payment Gateway, & Maintenance)
  final kpiMonthlyPlatformShare = 0.0.obs;

  /// Rincian komponen biaya pada porsi 70% Platform agar Kepala Sekolah melihat struktur biaya yang adil (Fair & Transparan):
  /// - Infrastruktur Cloud Server, Database Realtime, & Storage (~28% dari Gross)
  /// - Biaya Engine & Token AI Pembelajaran / Analitik (~25% dari Gross)
  /// - Maintenance Berkala, Keamanan Sistem, & Payment Gateway (~17% dari Gross)
  final kpiPlatformServerCloudCost = 0.0.obs;
  final kpiPlatformAiEngineCost = 0.0.obs;
  final kpiPlatformMaintenanceGatewayCost = 0.0.obs;

  final kpiActivePremiumUsersCount = 0.obs;
  final kpiMonthlyPaidTransactionsCount = 0.obs;
  final kpiTotalSchoolUsersCount = 0.obs;

  String get currentSchoolId => dbRefs.schoolId.value ?? userController.userData.value?.schoolId ?? '';

  String get schoolName => settingController.schoolSetting.value?.name ?? 'Institusi Sekolah';

  bool get isPrincipalUser {
    final r = (userController.userData.value?.role ?? '').toLowerCase();
    return r == 'principal' || r == 'headmaster' || r == 'kepala_sekolah';
  }

  /// Label skema aktif untuk ditampilkan di chip & laporan
  String get activeSchemeSummaryLabel {
    if (schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber) {
      final fmt = NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0);
      return 'Fixed ${fmt.format(fixedFeePerSubscriber.value)}/Siswa';
    }
    return 'Skema ${feeSharePercentage.value.toStringAsFixed(0)}% Sekolah : ${(100 - feeSharePercentage.value).toStringAsFixed(0)}% Sistem';
  }

  int get totalPages {
    if (filteredRecords.isEmpty) return 1;
    if (showAllRows.value) return 1;
    return (filteredRecords.length / pageSize.value).ceil().clamp(1, 99999);
  }

  List<SchoolUserSubscriptionRecord> get visiblePageRecords {
    final list = filteredRecords;
    if (list.isEmpty) return const [];
    if (showAllRows.value) return list;

    final int size = pageSize.value;
    final int safePage = currentPage.value.clamp(0, totalPages - 1);
    final int start = safePage * size;
    if (start >= list.length) return list.take(size).toList();
    final int end = (start + size) > list.length ? list.length : (start + size);
    return list.sublist(start, end);
  }

  @override
  void onInit() {
    super.onInit();
    debounce(
      searchQuery,
      (_) {
        currentPage.value = 0;
        _applyTableFilters();
      },
      time: const Duration(milliseconds: 250),
    );
    fetchInitialMasterAndMonthlyReport();
  }

  // --- Actions & Filters ---

  void changeMonth(int deltaMonths) {
    final cur = selectedMonth.value;
    selectedMonth.value = DateTime(cur.year, cur.month + deltaMonths, 1);
    currentPage.value = 0;
    _recalculateMonthlyReport();
  }

  void selectSpecificMonth(DateTime monthDate) {
    selectedMonth.value = DateTime(monthDate.year, monthDate.month, 1);
    currentPage.value = 0;
    _recalculateMonthlyReport();
  }

  void setPercentageScheme(double pct) {
    schemeMode.value = FeeSharingSchemeMode.percentage;
    feeSharePercentage.value = pct.clamp(0.0, 100.0);
    _recalculateMonthlyReport();
  }

  void setFixedPerSubscriberScheme(double fixedAmount) {
    schemeMode.value = FeeSharingSchemeMode.fixedPerSubscriber;
    fixedFeePerSubscriber.value = fixedAmount.clamp(0.0, 10000000.0);
    _recalculateMonthlyReport();
  }

  void setFeeSharePercentage(double pct) => setPercentageScheme(pct);

  void setStatusFilter(String filter) {
    statusFilter.value = filter;
    showAllRows.value = false;
    currentPage.value = 0;
    _applyTableFilters();
  }

  void setRoleFilter(String role) {
    roleFilter.value = role;
    showAllRows.value = false;
    currentPage.value = 0;
    _applyTableFilters();
  }

  void setChartViewMode(int mode) {
    chartViewMode.value = mode;
  }

  void setPageSize(int size) {
    showAllRows.value = false;
    pageSize.value = size;
    currentPage.value = 0;
  }

  void toggleShowAllSmart() {
    showAllRows.value = !showAllRows.value;
    currentPage.value = 0;
  }

  void goToPage(int page) {
    final maxPage = totalPages - 1;
    currentPage.value = page.clamp(0, maxPage < 0 ? 0 : maxPage);
  }

  void nextPage() => goToPage(currentPage.value + 1);
  void prevPage() => goToPage(currentPage.value - 1);

  // --- Helper Perhitungan Bagian Sekolah per Nominal Transaksi / User ---
  double _computeSchoolShareForAmount(double grossAmount) {
    if (grossAmount <= 0) return 0.0;
    if (schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber) {
      return fixedFeePerSubscriber.value.clamp(0.0, grossAmount);
    }
    final double ratio = (feeSharePercentage.value / 100.0).clamp(0.0, 1.0);
    return grossAmount * ratio;
  }

  double calculateUserPrincipalFee(SchoolUserSubscriptionRecord record) {
    if (!record.hasPaidInSelectedMonth) return 0.0;
    if (schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber) {
      final int txMultiplier = record.monthlyTxCount > 0 ? record.monthlyTxCount : 1;
      return (fixedFeePerSubscriber.value * txMultiplier).clamp(0.0, record.effectiveMonthlyRevenue);
    }
    final ratio = (feeSharePercentage.value / 100.0).clamp(0.0, 1.0);
    return record.effectiveMonthlyRevenue * ratio;
  }

  // --- Fast Parallel Database Fetching (Scoped to School) ---

  Future<void> fetchInitialMasterAndMonthlyReport() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchPackages(),
        _fetchSchoolUsers(),
        _fetchSchoolUserSubscriptions(),
        _fetchSchoolSubscriptionTransactions(),
      ]);

      await Future.delayed(Duration.zero);
      _recalculateMonthlyReport();
    } catch (e) {
      debugPrint("Error loading UserSubscriptionReportController: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchPackages() async {
    try {
      final snap = await dbRefs.packageRef.get();
      final list = snap.docs.map((d) => PackageModel.fromFirestore(d)).toList();
      packages.assignAll(list);
      _packageMap.clear();
      for (var p in list) {
        final pid = p.id ?? '';
        if (pid.isNotEmpty) _packageMap[pid] = p;
      }
    } catch (e) {
      debugPrint("Error fetching packages: $e");
    }
  }

  Future<void> _fetchSchoolUsers() async {
    try {
      final sid = currentSchoolId;
      QuerySnapshot snap;
      if (sid.isNotEmpty) {
        snap = await dbRefs.userRef.where('school_id', isEqualTo: sid).get();
        if (snap.docs.isEmpty) {
          snap = await dbRefs.userRef.where('schoolId', isEqualTo: sid).get();
        }
      } else {
        snap = await dbRefs.userRef.limit(500).get();
      }

      _schoolUsers = snap.docs.map((d) => UserModel.fromFirestore(d)).toList();
      _schoolUserMap.clear();
      for (var u in _schoolUsers) {
        final uid = u.id ?? '';
        if (uid.isNotEmpty) _schoolUserMap[uid] = u;
      }
    } catch (e) {
      debugPrint("Error fetching school users: $e");
    }
  }

  Future<void> _fetchSchoolUserSubscriptions() async {
    try {
      final sid = currentSchoolId;
      QuerySnapshot snap;
      if (sid.isNotEmpty) {
        snap = await dbRefs.globalUserSubscriptionsRef.where('school_id', isEqualTo: sid).get();
      } else {
        snap = await dbRefs.globalUserSubscriptionsRef.limit(500).get();
      }
      _schoolSubscriptions = snap.docs.map((d) => UserSubscriptionModel.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint("Error fetching user_subscriptions: $e");
    }
  }

  Future<void> _fetchSchoolSubscriptionTransactions() async {
    try {
      final snap = await dbRefs.globalTransactionsRef.where('category', isEqualTo: GlobalTransactionCategory.subscription.name).get();

      final allSubTx = snap.docs.map((d) => GlobalTransactionModel.fromFirestore(d)).toList();

      final sid = currentSchoolId;
      _schoolSubscriptionTransactions = allSubTx.where((tx) {
        final uid = tx.userId ?? '';
        if (_schoolUserMap.containsKey(uid)) return true;
        if (_schoolSubscriptions.any((s) => s.userId == uid)) return true;
        return sid.isEmpty;
      }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      debugPrint("Error fetching global subscription transactions: $e");
    }
  }

  // --- Core Monthly Aggregation & Fee Calculation ---

  void _recalculateMonthlyReport() {
    final monthStart = DateTime(selectedMonth.value.year, selectedMonth.value.month, 1, 0, 0, 0);
    final monthEnd = DateTime(
      selectedMonth.value.year,
      selectedMonth.value.month + 1,
      0,
      23,
      59,
      59,
    );

    // 1. Indeks dokumen UserSubscriptionModel per userId
    final Map<String, UserSubscriptionModel> subDocByUser = {};
    for (var s in _schoolSubscriptions) {
      if (s.userId.isNotEmpty) {
        subDocByUser[s.userId] = s;
      }
    }

    // 2. Indeks Transaksi per userId pada bulan terpilih
    final Map<String, List<SubscriptionTransactionRow>> monthTxByUser = {};
    final List<SubscriptionTransactionRow> allMonthTxRows = [];

    for (var tx in _schoolSubscriptionTransactions) {
      final uid = tx.userId ?? '';
      final txDate = tx.createdAt.toDate();
      final bool inMonth = !txDate.isBefore(monthStart) && !txDate.isAfter(monthEnd);
      if (!inMonth) continue;

      final uModel = _schoolUserMap[uid];
      final String uName = uModel?.name ?? 'User ($uid)';
      final String uRole = uModel?.role ?? 'student';
      final double amount = (tx.amount ?? 0).toDouble();
      final bool isSucceeded = tx.status == GlobalTransactionStatus.succeeded;
      final double schoolShare = isSucceeded ? _computeSchoolShareForAmount(amount) : 0.0;

      final row = SubscriptionTransactionRow(
        id: tx.id ?? '',
        userId: uid,
        userName: uName,
        userRole: uRole,
        packageName: tx.itemName ?? 'Subscription Plan',
        grossAmount: amount,
        schoolShareAmount: schoolShare,
        status: tx.status.name,
        createdAt: txDate,
        paymentMethod: 'Payment Gateway',
      );

      monthTxByUser.putIfAbsent(uid, () => []).add(row);
      allMonthTxRows.add(row);
    }

    monthlyTransactions.assignAll(allMonthTxRows);

    // 3. Gabungkan data UserModel + UserSubscriptionModel + Transaksi Bulan Terpilih
    final Set<String> allUserIds = {
      ..._schoolUserMap.keys,
      ...subDocByUser.keys,
      ...monthTxByUser.keys,
    };

    final List<SchoolUserSubscriptionRecord> builtRecords = [];
    double totalGrossMonth = 0.0;
    double totalSchoolShareMonth = 0.0;
    int totalPaidTxCount = 0;
    int totalActivePremium = 0;

    final Map<int, SubscriptionChartPoint> dailyChartMap = {};
    final Map<String, SubscriptionChartPoint> pkgChartMap = {};

    for (var uid in allUserIds) {
      if (uid.isEmpty) continue;
      final u = _schoolUserMap[uid];
      if ((u?.role ?? '').toLowerCase() == 'admin') continue;

      final subDoc = subDocByUser[uid];
      final uSubDetails = u?.subscriptionDetails;
      final bool userIsPremium = u?.isPremiumActive ?? (subDoc?.hasAccess ?? false);

      final String pkgId = subDoc?.packageId ?? uSubDetails?.packageId ?? (userIsPremium ? 'premium' : 'free');
      final PackageModel? pkgModel =
          _packageMap[pkgId] ??
          packages.firstWhereOrNull(
            (p) => (p.name ?? '').toLowerCase() == (subDoc?.packageName ?? uSubDetails?.packageName ?? '').toLowerCase(),
          );

      final String pkgName = subDoc?.packageName ?? uSubDetails?.packageName ?? pkgModel?.name ?? (userIsPremium ? 'Premium Plan' : 'Free Plan');

      final String tier = subDoc?.tier ?? u?.subscriptionTier ?? (userIsPremium ? 'premium' : 'free');

      final SubscriptionStatus status = subDoc?.status ?? (userIsPremium ? SubscriptionStatus.active : SubscriptionStatus.expired);

      final DateTime? pStart = subDoc?.currentPeriodStart.toDate() ?? uSubDetails?.startDate?.toDate();
      final DateTime? pEnd = subDoc?.currentPeriodEnd.toDate() ?? u?.subscriptionEndDate?.toDate();

      final String grantedBy = subDoc?.grantedBy ?? (userIsPremium ? 'payment_gateway' : 'system');

      double refPrice = 0.0;
      if (pkgModel != null) {
        refPrice = (pkgModel.discountPrice > 0 && pkgModel.discountPrice < pkgModel.price) ? pkgModel.discountPrice : pkgModel.price;
      }

      final userMonthTxs = monthTxByUser[uid] ?? const [];
      double paidThisMonth = 0.0;
      int paidTxCountThisMonth = 0;
      for (var t in userMonthTxs) {
        if (t.status == GlobalTransactionStatus.succeeded.name) {
          paidThisMonth += t.grossAmount;
          paidTxCountThisMonth++;
        }
      }

      final bool startedInSelectedMonth = pStart != null && !pStart.isBefore(monthStart) && !pStart.isAfter(monthEnd);

      double effectiveMonthlyRev = paidThisMonth;
      if (effectiveMonthlyRev <= 0 && userIsPremium && startedInSelectedMonth && refPrice > 0) {
        effectiveMonthlyRev = refPrice;
      }

      if (userIsPremium && tier.toLowerCase() != 'free') {
        totalActivePremium++;
      }

      final recordObj = SchoolUserSubscriptionRecord(
        userId: uid,
        userName: u?.name ?? 'Pengguna Sekolah',
        userEmail: u?.email ?? '-',
        userRole: (u?.role ?? 'student').toLowerCase(),
        packageId: pkgId,
        packageName: pkgName,
        tier: tier,
        subscriptionStatus: status,
        periodStart: pStart,
        periodEnd: pEnd,
        grantedBy: grantedBy,
        packagePrice: refPrice,
        monthlyPaidAmount: paidThisMonth,
        monthlyTxCount: paidTxCountThisMonth,
        effectiveMonthlyRevenue: effectiveMonthlyRev,
        transactions: userMonthTxs,
      );

      final double userSchoolShare = calculateUserPrincipalFee(recordObj);

      if (effectiveMonthlyRev > 0) {
        totalGrossMonth += effectiveMonthlyRev;
        totalSchoolShareMonth += userSchoolShare;
        totalPaidTxCount += (paidTxCountThisMonth > 0 ? paidTxCountThisMonth : 1);

        final DateTime revDate = userMonthTxs.isNotEmpty ? userMonthTxs.first.createdAt : (pStart ?? monthStart);
        final int dayNum = revDate.day;
        final prevDay = dailyChartMap[dayNum];
        dailyChartMap[dayNum] = SubscriptionChartPoint(
          label: '${dayNum.toString().padLeft(2, '0')}/${DateFormat('MM').format(monthStart)}',
          fullLabel: DateFormat('dd MMM yyyy').format(revDate),
          grossRevenue: (prevDay?.grossRevenue ?? 0.0) + effectiveMonthlyRev,
          principalFee: (prevDay?.principalFee ?? 0.0) + userSchoolShare,
          subscriberCount: (prevDay?.subscriberCount ?? 0) + 1,
        );

        final prevPkg = pkgChartMap[pkgName];
        pkgChartMap[pkgName] = SubscriptionChartPoint(
          label: pkgName.length > 10 ? '${pkgName.substring(0, 10)}..' : pkgName,
          fullLabel: pkgName,
          grossRevenue: (prevPkg?.grossRevenue ?? 0.0) + effectiveMonthlyRev,
          principalFee: (prevPkg?.principalFee ?? 0.0) + userSchoolShare,
          subscriberCount: (prevPkg?.subscriberCount ?? 0) + 1,
        );
      } else if (userIsPremium && tier.toLowerCase() != 'free') {
        final prevPkg = pkgChartMap[pkgName];
        pkgChartMap[pkgName] = SubscriptionChartPoint(
          label: pkgName.length > 10 ? '${pkgName.substring(0, 10)}..' : pkgName,
          fullLabel: pkgName,
          grossRevenue: prevPkg?.grossRevenue ?? 0.0,
          principalFee: prevPkg?.principalFee ?? 0.0,
          subscriberCount: (prevPkg?.subscriberCount ?? 0) + 1,
        );
      }

      builtRecords.add(recordObj);
    }

    allRecords.assignAll(builtRecords);

    if (statusFilter.value == 'paid_month' && !builtRecords.any((r) => r.hasPaidInSelectedMonth) && builtRecords.any((r) => r.isPremium)) {
      statusFilter.value = 'active_premium';
    }

    // Update KPI Global & Alokasi Biaya Operasional Platform (Agar Transparan & Fair)
    final double platformTotal = (totalGrossMonth - totalSchoolShareMonth).clamp(0.0, double.infinity);

    kpiMonthlyGrossRevenue.value = totalGrossMonth;
    kpiMonthlyPrincipalFee.value = totalSchoolShareMonth;
    kpiMonthlyPlatformShare.value = platformTotal;

    // Proporsi alokasi dari porsi Platform (70%):
    // 40% dari porsi platform (~28% Gross) -> Cloud Server, Database Realtime, & Bandwidth
    // 35% dari porsi platform (~24.5% Gross) -> Biaya Token AI, Pemrosesan Analitik, & LLM
    // 25% dari porsi platform (~17.5% Gross) -> Maintenance Berkala, Keamanan, & Payment Gateway
    kpiPlatformServerCloudCost.value = platformTotal * 0.40;
    kpiPlatformAiEngineCost.value = platformTotal * 0.35;
    kpiPlatformMaintenanceGatewayCost.value = platformTotal * 0.25;

    kpiActivePremiumUsersCount.value = totalActivePremium;
    kpiMonthlyPaidTransactionsCount.value = totalPaidTxCount;
    kpiTotalSchoolUsersCount.value = builtRecords.length;

    final sortedDays = dailyChartMap.keys.toList()..sort();
    timelineChartPoints.assignAll(sortedDays.map((d) => dailyChartMap[d]!).toList());

    final pkgList = pkgChartMap.values.toList()
      ..sort((a, b) {
        final cmp = b.grossRevenue.compareTo(a.grossRevenue);
        if (cmp != 0) return cmp;
        return b.subscriberCount.compareTo(a.subscriberCount);
      });
    packageChartPoints.assignAll(pkgList);

    _applyTableFilters();
  }

  void _applyTableFilters() {
    final q = searchQuery.value.toLowerCase().trim();
    final sFilter = statusFilter.value;
    final rFilter = roleFilter.value;

    final results = allRecords.where((item) {
      if (rFilter != 'all' && item.userRole != rFilter) return false;

      if (q.isNotEmpty) {
        final matchName = item.userName.toLowerCase().contains(q);
        final matchEmail = item.userEmail.toLowerCase().contains(q);
        final matchPkg = item.packageName.toLowerCase().contains(q);
        if (!matchName && !matchEmail && !matchPkg) return false;
      }

      if (sFilter == 'paid_month') {
        return item.hasPaidInSelectedMonth;
      } else if (sFilter == 'active_premium') {
        return item.isPremium;
      } else if (sFilter == 'expired_free') {
        return !item.isPremium;
      }
      return true;
    }).toList();

    results.sort((a, b) {
      final revCmp = b.effectiveMonthlyRevenue.compareTo(a.effectiveMonthlyRevenue);
      if (revCmp != 0) return revCmp;
      if (a.isPremium != b.isPremium) return a.isPremium ? -1 : 1;
      return a.userName.toLowerCase().compareTo(b.userName.toLowerCase());
    });

    filteredRecords.assignAll(results);
    if (currentPage.value >= totalPages) {
      currentPage.value = 0;
    }
  }

  // --- Export Laporan Fee Bulanan ke Excel ---

  Future<void> exportMonthlyFeeReportToExcel(BuildContext context) async {
    if (isExporting.value) return;
    if (filteredRecords.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_data'));
      return;
    }

    isExporting.value = true;
    try {
      final excel = excel_package.Excel.createExcel();
      const String sheetName = 'School_Subscription_Share';
      final sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.keys.contains('Sheet1')) excel.delete('Sheet1');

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

      final String monthLabel = DateFormat('MMMM yyyy').format(selectedMonth.value);
      final currencyFmt = NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0);

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue('LAPORAN BAGI HASIL SUBSCRIPTION SEKOLAH & RINCIAN OPERASIONAL');
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_package.TextCellValue(
        'Bulan: $monthLabel • Skema: $activeSchemeSummaryLabel • Hak Bersih Sekolah: ${currencyFmt.format(kpiMonthlyPrincipalFee.value)} • Operasional Server/AI/Maintenance: ${currencyFmt.format(kpiMonthlyPlatformShare.value)}',
      );

      final List<String> headers = [
        'No',
        'Nama Pengguna',
        'Email',
        'Role',
        'Nama Paket',
        'Status Langganan',
        'Periode Aktif',
        'Metode / Sumber',
        'Pembayaran Bulan Ini (Gross)',
        'Hak Bagi Hasil Sekolah',
        'Alokasi Server, AI, & Maintenance',
      ];

      const int startRow = 3;
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: startRow),
        );
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredRecords.length; i++) {
        final item = filteredRecords[i];
        final rowIdx = startRow + 1 + i;
        final periodStr = (item.periodStart != null && item.periodEnd != null) ? '${DateFormat('dd/MM/yy').format(item.periodStart!)} - ${DateFormat('dd/MM/yy').format(item.periodEnd!)}' : '-';
        final schoolShareVal = calculateUserPrincipalFee(item);
        final platformCostVal = (item.effectiveMonthlyRevenue - schoolShareVal).clamp(0.0, double.infinity);

        final List<String> rowValues = [
          (i + 1).toString(),
          item.userName,
          item.userEmail,
          item.userRole.toUpperCase(),
          item.packageName,
          item.subscriptionStatus.name.toUpperCase(),
          periodStr,
          item.grantedBy,
          currencyFmt.format(item.effectiveMonthlyRevenue),
          currencyFmt.format(schoolShareVal),
          currencyFmt.format(platformCostVal),
        ];

        for (int c = 0; c < rowValues.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx),
          );
          cell.value = excel_package.TextCellValue(rowValues[c]);
          cell.cellStyle = (c == 1 || c == 2 || c == 4) ? leftStyle : centerStyle;
        }
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'Laporan_Bagi_Hasil_Sekolah_${DateFormat('MM_yyyy').format(selectedMonth.value)}';
        final Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
        }
      }
    } catch (e) {
      debugPrint("Export error: $e");
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
      }
    } finally {
      isExporting.value = false;
    }
  }
}
