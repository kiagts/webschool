import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/global_finance/views/global_checkout_screen.dart';
import 'package:skulhub/features/backend/global_finance/views/global_transaction_detail_screen.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/user/badge_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/user_profile_controller.dart';
import 'user_account_screen.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final Color _amberGold = const Color(0xFFF59E0B);
  final Color _emeraldSoft = AppTheme.successColor;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _softBg => _isDark ? const Color(0xFF262837) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    Get.put(UserProfileController(userId: widget.userId), tag: widget.userId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    Get.delete<UserProfileController>(tag: widget.userId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<UserProfileController>(tag: widget.userId);
    final currentUser = Get.find<UserController>().userData.value;
    final bool isCurrentUser = currentUser?.id == widget.userId;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildSocialAppBar(controller),
      body: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).primaryColor,
              strokeWidth: 2.5,
            ),
          );
        }

        final user = controller.userData.value;
        if (user == null) return _buildErrorState();

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: NestedScrollView(
              physics: const BouncingScrollPhysics(),
              headerSliverBuilder: (context, _) {
                return [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isDesktop ? 32.0 : 20.0,
                        vertical: 12.0,
                      ),
                      child: Column(
                        children: [
                          // 1. Header Profil ala Instagram / TikTok
                          _buildProfileHeader(user, isCurrentUser, controller),
                          const SizedBox(height: 16),

                          // 2. Kartu Dompet E-Wallet Digital
                          _buildWalletCard(controller, isCurrentUser),
                          const SizedBox(height: 16),

                          // 3. Story Highlights Lencana Terbuka
                          if (controller.unlockedBadges.isNotEmpty) ...[
                            _buildBadgesStoryReel(controller),
                            const SizedBox(height: 12),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // 4. Tab Bar Ramping & Pinned
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SliverAppBarDelegate(
                      Container(
                        color: _scaffoldBg,
                        child: TabBar(
                          controller: _tabController,
                          labelColor: _textMain,
                          unselectedLabelColor: _textSub,
                          indicatorColor: Theme.of(context).primaryColor,
                          indicatorWeight: 2.0,
                          indicatorSize: TabBarIndicatorSize.label,
                          dividerColor: _borderColor,
                          labelStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: MaterialStateProperty.all(Colors.transparent),
                          tabs: const [
                            Tab(
                              height: 42,
                              iconMargin: EdgeInsets.only(bottom: 2),
                              icon: Icon(Remix.file_list_3_line, size: 17),
                              text: "Riwayat",
                            ),
                            Tab(
                              height: 42,
                              iconMargin: EdgeInsets.only(bottom: 2),
                              icon: Icon(Remix.medal_line, size: 17),
                              text: "Lencana",
                            ),
                            Tab(
                              height: 42,
                              iconMargin: EdgeInsets.only(bottom: 2),
                              icon: Icon(Remix.user_3_line, size: 17),
                              text: "Akun",
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ];
              },
              body: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildTransactionsTab(controller),
                  _buildBadgesTab(controller),
                  _buildAccountTab(user, controller.subscriptionData.value),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- APPBAR SOSIAL MEDIA ---
  PreferredSizeWidget _buildSocialAppBar(UserProfileController controller) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: Icon(Remix.arrow_left_s_line, size: 24, color: _textMain),
      ),
      title: Obx(() {
        final name = controller.userData.value?.name ?? 'User';
        return Text(
          "@${name.toLowerCase().replaceAll(' ', '')}",
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _textMain,
            letterSpacing: -0.2,
          ),
        );
      }),
      actions: [
        IconButton(
          onPressed: () => controller.fetchUserProfile(),
          icon: Icon(Remix.refresh_line, size: 20, color: _textMain),
        ),
      ],
    );
  }

  // --- HEADER PROFIL ---
  Widget _buildProfileHeader(
    UserModel user,
    bool isCurrentUser,
    UserProfileController controller,
  ) {
    final bool isPremium = user.isPremiumActive;
    final wallet = controller.userWallet.value;
    final reputation = controller.userProfile.value?.reputationPoints ?? 0;
    final badgesCount = controller.unlockedBadges.length;

    return Column(
      children: [
        // Avatar dengan Gradient Story Ring
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              padding: const EdgeInsets.all(3.0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isPremium
                    ? AppTheme.primaryGradient
                    : const LinearGradient(
                        colors: [Color(0xFF00B4DB), Color(0xFF0083B0)],
                      ),
              ),
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _scaffoldBg,
                ),
                child: ImageWidget(
                  imageUrl: user.image,
                  width: 84,
                  height: 84,
                  borderRadius: 42,
                  bgColor: AppHelper.getBgImageColor(user.id),
                  initialFontSize: 28,
                  initial: AppHelper.getInitials(user.name),
                ),
              ),
            ),
            if (isPremium)
              Container(
                padding: const EdgeInsets.all(4.5),
                decoration: BoxDecoration(
                  color: _amberGold,
                  shape: BoxShape.circle,
                  border: Border.all(color: _scaffoldBg, width: 2),
                ),
                child: const Icon(
                  Remix.vip_crown_fill,
                  size: 13,
                  color: Colors.white,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Nama & Status Badge
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                user.name ?? 'Unknown User',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (isPremium)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_amberGold, Colors.orangeAccent],
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  "PRO",
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),

        // Role & Bio
        Text(
          (user.role ?? 'Pelajar').toTitleCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _textSub,
          ),
        ),
        if (user.description != null && user.description!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              user.description!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: _textMain.withOpacity(0.85),
                height: 1.35,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Metrik Statistik
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatColumn("Reputasi", reputation.toString(), Remix.fire_line),
              _buildStatDivider(),
              _buildStatColumn("Lencana", badgesCount.toString(), Remix.medal_line),
              _buildStatDivider(),
              _buildStatColumn(
                "Saldo",
                NumberFormat.compactCurrency(locale: 'id', symbol: 'Rp ').format(wallet?.balance ?? 0),
                Remix.wallet_3_line,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Tombol Aksi yang Ramping
        if (isCurrentUser)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () => _openTopUpSheet(context, controller),
                    icon: const Icon(Remix.add_circle_line, size: 15),
                    label: const Text(
                      "Top Up Saldo",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 38,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      AppRoutes.pushGlobalScreen(
                        child: const UserAccountScreen(),
                      );
                    },
                    icon: Icon(Remix.edit_box_line, size: 15, color: _textMain),
                    label: Text(
                      "Edit Profil",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                        letterSpacing: -0.1,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _borderColor),
                      backgroundColor: _softBg,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildStatColumn(String label, String value, IconData icon) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: _textSub),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _textMain,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: _textSub,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(
      width: 1,
      height: 22,
      color: _borderColor,
    );
  }

  // --- KARTU E-WALLET DIGITAL ---
  Widget _buildWalletCard(
    UserProfileController controller,
    bool isCurrentUser,
  ) {
    final wallet = controller.userWallet.value;
    final balance = wallet?.balance ?? 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isDark ? [const Color(0xFF262837), const Color(0xFF1A1C28)] : [const Color(0xFF3B414B), const Color(0xFF22262E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Remix.wallet_line,
                      color: Colors.white,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    "SkulHub E-Wallet",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _emeraldSoft.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: _emeraldSoft,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      wallet?.status.name.toUpperCase() ?? 'ACTIVE',
                      style: TextStyle(
                        color: _emeraldSoft,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            "Total Saldo Tersedia",
            style: TextStyle(
              color: Colors.white.withOpacity(0.65),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                NumberFormat.currency(
                  locale: 'id',
                  symbol: 'Rp ',
                  decimalDigits: 0,
                ).format(balance),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              if (isCurrentUser)
                SizedBox(
                  height: 32,
                  child: ElevatedButton.icon(
                    onPressed: () => _openTopUpSheet(context, controller),
                    icon: const Icon(Remix.add_line, size: 13),
                    label: const Text("Isi Saldo"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black87,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // --- STORY REEL LENCANA TERBUKA ---
  Widget _buildBadgesStoryReel(UserProfileController controller) {
    final unlockedList = controller.unlockedBadges;
    if (unlockedList.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Lencana Koleksi",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            Text(
              "${unlockedList.length}/${controller.allBadges.length} Terbuka",
              style: TextStyle(fontSize: 11, color: _textSub),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 80,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: unlockedList.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final badge = unlockedList[index];
              return GestureDetector(
                onTap: () => _showBadgeDetail(context, badge, isUnlocked: true),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      padding: const EdgeInsets.all(2.0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _amberGold.withOpacity(0.6),
                          width: 1.8,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: badge.imageUrl.isNotEmpty
                            ? Image.network(badge.imageUrl, fit: BoxFit.cover)
                            : Container(
                                color: _amberGold.withOpacity(0.15),
                                child: Icon(
                                  Remix.medal_fill,
                                  color: _amberGold,
                                  size: 24,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 60,
                      child: Text(
                        badge.name,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- TAB 1: RIWAYAT TRANSAKSI (KLIK ITEM MEMBUKA TRANSACTION DETAIL) ---
  Widget _buildTransactionsTab(UserProfileController controller) {
    if (controller.transactions.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _softBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Remix.file_list_3_line,
                  size: 26,
                  color: _textSub.withOpacity(0.4),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Belum ada riwayat transaksi",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                "Semua transaksi top-up atau langganan akan tercatat di sini.",
                style: TextStyle(fontSize: 11, color: _textSub),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      itemCount: controller.transactions.length,
      separatorBuilder: (_, __) => Divider(height: 16, color: _borderColor),
      itemBuilder: (context, index) {
        final trx = controller.transactions[index];
        final isSucceeded = trx.status == GlobalTransactionStatus.succeeded;
        final statusColor = isSucceeded ? _emeraldSoft : _amberGold;

        // 🔹 InkWell untuk membuka detail transaksi & melanjutkan pembayaran jika pending
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await AppRoutes.pushGlobalScreen(
              child: GlobalTransactionDetailScreen(transaction: trx),
            );
            controller.fetchUserProfile();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: (trx.category == GlobalTransactionCategory.topUp ? _emeraldSoft : Theme.of(context).primaryColor).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    trx.category == GlobalTransactionCategory.topUp ? Remix.wallet_3_line : Remix.vip_crown_line,
                    color: trx.category == GlobalTransactionCategory.topUp ? _emeraldSoft : Theme.of(context).primaryColor,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trx.itemName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: _textMain,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('dd MMM yyyy, HH:mm').format(trx.createdAt.toDate()),
                        style: TextStyle(color: _textSub, fontSize: 10.5),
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
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        trx.status.name.toTitleCase(),
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- TAB 2: GALERI LENCANA ---
  Widget _buildBadgesTab(UserProfileController controller) {
    final badges = controller.sortedBadges;

    if (badges.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Remix.medal_line, size: 32, color: _textSub.withOpacity(0.3)),
              const SizedBox(height: 8),
              Text(
                "Belum Ada Lencana Tersedia",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.72,
      ),
      itemCount: badges.length,
      itemBuilder: (context, index) {
        final badge = badges[index];
        final bool isUnlocked = controller.isBadgeUnlocked(badge.id);

        return GestureDetector(
          onTap: () => _showBadgeDetail(context, badge, isUnlocked: isUnlocked),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: isUnlocked ? _cardBg : (_isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isUnlocked ? _amberGold.withOpacity(0.35) : _borderColor,
                width: isUnlocked ? 1.2 : 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Opacity(
                        opacity: isUnlocked ? 1.0 : 0.35,
                        child: badge.imageUrl.isNotEmpty
                            ? Image.network(badge.imageUrl, width: 32, height: 32, fit: BoxFit.contain)
                            : Icon(
                                Remix.medal_fill,
                                color: isUnlocked ? _amberGold : Colors.grey,
                                size: 32,
                              ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        badge.name,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isUnlocked ? _textMain : _textSub.withOpacity(0.6),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isUnlocked ? "+${badge.bonusPoints} Poin" : "Terkunci",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: isUnlocked ? _emeraldSoft : _textSub,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isUnlocked)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Remix.lock_2_fill, size: 10, color: _textSub),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- TAB 3: DETAIL AKUN & LANGGANAN ---
  Widget _buildAccountTab(UserModel user, UserSubscriptionModel? sub) {
    final isFree = sub == null || sub.tier.toLowerCase() == 'free';
    final dateFormat = DateFormat('dd MMM yyyy');

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isFree ? _softBg : _amberGold.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isFree ? _borderColor : _amberGold.withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Remix.vip_crown_fill,
                size: 22,
                color: isFree ? _textSub : _amberGold,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isFree ? "Free Plan" : sub.packageName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isFree ? "Akses fitur dasar pembelajaran" : "Berlaku hingga ${dateFormat.format(sub.currentPeriodEnd.toDate())}",
                      style: TextStyle(fontSize: 10.5, color: _textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildInfoTile(Remix.mail_line, "Email", user.email ?? '-'),
        _buildInfoTile(Remix.phone_line, "Nomor HP", user.phone ?? '-'),
        _buildInfoTile(Remix.genderless_line, "Gender", (user.gender ?? 'Unknown').toTitleCase()),
        _buildInfoTile(Remix.map_pin_line, "Alamat", user.address ?? '-'),
      ],
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _textSub),
          const SizedBox(width: 10),
          Text(title, style: TextStyle(fontSize: 11.5, color: _textSub)),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  // --- MODAL BOTTOM SHEET TOP UP SALDO ---
  void _openTopUpSheet(BuildContext context, UserProfileController controller) {
    final TextEditingController amountController = TextEditingController();
    final List<double> presetAmounts = [
      20000,
      50000,
      100000,
      200000,
      500000,
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                top: 16,
                left: 20,
                right: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Isi Saldo E-Wallet",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "Pilih nominal instan atau masukkan jumlah yang diinginkan:",
                    style: TextStyle(fontSize: 11.5, color: _textSub),
                  ),
                  const SizedBox(height: 14),

                  // Pilihan Nominal Cepat
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: presetAmounts.map((amount) {
                      return ActionChip(
                        backgroundColor: _softBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: _borderColor),
                        ),
                        label: Text(
                          NumberFormat.currency(
                            locale: 'id',
                            symbol: 'Rp ',
                            decimalDigits: 0,
                          ).format(amount),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _textMain,
                          ),
                        ),
                        onPressed: () {
                          amountController.text = amount.toInt().toString();
                          setModalState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Input Nominal dengan AppDecoration
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: "Nominal Top-Up",
                      hintText: "Contoh: 100000",
                      prefixIcon: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Text(
                          "Rp",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _textMain,
                          ),
                        ),
                      ),
                      borderRadius: 12,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Tombol Lanjut ke Global Checkout
                  Container(
                    width: double.infinity,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () {
                        final parsed = double.tryParse(amountController.text);
                        if (parsed == null || parsed < 10000) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Minimal top-up adalah Rp 10.000"),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        Navigator.pop(ctx);

                        final payload = GlobalCheckoutPayload(
                          category: GlobalTransactionCategory.topUp,
                          itemId: "TOPUP-${controller.userId}",
                          itemName: "Top-Up Saldo E-Wallet",
                          description: "Pengisian Saldo E-Wallet SkulHub",
                          price: parsed,
                          discountPrice: 0.0,
                          metadata: {
                            'topup_amount': parsed,
                            'user_id': controller.userId,
                          },
                        );

                        AppRoutes.pushGlobalScreen(
                          child: GlobalCheckoutScreen(payload: payload),
                        );
                      },
                      child: const Text(
                        "Lanjut Pembayaran",
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // --- POPUP DETAIL LENCANA ---
  void _showBadgeDetail(
    BuildContext context,
    BadgeModel badge, {
    required bool isUnlocked,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isUnlocked ? _amberGold.withOpacity(0.12) : Colors.grey.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isUnlocked ? Remix.medal_fill : Remix.lock_2_line,
                color: isUnlocked ? _amberGold : Colors.grey,
                size: 42,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              badge.name,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              badge.description,
              style: TextStyle(fontSize: 11.5, color: _textSub, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isUnlocked ? _emeraldSoft.withOpacity(0.1) : _amberGold.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isUnlocked ? _emeraldSoft.withOpacity(0.25) : _amberGold.withOpacity(0.2),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    isUnlocked ? "✨ Lencana Terbuka" : "🔒 Cara Mendapatkan:",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: isUnlocked ? _emeraldSoft : _amberGold,
                    ),
                  ),
                  if (!isUnlocked && badge.triggerAction.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      "Selesaikan ${badge.triggerAction.replaceAll('_', ' ').toTitleCase()} sebanyak ${badge.targetCount}x",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 3),
                  Text(
                    "Hadiah: +${badge.bonusPoints} Reputasi",
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSub,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Tutup", style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.error_warning_line, size: 38, color: _textSub.withOpacity(0.3)),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("user_not_found"),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SLIVER DELEGATE UNTUK PINNED TABBAR (44px)
// -----------------------------------------------------------------------------
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._widget);

  final Widget _widget;

  @override
  double get minExtent => 44.0;
  @override
  double get maxExtent => 44.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return _widget;
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}
