import 'dart:async';
import 'dart:ui';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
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

  // 🔹 Menyimpan semua subscription untuk di-dispose agar tidak memory leak
  StreamSubscription? _participantSubscription;
  StreamSubscription? _competitionSubscription;
  StreamSubscription? _stagesSubscription;

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    // 🔹 Batalkan semua langganan stream saat controller dihancurkan
    _participantSubscription?.cancel();
    _competitionSubscription?.cancel();
    _stagesSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;

    // Tarik data statis (popular competitions)
    await fetchPopularCompetitions();

    // 🔹 Mulai mendengarkan (listen) perubahan data secara real-time
    _listenToCompetitionDetail();
    _listenToStages();
    _listenToCurrentParticipant();

    // Beri sedikit jeda agar listener sempat memuat data pertama kali
    await Future.delayed(const Duration(milliseconds: 300));
    isLoading.value = false;
  }

  // 🔹 1. Listener untuk Status Kepesertaan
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

  // 🔹 2. Listener untuk Detail Kompetisi (Reaktif terhadap Perubahan Kuota/Total Registered)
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

  // 🔹 3. Listener untuk Daftar Stages (Jika admin menambah/mengubah stage secara real-time)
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
                                    Text(AppHelper.translate("arena_terminal"),
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: textColor),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(AppHelper.translate("system_initialized_select_stage"),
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
                                            stage.title ?? 'Unknown Stage',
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
                                                stage.startDate != null ? DateFormat('dd MMM, HH:mm').format(stage.startDate!.toDate()) : 'TBA',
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
                                          isLocked ? 'VIEW' : 'ENTER',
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
                      child: Text(AppHelper.translate("ok"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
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

  Future<void> registerToCompetition(BuildContext context) async {
    final user = userController.userData.value;
    final comp = competition.value;

    if (user == null || user.id == null) {
      showFuturisticDialog(context: context, title: AppHelper.translate("access_denied"), message: 'You must be logged in to join this competition.', isSuccess: false);
      return;
    }

    if (comp == null) return;

    final userRole = user.role ?? 'student';
    if (comp.targetAudience != null && comp.targetAudience!.isNotEmpty) {
      final isAllowed = comp.targetAudience!.any((audience) => audience.toLowerCase() == userRole.toLowerCase());
      if (!isAllowed) {
        showFuturisticDialog(context: context, title: 'Registration Failed', message: 'This competition is exclusively tailored and not available for your role (${userRole.capitalizeFirst}).', isSuccess: false);
        return;
      }
    }

    if (comp.isRestrictedToSchools == true) {
      final userSchoolId = user.schoolId;
      final allowedSchools = comp.allowedSchoolIds ?? [];
      if (userSchoolId == null || !allowedSchools.contains(userSchoolId)) {
        showFuturisticDialog(context: context, title: 'Restricted Event', message: 'This competition is highly restricted and not available for your institution.', isSuccess: false);
        return;
      }
    }

    if (hasRegistered.value) {
      showFuturisticDialog(context: context, title: AppHelper.translate("already_registered"), message: 'You are already registered and ready for this competition.', isSuccess: true);
      return;
    }

    isRegistering.value = true;
    try {
      final compRef = dbRefs.publicCompetitionRef.doc(competitionId);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc();

      final instController = Get.find<InstitutionSettingController>();
      final schoolName = instController.schoolSetting.value?.name ?? 'Unknown Institution';
      final participantNum = _generateParticipantNumber();

      final participant = CompetitionParticipantModel(
        id: participantRef.id,
        userId: user.id,
        participantNumber: participantNum,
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
        final compDoc = await transaction.get(compRef);
        if (!compDoc.exists) throw Exception("Competition no longer exists.");

        final compData = PublicCompetitionModel.fromFirestore(compDoc);
        final maxParts = compData.maxParticipants ?? 0;
        final currentReg = compData.totalRegistered ?? 0;

        if (maxParts > 0 && currentReg >= maxParts) {
          throw Exception("Registration failed. The quota is already full.");
        }

        transaction.set(participantRef, participant.toFirestore());
        transaction.update(compRef, {
          'total_registered': FieldValue.increment(1),
          'alive_participants': FieldValue.increment(1),
        });
      });

      // 🔹 Tidak ada lagi update competition secara lokal karena _listenToCompetitionDetail()
      // yang akan mendeteksi peningkatan jumlah pendaftar secara real-time.

      if (context.mounted) {
        showFuturisticDialog(
          context: context,
          title: 'Registration Successful!',
          message: 'Welcome aboard! You are officially registered for this competition.',
          isSuccess: true,
        );
      }
    } catch (e) {
      debugPrint('Registration failed: $e');
      if (context.mounted) {
        showFuturisticDialog(context: context, title: 'Registration Failed', message: e.toString().replaceAll('Exception: ', ''), isSuccess: false);
      }
    } finally {
      isRegistering.value = false;
    }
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