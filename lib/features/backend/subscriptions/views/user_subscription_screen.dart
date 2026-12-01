import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/global_finance/views/global_checkout_screen.dart';
import 'package:skulhub/features/backend/global_finance/views/global_transaction_detail_screen.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/package/package_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/user_subscription_controller.dart';

class UserSubscriptionScreen extends StatefulWidget {
  const UserSubscriptionScreen({super.key});

  @override
  State<UserSubscriptionScreen> createState() => _UserSubscriptionScreenState();
}

class _UserSubscriptionScreenState extends State<UserSubscriptionScreen> {
  // --- Soft Pastel & Modern Palette ---
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF1E2024) : Colors.white;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  final ScrollController _scrollController = ScrollController();
  late UserSubscriptionController _subController;

  @override
  void initState() {
    super.initState();
    final userController = Get.find<UserController>();
    final userId = userController.userData.value?.id ?? '';
    _subController = Get.put(UserSubscriptionController(userId: userId));

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 100) {
        _subController.fetchMoreTransactions();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<UserSubscriptionController>();
    super.dispose();
  }

  /// 🔹 Helper Deteksi Akurat Apakah Paket Ini Adalah Paket Aktif User
  bool _isPackageCurrentPlan(PackageModel pkg) {
    final sub = _subController.subscriptionData.value;
    final user = Get.find<UserController>().userData.value;
    final isPremium = user?.isPremiumActive ?? false;

    // 1. KASUS PAKET FREE:
    if (pkg.id == 'free' || pkg.price == 0) {
      // User dihitung Free jika tidak punya langganan premium yang aktif
      return !isPremium;
    }

    // 2. KASUS PAKET BERBAYAR:
    if (isPremium) {
      // A. Cek dari sub.packageId
      if (sub?.packageId != null && sub!.packageId == pkg.id) {
        return true;
      }
      // B. Cek dari user.subscriptionDetails.packageId
      if (user?.subscriptionDetails?.packageId == pkg.id) {
        return true;
      }
      // C. Cek kecocokan Nama Paket
      if (sub != null && sub.packageName.toLowerCase().trim() == pkg.name.toLowerCase().trim()) {
        return true;
      }
      if (user?.subscriptionDetails?.packageName.toLowerCase().trim() == pkg.name.toLowerCase().trim()) {
        return true;
      }
      // D. Cek kecocokan Tier
      if (user?.subscriptionTier.toLowerCase() == pkg.id.toLowerCase() || user?.subscriptionTier.toLowerCase() == pkg.name.toLowerCase()) {
        return true;
      }
      // E. Fallback jika hanya ada 1 paket berbayar di daftar dan user sedang aktif premium
      final paidPackages = _subController.packages.where((p) => p.id != 'free' && p.price > 0).toList();
      if (paidPackages.length == 1 && paidPackages.first.id == pkg.id) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildAppBar(),
      body: Obx(() {
        if (_subController.isLoading.value) {
          return Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(
              color: _primarySoft,
              backgroundColor: _primarySoft.withOpacity(0.1),
              minHeight: 3,
            ),
          );
        }

        return SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth > 768;
                  final double horizontalPadding = isDesktop ? 32.0 : 20.0;

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: 24.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Kartu Langganan Aktif Saat Ini
                        _buildActiveSubscriptionBanner(
                          context,
                          _subController.subscriptionData.value,
                          isDesktop,
                        ),
                        const SizedBox(height: 36),

                        // 2. Daftar Paket Tersedia (Side-by-side di desktop)
                        _buildAvailablePackagesSection(context, isDesktop),
                        const SizedBox(height: 48),

                        // 3. Riwayat Tagihan / Transaksi
                        _buildBillingHistorySection(context),
                        const SizedBox(height: 40),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- APP BAR ---
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _scaffoldBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () {
          if (GoRouter.of(context).canPop()) {
            context.pop();
          } else {
            Navigator.of(context).pop();
          }
        },
        icon: const Icon(Remix.arrow_left_s_line, size: 24),
      ),
      title: Text(
        AppHelper.translate("subscription_and_billing").toTitleCase(),
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: _textMain,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  // --- ACTIVE SUBSCRIPTION HERO BANNER ---
  Widget _buildActiveSubscriptionBanner(
    BuildContext context,
    UserSubscriptionModel? sub,
    bool isDesktop,
  ) {
    final bool isFree = sub == null || sub.tier.toLowerCase() == 'free' || sub.status == SubscriptionStatus.expired;
    final statusColor = !isFree ? _primarySoft : _emeraldSoft;
    final dateFormat = DateFormat('dd MMM yyyy');

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isDesktop ? 24 : 20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
        boxShadow: [
          if (!_isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isFree ? Remix.shield_user_line : Remix.vip_crown_line,
                  color: statusColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isFree ? "Free Plan" : sub.packageName,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _buildStatusBadge(
                          text: isFree ? "Aktif" : sub.status.name.toTitleCase(),
                          color: statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isFree ? "Anda menggunakan paket dasar. Tingkatkan paket untuk menikmati fitur premium tanpa batas." : "Langganan aktif dan fitur premium dapat digunakan sepenuhnya.",
                      style: TextStyle(fontSize: 12, color: _textSub, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 16),
          Wrap(
            spacing: 32,
            runSpacing: 12,
            children: [
              _buildInfoItem(
                label: "Siklus Penagihan",
                value: isFree ? "Lifetime (Gratis)" : sub.tier.toTitleCase(),
                icon: Remix.calendar_event_line,
              ),
              _buildInfoItem(
                label: "Masa Berlaku",
                value: isFree ? "Selamanya" : dateFormat.format(sub.currentPeriodEnd.toDate()),
                icon: Remix.time_line,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: _textSub),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: _textSub,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // --- AVAILABLE PACKAGES SECTION ---
  Widget _buildAvailablePackagesSection(BuildContext context, bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("available_plans").toTitleCase(),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: _textMain,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "Pilih paket terbaik yang sesuai dengan kebutuhan akademik dan pembelajaran Anda.",
          style: TextStyle(fontSize: 12, color: _textSub),
        ),
        const SizedBox(height: 20),
        Obx(() {
          if (_subController.packages.isEmpty) {
            return const SizedBox.shrink();
          }

          // Urutkan paket dari harga termurah ke termahal
          final packages = List<PackageModel>.from(_subController.packages)
            ..sort((a, b) {
              final priceA = (a.discountPrice > 0 && a.discountPrice < a.price) ? a.discountPrice : a.price;
              final priceB = (b.discountPrice > 0 && b.discountPrice < b.price) ? b.discountPrice : b.price;
              return priceA.compareTo(priceB);
            });

          // Desktop: Horizontal Scrollable Cards
          if (isDesktop) {
            return ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: packages.asMap().entries.map((entry) {
                      final index = entry.key;
                      final pkg = entry.value;
                      return Padding(
                        padding: EdgeInsets.only(
                          right: index == packages.length - 1 ? 0 : 16.0,
                        ),
                        child: SizedBox(
                          width: 320,
                          child: _buildPackageCard(context, pkg),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            );
          }

          // Mobile: Stack Vertikal
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: packages.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return _buildPackageCard(context, packages[index]);
            },
          );
        }),
      ],
    );
  }

  // --- PACKAGE CARD WIDGET ---
  Widget _buildPackageCard(BuildContext context, PackageModel pkg) {
    final bool isCurrentPlan = _isPackageCurrentPlan(pkg);
    final bool isFreePkg = pkg.id == 'free' || pkg.price == 0;

    final hasDiscount = pkg.discountPrice > 0 && pkg.discountPrice < pkg.price;
    final displayPrice = hasDiscount ? pkg.discountPrice : pkg.price;
    final isPopular = pkg.isPopular;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isCurrentPlan ? _primarySoft.withOpacity(_isDark ? 0.08 : 0.04) : _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrentPlan
              ? _primarySoft.withOpacity(0.5)
              : isPopular
              ? _orangeSoft.withOpacity(0.5)
              : _borderColor,
          width: (isCurrentPlan || isPopular) ? 1.5 : 1,
        ),
        boxShadow: [
          if (!_isDark)
            BoxShadow(
              color: isPopular ? _orangeSoft.withOpacity(0.06) : Colors.black.withOpacity(0.02),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card (Nama Paket & Badge)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  pkg.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (isPopular && !isCurrentPlan)
                _buildTag(
                  text: "PALING POPULER",
                  color: _orangeSoft,
                  icon: Remix.fire_fill,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            pkg.description,
            style: TextStyle(fontSize: 12, color: _textSub, height: 1.4),
          ),
          const SizedBox(height: 20),

          // Harga
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                pkg.price == 0
                    ? "Gratis"
                    : NumberFormat.currency(
                        locale: 'id',
                        symbol: 'Rp ',
                        decimalDigits: 0,
                      ).format(displayPrice),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: _textMain,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                pkg.durationDays > 0 ? "/ ${pkg.durationDays} hari" : "/ Selamanya",
                style: TextStyle(
                  fontSize: 12,
                  color: _textSub,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),

          // Diskon jika ada
          if (hasDiscount) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  NumberFormat.currency(
                    locale: 'id',
                    symbol: 'Rp ',
                    decimalDigits: 0,
                  ).format(pkg.price),
                  style: TextStyle(
                    fontSize: 12,
                    color: _textSub,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(width: 8),
                _buildTag(
                  text: "Hemat ${(((pkg.price - pkg.discountPrice) / pkg.price) * 100).round()}%",
                  color: _emeraldSoft,
                ),
              ],
            ),
          ],

          const SizedBox(height: 20),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 20),

          // Daftar Fitur
          Text(
            "Fitur yang Termasuk:",
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _textSub,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          ...pkg.features.map((feature) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: feature.enable ? _emeraldSoft.withOpacity(0.15) : _textSub.withOpacity(0.1),
                    ),
                    child: Icon(
                      feature.enable ? Remix.check_line : Remix.close_line,
                      color: feature.enable ? _emeraldSoft : _textSub.withOpacity(0.4),
                      size: 13,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _cleanFeatureName(feature.name),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: feature.enable ? FontWeight.w500 : FontWeight.w400,
                        color: feature.enable ? _textMain : _textSub.withOpacity(0.5),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 24),

          // ===================================================================
          // 🔹 TOMBOL TINDAKAN (FREE TIER TIDAK MEMILIKI TOMBOL PILIH PAKET)
          // ===================================================================
          SizedBox(
            width: double.infinity,
            child: isCurrentPlan
                ? OutlinedButton.icon(
                    onPressed: null,
                    icon: Icon(Remix.checkbox_circle_fill, size: 15, color: _emeraldSoft),
                    label: Text(
                      "Paket Saat Ini",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _emeraldSoft,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _emeraldSoft.withOpacity(0.35)),
                      backgroundColor: _emeraldSoft.withOpacity(0.08),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  )
                : isFreePkg
                // 🔹 PADA FREE TIER: JANGAN TAMPILKAN TOMBOL PILIH PAKET
                ? const SizedBox.shrink()
                : ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPopular ? _primarySoft : _primarySoft.withOpacity(0.9),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final payload = GlobalCheckoutPayload(
                        category: GlobalTransactionCategory.subscription,
                        itemId: pkg.id,
                        itemName: "${pkg.name} Subscription",
                        description: pkg.description,
                        price: pkg.price,
                        discountPrice: pkg.discountPrice,
                        metadata: {
                          'duration_days': pkg.durationDays,
                          'tier': pkg.id == 'free' ? 'free' : 'premium',
                          'package_id': pkg.id,
                          'package_name': pkg.name,
                        },
                      );

                      AppRoutes.pushGlobalScreen(
                        child: GlobalCheckoutScreen(payload: payload),
                      );
                    },
                    child: const Text(
                      "Pilih Paket",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // --- BILLING HISTORY SECTION ---
  Widget _buildBillingHistorySection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppHelper.translate("billing_history").toTitleCase(),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: _textMain,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_subController.transactions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              children: [
                Icon(
                  Remix.ri_receipt_line,
                  size: 36,
                  color: _textSub.withOpacity(0.3),
                ),
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate("no_records_found"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate("subscription_payments_appear_here"),
                  style: TextStyle(fontSize: 12, color: _textSub),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else ...[
          Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _subController.transactions.length,
              separatorBuilder: (_, __) => Divider(height: 20, thickness: 1, color: _borderColor),
              itemBuilder: (context, index) {
                final trx = _subController.transactions[index];
                final isSuccess = trx.status == GlobalTransactionStatus.succeeded;
                final statusColor = isSuccess ? _emeraldSoft : _orangeSoft;

                // 🔹 Klik riwayat membuka rincian transaksi & bisa resume jika pending
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    await AppRoutes.pushGlobalScreen(
                      child: GlobalTransactionDetailScreen(transaction: trx),
                    );
                    _subController.fetchData();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Remix.file_list_3_line,
                            color: _primarySoft,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trx.itemName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: _textMain,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                DateFormat('dd MMM yyyy, HH:mm').format(trx.createdAt.toDate()),
                                style: TextStyle(
                                  color: _textSub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              NumberFormat.currency(
                                locale: 'id',
                                symbol: 'Rp ',
                                decimalDigits: 0,
                              ).format(trx.amount),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: _textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            _buildStatusBadge(
                              text: trx.status.name.toTitleCase(),
                              color: statusColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Obx(() {
            if (_subController.isFetchingMore.value) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: _primarySoft,
                      strokeWidth: 2,
                    ),
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ],
    );
  }

  // --- HELPER FORMATTING & BADGES ---
  String _cleanFeatureName(String raw) {
    if (raw.contains('_')) {
      return raw.replaceAll('_', ' ').toLowerCase().split(' ').map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '').join(' ');
    }
    return raw;
  }

  Widget _buildStatusBadge({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTag({
    required String text,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
