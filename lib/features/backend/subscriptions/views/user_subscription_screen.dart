import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart'; // Pastikan path import ini benar
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/global_finance/views/global_checkout_screen.dart';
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
  // --- Futuristic Soft Palette ---
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);
  final Color _orangeSoft = const Color(0xFFFF9800);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(() {
        if (_subController.isLoading.value) {
          return Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(color: _primarySoft, minHeight: 2),
          );
        }

        return SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth > 800;
                  final double padding = isDesktop ? 32.0 : 20.0;

                  return Padding(
                    padding: EdgeInsets.all(padding),
                    child: isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Kiri: Active Plan & Packages
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSubscriptionCard(context, _subController.subscriptionData.value),
                                    const SizedBox(height: 32),
                                    _buildAvailablePackages(context),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 32),
                              // Kanan: Transaksi
                              Expanded(
                                flex: 7,
                                child: _buildTransactionSection(context),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSubscriptionCard(context, _subController.subscriptionData.value),
                              const SizedBox(height: 24),
                              _buildAvailablePackages(context),
                              const SizedBox(height: 32),
                              _buildTransactionSection(context),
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

  // --- COMPACT APP BAR ---
  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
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
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Text(
        AppHelper.translate("subscription_and_billing"),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
      ),
    );
  }

  // --- KARTU LANGGANAN AKTIF ---
  Widget _buildSubscriptionCard(BuildContext context, UserSubscriptionModel? sub) {
    final bool isFree = sub == null || sub.tier.toLowerCase() == 'free' || sub.status == SubscriptionStatus.expired;
    final statusColor = !isFree ? _primarySoft : _textSub;
    final dateFormat = DateFormat('MMM dd, yyyy');

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: _primarySoft.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  isFree ? "FREE PLAN" : sub.packageName.toUpperCase(),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                ),
              ),
              _buildCompactBadge(
                icon: isFree ? Remix.shield_check_line : Remix.vip_crown_line,
                text: isFree ? "Active" : sub.status.name.toTitleCase(),
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _buildDetailInfo('Billing Cycle', isFree ? "Lifetime" : sub.tier.toTitleCase())),
              Expanded(child: _buildDetailInfo('Valid Until', isFree ? "Forever" : dateFormat.format(sub.currentPeriodEnd.toDate()))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: _textMain, fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  // --- DAFTAR PAKET TERSEDIA ---
  Widget _buildAvailablePackages(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("available_plans").toTitleCase(),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
        ),
        const SizedBox(height: 16),
        Obx(() {
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _subController.packages.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return _buildPackageCard(context, _subController.packages[index]);
            },
          );
        }),
      ],
    );
  }

  Widget _buildPackageCard(BuildContext context, PackageModel pkg) {
    final sub = _subController.subscriptionData.value;

    bool isCurrentPlan = false;
    if (pkg.id == 'free' && (sub == null || sub.tier == 'free' || sub.status == SubscriptionStatus.expired)) {
      isCurrentPlan = true;
    } else if (sub != null && sub.packageId == pkg.id && sub.hasAccess) {
      isCurrentPlan = true;
    }

    final hasDiscount = pkg.discountPrice > 0 && pkg.discountPrice < pkg.price;
    final displayPrice = hasDiscount ? pkg.discountPrice : pkg.price;
    final isPopular = pkg.isPopular;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isCurrentPlan ? _primarySoft.withOpacity(0.04) : (_isDark ? const Color(0xFF1E1E1E) : _cardBg),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrentPlan
              ? _primarySoft.withOpacity(0.5)
              : isPopular
              ? _primarySoft.withOpacity(0.3)
              : _borderColor,
          width: isCurrentPlan || isPopular ? 1.5 : 1,
        ),
        boxShadow: [if (!_isDark && !isCurrentPlan) BoxShadow(color: _textMain.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                pkg.name,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
              ),
              if (isPopular && !isCurrentPlan) _buildCompactBadge(icon: Remix.fire_line, text: "POPULAR", color: _orangeSoft),
            ],
          ),
          const SizedBox(height: 6),
          Text(pkg.description, style: TextStyle(fontSize: 11, color: _textSub, height: 1.4)),
          const SizedBox(height: 16),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                pkg.price == 0 ? "Free" : NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(displayPrice),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.5),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Text(
                  pkg.durationDays > 0 ? " / ${pkg.durationDays} days" : " / Lifetime",
                  style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          if (hasDiscount)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(pkg.price),
                style: TextStyle(fontSize: 11, color: _textSub, decoration: TextDecoration.lineThrough),
              ),
            ),

          const SizedBox(height: 16),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 16),

          ...pkg.features.map((feature) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    feature.enable ? Remix.check_line : Remix.close_line,
                    color: feature.enable ? _emeraldSoft : _textSub.withOpacity(0.3),
                    size: 14,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      feature.name,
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

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isCurrentPlan ? _borderColor : _primarySoft,
                foregroundColor: isCurrentPlan ? _textMain : Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              // ---> PERUBAHAN NAVIGASI KE GLOBAL CHECKOUT <---
              onPressed: isCurrentPlan
                  ? null
                  : () {
                      // 1. Siapkan data payload sesuai format GlobalCheckoutPayload
                      final payload = GlobalCheckoutPayload(
                        category: GlobalTransactionCategory.subscription, // Kategori transaksi
                        itemId: pkg.id,
                        itemName: "${pkg.name} Subscription",
                        description: pkg.description,
                        price: pkg.price,
                        discountPrice: pkg.discountPrice,
                        metadata: {
                          'duration_days': pkg.durationDays, // Simpan info tambahan di metadata
                        },
                      );

                      // 2. Navigasi ke layar checkout dengan membawa payload
                      AppRoutes.pushGlobalScreen(
                        child: GlobalCheckoutScreen(payload: payload),
                      );
                    },
              child: Text(
                isCurrentPlan ? "Current Plan" : "Select Plan",
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- DAFTAR TRANSAKSI ---
  Widget _buildTransactionSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("billing_history").toTitleCase(),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
        ),
        const SizedBox(height: 16),
        if (_subController.transactions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(Remix.file_list_3_line, size: 32, color: _textSub.withOpacity(0.3)),
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate("no_records_found"),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                ),
                const SizedBox(height: 6),
                Text(AppHelper.translate("subscription_payments_appear_here"), style: TextStyle(fontSize: 12, color: _textSub)),
              ],
            ),
          )
        else ...[
          Container(
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _subController.transactions.length,
              separatorBuilder: (context, index) => Divider(height: 24, thickness: 1, color: _borderColor),
              itemBuilder: (context, index) {
                final trx = _subController.transactions[index];
                final isSuccess = trx.status == GlobalTransactionStatus.succeeded;
                final statusColor = isSuccess ? _emeraldSoft : _orangeSoft;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Remix.ri_receipt_line, color: _primarySoft, size: 16),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trx.itemName,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('MMM dd, yyyy').format(trx.createdAt.toDate()),
                            style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(trx.amount),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
                        ),
                        const SizedBox(height: 6),
                        _buildCompactBadge(icon: null, text: trx.status.name.toTitleCase(), color: statusColor),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          Obx(() {
            if (_subController.isFetchingMore.value) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator(color: _primarySoft, strokeWidth: 2)),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ],
    );
  }

  // --- REUSABLE COMPACT BADGE ---
  Widget _buildCompactBadge({IconData? icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}
