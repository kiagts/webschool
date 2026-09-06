import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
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
  // Aksen utama soft modern minimalis
  static const Color accentColor = Color(0xFFE56A63);

  late TabController _tabController;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _softBg => _isDark ? const Color(0xFF252525) : const Color(0xFFF9FAFB);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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

    final currentUserController = Get.find<UserController>();
    final bool isCurrentUser = currentUserController.userData.value?.id == widget.userId;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // 1. APPBAR DI LEVEL SCAFFOLD AGAR FULL WIDTH[cite: 8]
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 24, color: _textMain),
        ),
        centerTitle: true,
        title: Text(
          AppHelper.translate("user_profile_caps"),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _textSub,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: accentColor, strokeWidth: 2));
        }

        final user = controller.userData.value;
        if (user == null) return _buildErrorState();

        // 2. KONTEN DIBATASI MAKSIMAL 800px DI TENGAH[cite: 8]
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: NestedScrollView(
              physics: const BouncingScrollPhysics(),
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  // Header Profil (Foto, Nama, Bio, Tombol)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 32.0 : 20.0, vertical: 16.0),
                      child: _buildProfileHeader(user, isCurrentUser),
                    ),
                  ),

                  // Pinned Tab Bar
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SliverAppBarDelegate(
                      TabBar(
                        controller: _tabController,
                        labelColor: _textMain,
                        unselectedLabelColor: _textSub,
                        indicatorColor: _textMain,
                        indicatorSize: TabBarIndicatorSize.label,
                        indicatorWeight: 1.5,
                        dividerColor: Colors.transparent,
                        // Menghilangkan splash & hover pada Tab
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: MaterialStateProperty.all(Colors.transparent),
                        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        tabs: const [
                          Tab(text: 'Overview'),
                          Tab(text: 'Subscription'),
                          Tab(text: 'Biometric'),
                        ],
                      ),
                      _scaffoldBg,
                    ),
                  ),
                ];
              },
              // 3. TAB VIEW TANPA HORIZONTAL SCROLL
              body: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(), // Mematikan gestur geser kiri-kanan
                children: [
                  _buildOverviewTab(user, isDesktop),
                  _buildSubscriptionTab(controller.subscriptionData.value, isDesktop),
                  _buildSecurityTab(user, isDesktop),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // 1. KONTEN HEADER PROFIL
  // ===========================================================================
  Widget _buildProfileHeader(UserModel user, bool isCurrentUser) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Foto Profil
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accentColor.withOpacity(0.2), width: 2),
          ),
          child: ImageWidget(
            imageUrl: user.image,
            width: 90,
            height: 90,
            borderRadius: 45,
            bgColor: AppHelper.getBgImageColor(user.id),
            initialFontSize: 28,
            initial: AppHelper.getInitials(user.name),
          ),
        ),
        const SizedBox(height: 16),

        // Nama & Role
        Text(
          user.name ?? 'Unknown User',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: _textMain),
        ),
        const SizedBox(height: 4),
        Text(
          (user.role ?? 'User').toTitleCase(),
          style: TextStyle(fontSize: 13, color: _textSub, fontWeight: FontWeight.w500),
        ),

        // Bio
        if (user.description != null && user.description!.isNotEmpty) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              user.description!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textMain.withOpacity(0.8), height: 1.4),
            ),
          ),
        ],

        const SizedBox(height: 24),

        // 4. TOMBOL AKSI TANPA HOVER / SPLASH
        if (isCurrentUser)
          GestureDetector(
            onTap: () {
              AppRoutes.pushGlobalScreen(
                child: const UserAccountScreen(),
              );
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: double.infinity,
              height: 42,
              decoration: BoxDecoration(
                color: _softBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.edit_box_line, size: 16, color: _textMain),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("edit_profile"),
                    style: TextStyle(color: _textMain, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: user.online ? Colors.green.withOpacity(0.1) : _softBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              user.online ? "Online" : "Offline",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: user.online ? Colors.green.shade600 : _textSub),
            ),
          ),
      ],
    );
  }

  // ===========================================================================
  // 2. KONTEN TAB
  // ===========================================================================

  Widget _buildOverviewTab(UserModel user, bool isDesktop) {
    final dateFormat = DateFormat('dd MMMM yyyy');
    final double padding = isDesktop ? 32.0 : 20.0;

    return ListView(
      padding: EdgeInsets.all(padding),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildBorderlessTile(Remix.mail_line, AppHelper.translate("email_address"), user.email ?? '-'),
        _buildBorderlessTile(Remix.phone_line, "Phone Number", user.phone ?? '-'),
        _buildBorderlessTile(Remix.user_smile_line, "Gender", (user.gender ?? 'Unknown').toTitleCase()),
        _buildBorderlessTile(Remix.calendar_event_line, AppHelper.translate("date_of_birth"), user.birthdate != null ? dateFormat.format(user.birthdate!.toDate()) : '-'),
        _buildBorderlessTile(Remix.briefcase_4_line, "Occupation", (user.occupation ?? '-').toTitleCase()),
        _buildBorderlessTile(Remix.map_pin_line, "Address", user.address ?? '-'),
      ],
    );
  }

  Widget _buildSubscriptionTab(UserSubscriptionModel? sub, bool isDesktop) {
    final bool isFree = sub == null || sub.tier.toLowerCase() == 'free' || sub.status == SubscriptionStatus.expired;
    final statusColor = !isFree ? accentColor : _textSub;
    final dateFormat = DateFormat('MMM dd, yyyy');
    final double padding = isDesktop ? 32.0 : 20.0;

    return ListView(
      padding: EdgeInsets.all(padding),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: !isFree ? accentColor.withOpacity(0.04) : _softBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isFree ? AppHelper.translate("free_tier_caps") : sub.packageName.toUpperCase(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: !isFree ? accentColor : _textMain),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      isFree ? "Active" : sub.status.name.toTitleCase(),
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("tier_label"),
                          style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isFree ? AppHelper.translate("basic_access") : sub.tier.toTitleCase(),
                          style: TextStyle(color: _textMain, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("valid_until"),
                          style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isFree ? "Lifetime" : dateFormat.format(sub.currentPeriodEnd.toDate()),
                          style: TextStyle(color: _textMain, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityTab(UserModel user, bool isDesktop) {
    final double padding = isDesktop ? 32.0 : 20.0;
    final bool isCounselor = user.isCounselor;

    return ListView(
      padding: EdgeInsets.all(padding),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Text(
          AppHelper.translate("access_configurations"),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
        ),
        const SizedBox(height: 16),
        _buildBorderlessTile(
          Remix.fingerprint_line,
          AppHelper.translate("face_authentication"),
          AppHelper.translate("configured_for_self_attendance"),
          trailingIcon: Remix.checkbox_circle_fill,
          trailingColor: Colors.green,
        ),
        _buildBorderlessTile(
          Remix.shield_user_line,
          AppHelper.translate("counselor_access"),
          isCounselor ? "Enabled" : "Disabled",
          trailingIcon: isCounselor ? Remix.checkbox_circle_fill : Remix.close_circle_fill,
          trailingColor: isCounselor ? Colors.green : _textSub.withOpacity(0.3),
        ),
        _buildBorderlessTile(
          Remix.file_chart_line,
          "Report Visibility",
          user.canShowTeacherAttendaceReport ? AppHelper.translate("can_view_attendance_reports") : "Standard visibility",
        ),
      ],
    );
  }

  // ===========================================================================
  // 3. WIDGET HELPERS
  // ===========================================================================

  Widget _buildBorderlessTile(IconData icon, String title, String subtitle, {IconData? trailingIcon, Color? trailingColor}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _softBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: _textSub),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (trailingIcon != null) Icon(trailingIcon, size: 18, color: trailingColor),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.error_warning_line, size: 40, color: _textSub.withOpacity(0.3)),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate("user_not_found"),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SLIVER DELEGATE UNTUK PINNED TABBAR
// -----------------------------------------------------------------------------
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);

  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}
