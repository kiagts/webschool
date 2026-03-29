import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/user/views/parent_profile_screen.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class StudentProfileScreen extends StatefulWidget {
  final UserModel userData;
  const StudentProfileScreen({super.key, required this.userData});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? user = Get.find<UserController>().userData.value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Theme Colors
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final surfaceColor = isDark ? const Color(0xFF262837) : Colors.white;
    final headerTextColor = isDark ? Colors.white : Colors.black87;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey[600];

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 28, color: headerTextColor),
        ),
        title: Text(
          '${AppHelper.translate('student')} ${AppHelper.translate('profile')}'.toTitleCase(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: headerTextColor,
          ),
        ),
        centerTitle: false,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- 1. Profile Header Card ---
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: theme.primaryColor.withOpacity(0.2), width: 2),
                        ),
                        child: ImageWidget(
                          imageUrl: widget.userData.image,
                          bgColor: AppHelper.getBgImageColor(widget.userData.id),
                          initial: AppHelper.getInitials(widget.userData.name),
                          height: 80,
                          width: 80,
                          borderRadius: 80,
                        ),
                      ),
                      const SizedBox(width: 20),
                      // Basic Info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.userData.name ?? "Unknown Name",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: headerTextColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Remix.ri_id_card_line, size: 16, color: labelColor),
                                const SizedBox(width: 6),
                                Text(
                                  "${AppHelper.translate('registration_id')}: ${widget.userData.regId ?? '-'}",
                                  style: TextStyle(color: labelColor, fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // --- 2. Personal Information Section ---
                _buildSectionHeader(context, AppHelper.translate('personal_information')),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      bool isWide = constraints.maxWidth > 600;
                      return Column(
                        children: [
                          _buildGridRow(
                            isWide,
                            _buildInfoTile(context, Remix.calendar_line, 'birthdate', widget.userData.birthdate != null ? AppHelper.dateFormat(timestamp: widget.userData.birthdate, format: 'dd MMMM yyyy') : '-'),
                            _buildInfoTile(context, Remix.men_line, 'gender', widget.userData.gender ?? '-'),
                          ),
                          const SizedBox(height: 20),
                          _buildGridRow(
                            isWide,
                            _buildInfoTile(context, Remix.phone_line, 'phone', widget.userData.phone ?? '-'),
                            _buildInfoTile(context, Remix.map_pin_line, 'address', widget.userData.address ?? '-'),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                const SizedBox(height: 30),

                // --- 3. Parent Information Section (Only for Teachers/Admins) ---
                if (user?.role == 'teacher' || user?.role == 'admin') ...[
                  _buildSectionHeader(context, "Family Information"),
                  if ((widget.userData.fatherDetail?['name'] ?? '') != '') ...[
                    const SizedBox(height: 12),
                    _buildParentCard(context, title: 'Father', type: 'father', data: widget.userData.fatherDetail),
                  ],
                  if ((widget.userData.motherDetail?['name'] ?? '') != '') ...[
                    const SizedBox(height: 16),
                    _buildParentCard(context, title: 'Mother', type: 'mother', data: widget.userData.motherDetail),
                  ],

                  if ((widget.userData.guardianDetail?['name'] ?? '') != '') ...[
                    const SizedBox(height: 16),
                    _buildParentCard(context, title: 'Guardian', type: 'guardian', data: widget.userData.guardianDetail),
                  ],
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildSectionHeader(BuildContext context, String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
      ),
    );
  }

  Widget _buildGridRow(bool isWide, Widget child1, Widget child2) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child1),
          const SizedBox(width: 24),
          Expanded(child: child2),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          child1,
          const SizedBox(height: 20),
          child2,
        ],
      );
    }
  }

  Widget _buildInfoTile(BuildContext context, IconData icon, String labelKey, String value) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark ? Colors.grey.shade500 : Colors.grey[600];
    final valueColor = isDark ? Colors.white : Colors.black87;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: Theme.of(context).primaryColor),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate(labelKey).toTitleCase(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: labelColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: valueColor,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParentCard(BuildContext context, {required String title, required String type, Map? data}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surfaceColor = isDark ? const Color(0xFF262837) : Colors.white;

    if (data == null || (data['name'] ?? '').isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? const Color(0xFF35384B) : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${AppHelper.translate(type).toTitleCase()} ${AppHelper.translate('information')}",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              // Async "View Profile" Button logic
              FutureBuilder(
                future: dbRefs.studentParentRef.where('relation_type', isEqualTo: type).where('student_id', isEqualTo: widget.userData.id ?? fiEqualSafety).get(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));
                  }

                  if (snapshot.hasData && snapshot.data!.size > 0) {
                    StudentParentModel dataSP = StudentParentModel.fromFirestore(snapshot.data!.docs.first);

                    return FutureBuilder<DocumentSnapshot>(
                      future: dbRefs.userRef.doc(dataSP.parentId).get(),
                      builder: (context, userSnapshot) {
                        if (userSnapshot.hasData && userSnapshot.data != null && userSnapshot.data!.exists) {
                          UserModel dataP = UserModel.fromFirestore(userSnapshot.data!);
                          return TextButton(
                            onPressed: () => AppRoutes.pushGlobalScreen(
                              child: ParentProfileScreen(userData: dataP),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.primaryColor,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              backgroundColor: theme.primaryColor.withOpacity(0.1),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: Row(
                              children: [
                                Text(AppHelper.translate('view_profile'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                const SizedBox(width: 4),
                                const Icon(Remix.arrow_right_line, size: 14),
                              ],
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
          Divider(
            height: 24,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              bool isWide = constraints.maxWidth > 500;
              return Column(
                children: [
                  _buildGridRow(
                    isWide,
                    _buildInfoTile(context, Remix.user_smile_line, 'name', data['name'] ?? '-'),
                    _buildInfoTile(context, Remix.briefcase_line, 'occupation', data['occupation'] ?? '-'),
                  ),
                  const SizedBox(height: 20),
                  _buildGridRow(
                    isWide,
                    _buildInfoTile(context, Remix.phone_line, 'phone', data['phone'] ?? '-'),
                    _buildInfoTile(context, Remix.map_pin_line, 'address', data['address'] ?? '-'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
