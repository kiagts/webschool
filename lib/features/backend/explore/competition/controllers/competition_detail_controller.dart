import 'dart:ui';
import 'dart:math'; // 🔹 Ditambahkan untuk Random string generator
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

// 🔹 Import InstitutionSettingController (Sesuaikan path jika berbeda)
import 'package:skulhub/controller/institution_setting_controller.dart';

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

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;

    await Future.wait([
      fetchCompetitionDetail(),
      fetchStages(),
      fetchPopularCompetitions(),
      fetchCurrentParticipant(),
    ]);

    isLoading.value = false;
  }

  Future<void> fetchCurrentParticipant() async {
    if (userId == null) return;
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
        hasRegistered.value = true;
      }
    } catch (e) {
      debugPrint('Error fetching participant data: $e');
    }
  }

  Future<void> fetchCompetitionDetail() async {
    try {
      final doc = await dbRefs.publicCompetitionRef.doc(competitionId).get();
      if (doc.exists) {
        competition.value = PublicCompetitionModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching competition detail: $e');
    }
  }

  Future<void> fetchStages() async {
    try {
      final snapshot = await dbRefs.competitionStageRef(competitionId).orderBy('stage_order').get();

      stages.value = snapshot.docs.map((doc) => CompetitionStageModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching stages: $e');
    }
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

    const primarySoft = Color(0xFF6A82FB);
    const successSoft = Color(0xFF38ef7d);
    const dangerSoft = Color(0xFFFF5E62);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E).withOpacity(0.85) : Colors.white.withOpacity(0.95),
                  border: Border(top: BorderSide(color: primarySoft.withOpacity(0.4), width: 1.5)),
                  boxShadow: [BoxShadow(color: primarySoft.withOpacity(0.15), blurRadius: 50, spreadRadius: 10)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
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
                            decoration: BoxDecoration(color: primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Remix.radar_line, color: primarySoft, size: 24),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('ARENA TERMINAL', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                                const SizedBox(height: 2),
                                Text(
                                  'Select stage to view details',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(ctx).disabledColor),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => ctx.pop(),
                            icon: const Icon(Remix.close_line),
                            style: IconButton.styleFrom(backgroundColor: Theme.of(ctx).dividerColor.withOpacity(0.1)),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: Theme.of(ctx).dividerColor.withOpacity(0.1)),

                    Flexible(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(24),
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        itemCount: stages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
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
                              color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.03) : primarySoft.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.08) : primarySoft.withOpacity(0.3)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 64,
                                    height: 64,
                                    child: (stage.imageUrl != null && stage.imageUrl!.isNotEmpty)
                                        ? Image.network(
                                            stage.imageUrl!,
                                            fit: BoxFit.cover,
                                            color: isLocked ? Colors.grey : null,
                                            colorBlendMode: isLocked ? BlendMode.saturation : null,
                                          )
                                        : Container(
                                            color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primarySoft.withOpacity(0.1),
                                            child: Icon(Remix.sword_line, color: isLocked ? Theme.of(ctx).disabledColor : primarySoft, size: 24),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primarySoft.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'STAGE 0${i + 1}',
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: isLocked ? Theme.of(ctx).disabledColor : primarySoft),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        stage.title ?? 'Unknown Stage',
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isLocked ? Theme.of(ctx).disabledColor : null, letterSpacing: -0.2),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      if (stage.startDate != null || stage.endDate != null)
                                        Column(
                                          children: [
                                            Row(
                                              children: [
                                                Icon(Remix.calendar_event_line, size: 12, color: Theme.of(ctx).disabledColor),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Start: ${stage.startDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.startDate!.toDate()) : 'TBA'}',
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(ctx).disabledColor),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Icon(Remix.flag_line, size: 12, color: Theme.of(ctx).disabledColor),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'End  : ${stage.endDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.endDate!.toDate()) : 'TBA'}',
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(ctx).disabledColor),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0, top: 12.0),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isLocked ? Theme.of(ctx).dividerColor.withOpacity(0.1) : primarySoft,
                                      foregroundColor: isLocked ? Theme.of(ctx).disabledColor : Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                                      minimumSize: const Size(0, 36),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    onPressed: () => navigateToStageDetail(ctx, stage.id!, fromBottomSheet: true),
                                    child: Text(isLocked ? 'VIEW' : 'ENTER', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10, letterSpacing: 1.0)),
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
            ),
          ),
        );
      },
    );
  }

  void showFuturisticDialog({required BuildContext context, required String title, required String message, required bool isSuccess}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const dangerSoft = Color(0xFFFF5E62);
    const successSoft = Color(0xFF38ef7d);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isSuccess ? successSoft.withOpacity(0.5) : dangerSoft.withOpacity(0.5),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(color: isSuccess ? successSoft.withOpacity(0.15) : dangerSoft.withOpacity(0.15), blurRadius: 40, spreadRadius: 5, offset: const Offset(0, 10)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: isSuccess ? successSoft.withOpacity(0.1) : dangerSoft.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill, color: isSuccess ? successSoft : dangerSoft, size: 48),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.5, color: isDark ? Colors.white70 : Colors.black54),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSuccess ? successSoft : dangerSoft,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => ctx.pop(),
                      child: const Text('Acknowledge', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 0.5)),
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

  // 🔹 HELPER: Generate 6 length random string
  String _generateParticipantNumber() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    return String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  Future<void> registerToCompetition(BuildContext context) async {
    final user = userController.userData.value;
    final comp = competition.value;

    if (user == null || user.id == null) {
      showFuturisticDialog(context: context, title: 'Access Denied', message: 'You must be logged in to join this competition.', isSuccess: false);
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
      showFuturisticDialog(context: context, title: 'Already Registered', message: 'You are already registered and ready for this competition.', isSuccess: true);
      return;
    }

    isRegistering.value = true;
    try {
      final compRef = dbRefs.publicCompetitionRef.doc(competitionId);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc();

      // 🔹 MENGAMBIL NAMA SEKOLAH DARI SETTING & GENERATE PARTICIPANT NUMBER
      final instController = Get.find<InstitutionSettingController>();
      final schoolName = instController.schoolSetting.value?.name ?? 'Unknown Institution';
      final participantNum = _generateParticipantNumber();

      final participant = CompetitionParticipantModel(
        id: participantRef.id,
        userId: user.id,
        participantNumber: participantNum, // 🔹 Set Participant Number
        name: user.name,
        email: user.email,
        avatarUrl: user.image,
        schoolId: user.schoolId,
        schoolName: schoolName, // 🔹 Set School Name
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

      hasRegistered.value = true;
      currentParticipant.value = participant;

      if (competition.value != null) {
        competition.value = competition.value!.copyWith(
          totalRegistered: (competition.value!.totalRegistered ?? 0) + 1,
          aliveParticipants: (competition.value!.aliveParticipants ?? 0) + 1,
        );
      }

      if (context.mounted) {
        showFuturisticDialog(
          context: context,
          title: 'Registration Successful!',
          message: 'Welcome aboard, Commander! You are officially registered for this competition. Prepare yourself.',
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
