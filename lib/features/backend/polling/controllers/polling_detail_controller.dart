import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../views/polling_vote_screen.dart';

class PollingDetailController extends GetxController {
  final String pollingId;
  PollingDetailController({required this.pollingId});

  final dbRefs = Get.find<FirestoreReferences>();
  final pollingData = Rxn<PollingModel>();
  final isLoading = true.obs;

  StreamSubscription? _pollingSubscription;

  final tokenInputController = TextEditingController();
  final isTokenError = false.obs;

  @override
  void onInit() {
    super.onInit();
    _initData();
  }

  @override
  void onClose() {
    _pollingSubscription?.cancel();
    tokenInputController.dispose();
    super.onClose();
  }

  void _initData() {
    isLoading.value = true;
    _pollingSubscription = dbRefs.pollingRef.doc(pollingId).snapshots().listen((snapshot) {
      if (snapshot.exists) {
        pollingData.value = PollingModel.fromFirestore(snapshot);
      }
      isLoading.value = false;
    });
  }

  int calculateTotalVotes(PollingModel p) {
    return p.options?.fold(0, (sum, opt) => (sum ?? 0) + opt.voteCount) ?? 0;
  }

  void showCandidateDetail(BuildContext context, PollingOption opt, int paslonNumber) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primarySoft = const Color(0xFF5B8DEF);
    final textMain = Theme.of(context).colorScheme.onSurface;
    final textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: scaffoldBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).padding.bottom),
          child: FractionallySizedBox(
            heightFactor: 0.65,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      ImageWidget(imageUrl: opt.image, width: 80, height: 80, borderRadius: 16, bgColor: primarySoft.withOpacity(0.1), initialFontSize: 24, initial: AppHelper.getInitials(opt.name)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                              child: Text(
                                "Kandidat #$paslonNumber",
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primarySoft),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              opt.name,
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textMain, letterSpacing: -0.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("vision_and_mission"),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textMain),
                        ),
                        const SizedBox(height: 12),
                        Text(opt.description != null && opt.description!.isNotEmpty ? opt.description! : "Kandidat ini belum mencantumkan visi dan misi.", style: TextStyle(fontSize: 13, height: 1.6, color: textSub)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void showTokenValidationDialog(BuildContext context, PollingModel polling) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primarySoft = const Color(0xFF5B8DEF);
    final roseSoft = const Color(0xFFFB7185);
    final textMain = Theme.of(context).colorScheme.onSurface;
    final textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
    final cardBg = Theme.of(context).cardColor;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);

    tokenInputController.clear();
    isTokenError.value = false;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withOpacity(0.6),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 340,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: borderColor),
                boxShadow: [BoxShadow(color: primarySoft.withOpacity(0.15), blurRadius: 40, spreadRadius: 10)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(EvaIcons.lockOutline, color: primarySoft, size: 32),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppHelper.translate("security_token"),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textMain, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate("enter_security_token_officer"),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: textSub, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: tokenInputController,
                    textCapitalization: TextCapitalization.characters,
                    textAlign: TextAlign.center,
                    onChanged: (val) => isTokenError.value = false,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 3, color: textMain),
                    decoration: InputDecoration(
                      hintText: "Ketik Token",
                      hintStyle: TextStyle(letterSpacing: 0, color: textSub.withOpacity(0.5), fontSize: 14),
                      filled: true,
                      fillColor: scaffoldBg,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: primarySoft.withOpacity(0.5), width: 1.5),
                      ),
                    ),
                  ),
                  Obx(
                    () => isTokenError.value
                        ? Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Remix.error_warning_line, size: 14, color: roseSoft),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate("invalid_token"),
                                  style: TextStyle(color: roseSoft, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: BorderSide(color: borderColor),
                          ),
                          child: Text(
                            AppHelper.translate("cancel_id"),
                            style: TextStyle(color: textSub, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DynamicButton(
                          onTap: () {
                            if (tokenInputController.text.trim().toUpperCase() == polling.token?.toUpperCase()) {
                              Navigator.pop(ctx);
                              AppRoutes.pushGlobalScreen(child: PollingVoteScreen(pollingId: polling.id!));
                            } else {
                              isTokenError.value = true;
                            }
                          },
                          backgroundColor: primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          builder: (isHovered) => Center(
                            child: Text(
                              AppHelper.translate("verify_label"),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
