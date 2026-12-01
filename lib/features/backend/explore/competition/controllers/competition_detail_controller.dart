import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/global_finance/views/global_checkout_screen.dart';
import 'package:skulhub/features/backend/subscriptions/views/user_subscription_screen.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class CompetitionDetailController extends GetxController {
  final String competitionId;
  CompetitionDetailController({required this.competitionId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final competition = Rxn<PublicCompetitionModel>();
  final popularCompetitions = RxList<PublicCompetitionModel>([]);
  final stages = RxList<CompetitionStageModel>([]);

  final currentParticipant = Rxn<CompetitionParticipantModel>();

  final isLoading = true.obs;
  final isRegistering = false.obs;
  final hasRegistered = false.obs;
  final isSharing = false.obs;

  // 🔹 State untuk menyimpan jumlah peserta aktual dari subcollection
  final actualParticipantCount = 0.obs;

  StreamSubscription? _participantSubscription;
  StreamSubscription? _competitionSubscription;
  StreamSubscription? _stagesSubscription;

  // 🔹 Cek status akun Premium
  bool get isCurrentUserPremium {
    final user = userController.userData.value;
    if (user == null) return false;
    return user.isPremiumActive || user.subscriptionTier == 'premium';
  }

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    _participantSubscription?.cancel();
    _competitionSubscription?.cancel();
    _stagesSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;

    await fetchPopularCompetitions();

    _listenToCompetitionDetail();
    _listenToStages();
    _listenToCurrentParticipant();

    // 🔹 Fetch jumlah peserta aktual dari subcollection
    await fetchActualParticipantCount();

    await Future.delayed(const Duration(milliseconds: 300));
    isLoading.value = false;
  }

  // 🔹 Fungsi untuk menghitung jumlah dokumen di subcollection participants menggunakan count()
  Future<void> fetchActualParticipantCount() async {
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).count().get();
      actualParticipantCount.value = snapshot.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching actual participant count: $e');
    }
  }

  // 🔹 Fungsi untuk Admin menyinkronkan data total_registered di dokumen competition
  Future<void> syncParticipantCount(BuildContext context) async {
    try {
      isSharing.value = true; // Pinjam indikator loading

      final snapshot = await dbRefs.competitionParticipantRef(competitionId).count().get();
      final actualCount = snapshot.count ?? 0;

      await dbRefs.publicCompetitionRef.doc(competitionId).update({
        'total_registered': actualCount,
      });

      actualParticipantCount.value = actualCount;

      if (context.mounted) {
        showFuturisticDialog(context: context, title: "Sinkronisasi Berhasil", message: "Total pendaftar telah disinkronkan menjadi $actualCount peserta.", isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) {
        showFuturisticDialog(context: context, title: "Gagal Sinkronisasi", message: e.toString(), isSuccess: false);
      }
    } finally {
      isSharing.value = false;
    }
  }

  void _listenToCurrentParticipant() {
    if (userId == null) return;

    _participantSubscription?.cancel();
    _participantSubscription = dbRefs
        .competitionParticipantRef(competitionId)
        .where('user_id', isEqualTo: userId)
        .limit(1)
        .snapshots()
        .listen(
          (snapshot) {
            if (snapshot.docs.isNotEmpty) {
              currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
              hasRegistered.value = true;
            } else {
              currentParticipant.value = null;
              hasRegistered.value = false;
            }
          },
          onError: (e) {
            debugPrint('Error listening to participant data: $e');
          },
        );
  }

  void _listenToCompetitionDetail() {
    _competitionSubscription?.cancel();
    _competitionSubscription = dbRefs.publicCompetitionRef
        .doc(competitionId)
        .snapshots()
        .listen(
          (doc) {
            if (doc.exists) {
              competition.value = PublicCompetitionModel.fromFirestore(doc);
            }
          },
          onError: (e) {
            debugPrint('Error listening to competition detail: $e');
          },
        );
  }

  void _listenToStages() {
    _stagesSubscription?.cancel();
    _stagesSubscription = dbRefs
        .competitionStageRef(competitionId)
        .orderBy('stage_order')
        .snapshots()
        .listen(
          (snapshot) {
            stages.value = snapshot.docs.map((doc) => CompetitionStageModel.fromFirestore(doc)).toList();
          },
          onError: (e) {
            debugPrint('Error listening to stages: $e');
          },
        );
  }

  Future<void> fetchPopularCompetitions() async {
    try {
      final snapshot = await dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published').orderBy('total_registered', descending: true).limit(4).get();

      popularCompetitions.value = snapshot.docs.map((doc) => PublicCompetitionModel.fromFirestore(doc)).where((comp) => comp.id != competitionId).toList();
    } catch (e) {
      debugPrint('Error fetching popular competitions: $e');
    }
  }

  String formatNumber(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  Future<XFile?> _downloadBannerAsXFile(String? imageUrl, String? fileName) async {
    if (imageUrl == null || imageUrl.trim().isEmpty) return null;
    try {
      final uri = Uri.parse(imageUrl);
      final ByteData byteData = await NetworkAssetBundle(uri).load(imageUrl).timeout(const Duration(seconds: 8));
      final Uint8List bytes = byteData.buffer.asUint8List();
      if (bytes.isEmpty) return null;

      final lowerUrl = imageUrl.toLowerCase();
      final isPng = lowerUrl.contains('.png');
      final isWebp = lowerUrl.contains('.webp');
      final mimeType = isPng
          ? 'image/png'
          : isWebp
          ? 'image/webp'
          : 'image/jpeg';
      final ext = isPng
          ? 'png'
          : isWebp
          ? 'webp'
          : 'jpg';

      final sanitizedName = (fileName ?? 'competition_banner').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').toLowerCase();

      return XFile.fromData(
        bytes,
        name: '$sanitizedName.$ext',
        mimeType: mimeType,
      );
    } catch (e) {
      debugPrint('Gagal mengunduh gambar banner untuk share: $e');
      return null;
    }
  }

  Future<void> shareCompetition(BuildContext context) async {
    final comp = competition.value;
    if (comp == null || isSharing.value) return;

    final box = context.findRenderObject() as RenderBox?;
    final Rect? shareOrigin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

    isSharing.value = true;

    try {
      final url = '${AppHelper.getFullDomainSchema()}/explore/competition?id=$competitionId';
      final title = comp.title ?? 'Join this competition!';
      final organizer = (comp.organizer != null && comp.organizer!.trim().isNotEmpty) ? comp.organizer!.trim() : 'Official Organizer';

      final startStr = comp.startDate != null ? DateFormat('dd MMM yyyy').format(comp.startDate!.toDate()) : 'TBA';
      final endStr = comp.endDate != null ? DateFormat('dd MMM yyyy').format(comp.endDate!.toDate()) : 'TBA';

      final feeStr = (comp.isFree == true || (comp.fee ?? 0) <= 0) ? 'GRATIS (Free Registration)' : 'Rp ${formatNumber(comp.fee)}';
      final prizeStr = (comp.prizePool ?? 0) > 0 ? 'Rp ${formatNumber(comp.prizePool)}' : null;

      final maxParts = comp.maxParticipants ?? 0;
      final registered = comp.totalRegistered ?? 0;
      final quotaStr = maxParts > 0 ? '$maxParts Peserta' : '$registered Peserta (Tanpa Batas)';
      final accessStr = comp.isRestrictedToSchools == true ? 'Khusus Institusi Terdaftar' : 'Terbuka untuk Umum (Public)';

      final buffer = StringBuffer();
      buffer.writeln('🏆 *${title.toUpperCase()}*');
      buffer.writeln('🏢 Penyelenggara: $organizer');
      if (comp.isPremium == true) {
        buffer.writeln('👑 Kategori: Eksklusif Member Premium');
      }
      buffer.writeln('🌐 Akses: $accessStr');
      buffer.writeln('');

      if (prizeStr != null) {
        buffer.writeln('🎁 *Total Hadiah (Prize Pool):* $prizeStr');
      }
      buffer.writeln('🎟️ *Biaya Pendaftaran:* $feeStr');
      buffer.writeln('📅 *Periode Kompetisi:* $startStr - $endStr');
      buffer.writeln('👥 *Kuota:* $quotaStr');

      if (comp.targetAudience != null && comp.targetAudience!.isNotEmpty) {
        buffer.writeln('🎯 *Target Peserta:* ${comp.targetAudience!.join(', ')}');
      }

      if (stages.isNotEmpty) {
        buffer.writeln('\n⚔️ *Tahapan Seleksi (${stages.length} Stage):*');
        for (int i = 0; i < stages.length; i++) {
          final st = stages[i];
          final modeLabel = st.isTeamBased == true ? 'Team' : 'Solo';
          buffer.writeln('  ${i + 1}. ${st.title ?? 'Stage ${i + 1}'} ($modeLabel)');
        }
      }

      if (comp.description != null && comp.description!.trim().isNotEmpty) {
        final cleanDesc = comp.description!.trim();
        final shortDesc = cleanDesc.length > 240 ? '${cleanDesc.substring(0, 240)}...' : cleanDesc;
        buffer.writeln('\n📝 *Deskripsi Singkat:*');
        buffer.writeln(shortDesc);
      }

      buffer.writeln('\n🚀 *Daftar & ikuti kompetisinya sekarang di:*');
      buffer.write(url);

      final shareText = buffer.toString();

      final XFile? bannerFile = await _downloadBannerAsXFile(comp.bannerImage, comp.id);

      if (bannerFile != null) {
        try {
          await SharePlus.instance.share(
            ShareParams(
              title: title,
              subject: '$title - $organizer',
              text: shareText,
              previewThumbnail: bannerFile,
              files: [bannerFile],
              fileNameOverrides: [bannerFile.name],
              sharePositionOrigin: shareOrigin,
            ),
          );
          return;
        } catch (e) {
          debugPrint('Share dengan lampiran gambar gagal, beralih ke teks saja: $e');
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          title: title,
          subject: '$title - $organizer',
          text: shareText,
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (e) {
      debugPrint('Error saat membagikan kompetisi: $e');
    } finally {
      isSharing.value = false;
    }
  }

  void navigateToStageDetail(BuildContext context, String stageId, {bool fromBottomSheet = false}) {
    if (fromBottomSheet && context.canPop()) {
      context.pop();
    }
    context.push('${AppUrl.explore}/competition-stage?compId=$competitionId&stageId=$stageId');
  }

  void showArenaTerminalBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final subTextColor = textColor.withOpacity(0.6);
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _AdvancedTerminalPainter(color: primaryColor),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E).withOpacity(0.85) : Colors.white.withOpacity(0.95),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(top: 12),
                            decoration: BoxDecoration(
                              color: Theme.of(ctx).dividerColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Remix.radar_line, color: primaryColor, size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate("arena_terminal"),
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: textColor),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AppHelper.translate("system_initialized_select_stage"),
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: subTextColor),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => ctx.pop(),
                                icon: const Icon(Remix.close_line, size: 20),
                                style: IconButton.styleFrom(
                                  backgroundColor: Theme.of(ctx).dividerColor.withOpacity(0.1),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: borderColor),
                        Flexible(
                          child: ListView.separated(
                            padding: const EdgeInsets.all(24),
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            itemCount: stages.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (c, i) {
                              final stage = stages[i];

                              bool isLocked = stage.requirePreviousStage == true && i > 0;
                              if (currentParticipant.value != null && isLocked) {
                                final prevStageId = stages[i - 1].id;
                                final prevLog = currentParticipant.value!.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
                                if (prevLog != null && prevLog.status == ParticipantStageStatus.passed) {
                                  isLocked = false;
                                }
                              }

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(ctx).cardColor.withOpacity(0.8),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: isLocked ? borderColor : primaryColor.withOpacity(0.2)),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: SizedBox(
                                        width: 50,
                                        height: 50,
                                        child: (stage.imageUrl != null && stage.imageUrl!.isNotEmpty)
                                            ? Image.network(
                                                stage.imageUrl!,
                                                fit: BoxFit.cover,
                                                color: isLocked ? Colors.grey : null,
                                                colorBlendMode: isLocked ? BlendMode.saturation : null,
                                              )
                                            : Container(
                                                color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primaryColor.withOpacity(0.1),
                                                child: Icon(Remix.sword_line, color: isLocked ? Theme.of(ctx).disabledColor : primaryColor, size: 20),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primaryColor.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'STAGE 0${i + 1}',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                color: isLocked ? Theme.of(ctx).disabledColor : primaryColor,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            stage.title ?? AppHelper.translate("unknown_stage"),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: isLocked ? subTextColor : textColor,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Icon(Remix.time_line, size: 10, color: subTextColor),
                                              const SizedBox(width: 4),
                                              Text(
                                                stage.startDate != null ? DateFormat('dd MMM, HH:mm').format(stage.startDate!.toDate()) : AppHelper.translate("tba_fallback"),
                                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: subTextColor),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () => navigateToStageDetail(ctx, stage.id!, fromBottomSheet: true),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primaryColor,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          isLocked ? AppHelper.translate("view_caps") : AppHelper.translate("enter_caps"),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11,
                                            color: isLocked ? subTextColor : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void showFuturisticDialog({required BuildContext context, required String title, required String message, required bool isSuccess}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final dangerColor = const Color(0xFFE56A63);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSuccess ? primaryColor.withOpacity(0.5) : dangerColor.withOpacity(0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(color: isSuccess ? primaryColor.withOpacity(0.1) : dangerColor.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, 10)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: isSuccess ? primaryColor.withOpacity(0.1) : dangerColor.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill, color: isSuccess ? primaryColor : dangerColor, size: 36),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.black87),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.5, color: isDark ? Colors.white70 : Colors.black54),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSuccess ? primaryColor : dangerColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => ctx.pop(),
                      child: Text(AppHelper.translate("ok"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _generateParticipantNumber() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    return String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  bool _validateRegistrationPrerequisites(BuildContext context, PublicCompetitionModel comp, {bool bypassPremium = false}) {
    final user = userController.userData.value;

    if (user == null || user.id == null) {
      showFuturisticDialog(context: context, title: AppHelper.translate("access_denied"), message: AppHelper.translate("must_be_logged_in_to_join"), isSuccess: false);
      return false;
    }

    if (comp.isUserAdmin(user.id)) {
      showFuturisticDialog(context: context, title: "Akses Ditolak", message: "Anda adalah Admin/Panitia, tidak perlu mendaftar sebagai peserta.", isSuccess: false);
      return false;
    }

    if (comp.status != CompetitionStatus.published) {
      String statusMsg = "Kompetisi belum dibuka.";
      if (comp.status == CompetitionStatus.completed) statusMsg = "Kompetisi telah selesai.";
      if (comp.status == CompetitionStatus.cancelled) statusMsg = "Kompetisi ini dibatalkan.";
      showFuturisticDialog(context: context, title: "Pendaftaran Ditutup", message: statusMsg, isSuccess: false);
      return false;
    }

    final now = DateTime.now();
    final openDate = comp.registrationStartDate?.toDate() ?? comp.startDate?.toDate();
    final closeDate = comp.registrationEndDate?.toDate() ?? comp.endDate?.toDate();

    if (openDate != null && now.isBefore(openDate)) {
      showFuturisticDialog(context: context, title: "Pendaftaran Belum Dibuka", message: "Pendaftaran baru akan dibuka pada ${DateFormat('dd MMM yyyy, HH:mm').format(openDate)}.", isSuccess: false);
      return false;
    }
    if (closeDate != null && now.isAfter(closeDate)) {
      showFuturisticDialog(context: context, title: "Pendaftaran Ditutup", message: "Periode pendaftaran telah berakhir pada ${DateFormat('dd MMM yyyy, HH:mm').format(closeDate)}.", isSuccess: false);
      return false;
    }

    final userRole = user.role ?? 'student';
    if (comp.targetAudience != null && comp.targetAudience!.isNotEmpty) {
      if (!comp.targetAudience!.any((audience) => audience.toLowerCase() == userRole.toLowerCase())) {
        showFuturisticDialog(
          context: context,
          title: AppHelper.translate("registration_failed_title"),
          message: AppHelper.translate("competition_exclusive_role_warning", args: [userRole.capitalizeFirst ?? ""]),
          isSuccess: false,
        );
        return false;
      }
    }

    if (comp.isRestrictedToSchools == true) {
      if (user.schoolId == null || !(comp.allowedSchoolIds ?? []).contains(user.schoolId)) {
        showFuturisticDialog(context: context, title: AppHelper.translate("restricted_event_title"), message: AppHelper.translate("competition_restricted_institution_warning"), isSuccess: false);
        return false;
      }
    }

    // 🔹 Update max parts check
    final maxParts = comp.maxParticipants ?? 0;
    if (maxParts > 0 && actualParticipantCount.value >= maxParts) {
      showFuturisticDialog(context: context, title: AppHelper.translate("registration_failed_title"), message: AppHelper.translate("registration_failed_quota_full"), isSuccess: false);
      return false;
    }

    if (!bypassPremium && comp.isPremium == true && !isCurrentUserPremium) {
      _showMustBePremiumDialog(context);
      return false;
    }

    return true;
  }

  Future<void> registerToCompetition(BuildContext context) async {
    if (isRegistering.value || hasRegistered.value) return;
    final comp = competition.value;
    if (comp == null) return;

    if (comp.accessibility == 'private') {
      showVoucherInputDialog(context);
      return;
    }

    if (!_validateRegistrationPrerequisites(context, comp)) return;

    final bool hasFee = comp.isFree != true && (comp.fee ?? 0) > 0;
    if (hasFee) {
      payAndEnroll(context);
    } else {
      _executeDirectFreeRegistration(context);
    }
  }

  void showVoucherInputDialog(BuildContext context) {
    final voucherCtrl = TextEditingController();
    final primaryColor = Theme.of(context).primaryColor;
    final comp = competition.value;
    if (comp == null) return;

    final isPrivate = comp.accessibility == 'private';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Remix.coupon_3_line, color: primaryColor),
            const SizedBox(width: 10),
            const Text('Gunakan Voucher', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isPrivate ? 'Kompetisi ini bersifat private. Masukkan kode voucher eksklusif Anda untuk mendaftar.' : 'Masukkan kode voucher yang Anda miliki untuk mendaftar secara gratis.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: voucherCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'Misal: TERA-XXXXXX',
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: primaryColor, width: 1.5),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final code = voucherCtrl.text.trim().toUpperCase();
              if (code.isEmpty) return;
              Navigator.pop(ctx);
              _processVoucherRegistration(context, code);
            },
            child: const Text('Gunakan', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _processVoucherRegistration(BuildContext context, String code) async {
    if (isRegistering.value) return;
    final comp = competition.value;
    if (comp == null) return;

    if (!_validateRegistrationPrerequisites(context, comp, bypassPremium: true)) return;

    final user = userController.userData.value!;
    isRegistering.value = true;

    try {
      final compRef = dbRefs.publicCompetitionRef.doc(competitionId);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(user.id);
      final voucherRef = compRef.collection('vouchers').doc(code);

      final instController = Get.find<InstitutionSettingController>();
      final schoolName = instController.schoolSetting.value?.name ?? 'General Participant';

      final participant = CompetitionParticipantModel(
        id: participantRef.id,
        userId: user.id,
        participantNumber: _generateParticipantNumber(),
        name: user.name,
        email: user.email,
        avatarUrl: user.image,
        schoolId: user.schoolId,
        schoolName: schoolName,
        currentStage: 1,
        survivalStatus: SurvivalStatus.alive,
        accumulativeScore: 0.0,
        joinedAt: Timestamp.now(),
      );

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final participantDoc = await transaction.get(participantRef);
        if (participantDoc.exists) throw Exception("Anda sudah terdaftar di kompetisi ini.");

        final voucherDoc = await transaction.get(voucherRef);
        if (!voucherDoc.exists) throw Exception("Kode Voucher tidak valid atau tidak ditemukan.");

        final voucherData = voucherDoc.data() as Map<String, dynamic>;
        if (voucherData['is_used'] == true) throw Exception("Kode Voucher sudah terpakai.");

        final compDoc = await transaction.get(compRef);
        final compData = PublicCompetitionModel.fromFirestore(compDoc);
        if ((compData.maxParticipants ?? 0) > 0 && actualParticipantCount.value >= compData.maxParticipants!) {
          throw Exception("Kuota peserta telah penuh.");
        }

        transaction.update(voucherRef, {
          'is_used': true,
          'used_by_user_id': user.id,
          'used_at': FieldValue.serverTimestamp(),
        });
        transaction.set(participantRef, participant.toFirestore());
        transaction.update(compRef, {
          'total_registered': FieldValue.increment(1),
          'alive_participants': FieldValue.increment(1),
        });
      });

      actualParticipantCount.value++; // Sinkronkan UI State
      if (context.mounted) {
        showFuturisticDialog(context: context, title: "Pendaftaran Sukses", message: "Voucher berhasil digunakan. Selamat datang di Arena!", isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) {
        showFuturisticDialog(context: context, title: "Pendaftaran Gagal", message: e.toString().replaceAll('Exception: ', ''), isSuccess: false);
      }
    } finally {
      isRegistering.value = false;
    }
  }

  void payAndEnroll(BuildContext context) {
    final user = userController.userData.value;
    final comp = competition.value;
    if (user == null || comp == null) return;

    final instController = Get.find<InstitutionSettingController>();
    final schoolName = instController.schoolSetting.value?.name ?? 'General Participant';

    final payload = GlobalCheckoutPayload(
      category: GlobalTransactionCategory.competition,
      itemId: competitionId,
      itemName: "Pendaftaran: ${comp.title}",
      description: "Biaya Pendaftaran Kompetisi: ${comp.title ?? ''}",
      price: (comp.fee ?? 0).toDouble(),
      discountPrice: 0.0,
      itemImage: comp.bannerImage,
      metadata: {
        'competition_id': competitionId,
        'title': comp.title,
        'user_id': user.id,
        'email': user.email,
        'avatar_url': user.image,
        'school_id': user.schoolId,
        'school_name': schoolName,
        'participant_number': _generateParticipantNumber(),
      },
    );

    AppRoutes.pushGlobalScreen(child: GlobalCheckoutScreen(payload: payload));
  }

  Future<void> _executeDirectFreeRegistration(BuildContext context) async {
    if (isRegistering.value) return;
    final user = userController.userData.value!;
    isRegistering.value = true;

    try {
      final compRef = dbRefs.publicCompetitionRef.doc(competitionId);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(user.id);

      final instController = Get.find<InstitutionSettingController>();
      final schoolName = instController.schoolSetting.value?.name ?? 'General Participant';

      final participant = CompetitionParticipantModel(
        id: participantRef.id,
        userId: user.id,
        participantNumber: _generateParticipantNumber(),
        name: user.name,
        email: user.email,
        avatarUrl: user.image,
        schoolId: user.schoolId,
        schoolName: schoolName,
        currentStage: 1,
        survivalStatus: SurvivalStatus.alive,
        accumulativeScore: 0.0,
        joinedAt: Timestamp.now(),
      );

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final participantDoc = await transaction.get(participantRef);
        if (participantDoc.exists) throw Exception("Anda sudah terdaftar di kompetisi ini.");

        final compDoc = await transaction.get(compRef);
        if (!compDoc.exists) throw Exception(AppHelper.translate("competition_no_longer_exists"));

        final compData = PublicCompetitionModel.fromFirestore(compDoc);
        if ((compData.maxParticipants ?? 0) > 0 && actualParticipantCount.value >= compData.maxParticipants!) {
          throw Exception(AppHelper.translate("registration_failed_quota_full"));
        }

        transaction.set(participantRef, participant.toFirestore());
        transaction.update(compRef, {
          'total_registered': FieldValue.increment(1),
          'alive_participants': FieldValue.increment(1),
        });
      });

      actualParticipantCount.value++; // Sinkronkan UI State
      if (context.mounted) {
        showFuturisticDialog(context: context, title: AppHelper.translate("registration_successful_title"), message: AppHelper.translate("welcome_officially_registered"), isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) {
        showFuturisticDialog(context: context, title: AppHelper.translate("registration_failed_title"), message: e.toString().replaceAll('Exception: ', ''), isSuccess: false);
      }
    } finally {
      isRegistering.value = false;
    }
  }

  void _showMustBePremiumDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Remix.vip_crown_2_fill, color: Color(0xFFD97706), size: 22),
            SizedBox(width: 8),
            Text("Khusus Member Premium", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          "Kompetisi ini eksklusif hanya dapat diikuti oleh member akun Premium. Silakan aktifkan paket langganan Premium Anda untuk dapat mendaftar ke kompetisi ini.",
          style: TextStyle(fontSize: 12.5, height: 1.45),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Tutup")),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Remix.vip_crown_line, size: 14),
            label: const Text("Langganan Premium", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(ctx);
              AppRoutes.pushGlobalScreen(child: const UserSubscriptionScreen());
            },
          ),
        ],
      ),
    );
  }
}

class _AdvancedTerminalPainter extends CustomPainter {
  final Color color;
  _AdvancedTerminalPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final centerX = size.width / 2;
    final centerY = size.height / 3;

    for (int i = 1; i <= 6; i++) {
      canvas.drawCircle(Offset(centerX, centerY), 50.0 * i, paint);
    }

    canvas.drawLine(Offset(centerX, 0), Offset(centerX, centerY - 20), paint);
    canvas.drawLine(Offset(centerX, centerY + 20), Offset(centerX, size.height), paint);
    canvas.drawLine(Offset(0, centerY), Offset(centerX - 20, centerY), paint);
    canvas.drawLine(Offset(centerX + 20, centerY), Offset(size.width, centerY), paint);

    final nodePaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromCenter(center: Offset(centerX + 50, centerY + 50), width: 4, height: 4), nodePaint);
    canvas.drawRect(Rect.fromCenter(center: Offset(centerX - 100, centerY + 50), width: 4, height: 4), nodePaint);
    canvas.drawRect(Rect.fromCenter(center: Offset(centerX + 150, centerY - 100), width: 4, height: 4), nodePaint);
    canvas.drawRect(Rect.fromCenter(center: Offset(centerX - 50, centerY - 150), width: 4, height: 4), nodePaint);

    final rect = Rect.fromCircle(center: Offset(centerX, centerY), radius: 300);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [Colors.transparent, color.withOpacity(0.15), Colors.transparent],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect)
      ..style = PaintingStyle.fill;
    canvas.drawArc(rect, 0, pi / 2, true, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
