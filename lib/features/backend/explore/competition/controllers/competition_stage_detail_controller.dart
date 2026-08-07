import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import 'package:skulhub/features/backend/explore/competition/views/competition_player_screen.dart';
import 'package:skulhub/utils/services/app_service.dart';

class CompetitionStageDetailController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionStageDetailController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();
  final leaderboard = RxList<CompetitionParticipantModel>([]);

  final myTeamMembers = RxList<CompetitionParticipantModel>([]);
  final myRoomOpponents = RxList<CompetitionParticipantModel>([]);

  final isLoading = true.obs;
  final isStarting = false.obs;

  // 🔹 Waktu Internet Sinkronisasi
  final currentTime = Rxn<DateTime>();

  bool get isLockedByPrerequisite {
    final currentStage = stage.value;
    final participant = currentParticipant.value;

    if (currentStage?.requirePreviousStage == true && currentStage?.prerequisiteStageId != null) {
      final previousStageLog = participant?.stageLogs?.firstWhereOrNull((log) => log.stageId == currentStage!.prerequisiteStageId);

      if (previousStageLog == null || previousStageLog.status != ParticipantStageStatus.passed) {
        return true;
      }
    }
    return false;
  }

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await Future.wait([
      fetchStageDetail(),
      fetchCurrentParticipant(),
      _syncInternetTime(), // 🔹 Panggil sinkronisasi waktu
    ]);
    await fetchLeaderboard();
    isLoading.value = false;
  }

  // 🔹 FUNGSI SINKRONISASI WAKTU INTERNET
  Future<void> _syncInternetTime() async {
    try {
      final time = await AppService.getInternetTime();
      if (time != null) {
        currentTime.value = time;
      } else {
        // Fallback ke local time jika internet service gagal,
        // namun sebaiknya log peringatan
        currentTime.value = DateTime.now();
        debugPrint("Warning: AppService.getInternetTime() failed. Falling back to device time.");
      }
    } catch (e) {
      currentTime.value = DateTime.now();
    }
  }

  Future<void> fetchStageDetail() async {
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching stage detail: $e');
    }
  }

  Future<void> fetchCurrentParticipant() async {
    if (userId == null) return;
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
      }
    } catch (e) {
      debugPrint('Error fetching participant data: $e');
    }
  }

  Future<void> fetchLeaderboard() async {
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).get();
      List<CompetitionParticipantModel> validParticipants = [];

      for (var doc in snapshot.docs) {
        var p = CompetitionParticipantModel.fromFirestore(doc);
        final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);

        if (stageLog != null) {
          p = p.copyWith(accumulativeScore: stageLog.score ?? 0.0);
          validParticipants.add(p);
        }
      }

      final currentUser = currentParticipant.value;
      final userLog = currentUser?.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);

      if (stage.value?.isTeamBased == true && currentUser?.schoolId != null) {
        myTeamMembers.value = validParticipants.where((p) => p.schoolId == currentUser!.schoolId).toList()..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
      }

      if (stage.value?.isMultiplayer == true && userLog?.roomId != null) {
        myRoomOpponents.value = validParticipants.where((p) {
          final pLog = p.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);
          return pLog?.roomId == userLog!.roomId;
        }).toList()..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
      }

      final isTeamBased = stage.value?.isTeamBased ?? false;

      if (isTeamBased) {
        Map<String, CompetitionParticipantModel> teamMap = {};

        for (var p in validParticipants) {
          String teamKey = p.schoolId ?? p.schoolName ?? 'unknown_squad';
          if (teamKey == 'unknown_squad' && p.schoolName == null) {
            teamKey = p.id ?? 'unknown_participant';
          }

          if (teamMap.containsKey(teamKey)) {
            final existingTeam = teamMap[teamKey]!;
            teamMap[teamKey] = existingTeam.copyWith(
              accumulativeScore: (existingTeam.accumulativeScore ?? 0.0) + (p.accumulativeScore ?? 0.0),
            );
          } else {
            teamMap[teamKey] = p;
          }
        }

        final sortedTeams = teamMap.values.toList()..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        leaderboard.value = sortedTeams.take(50).toList();
      } else {
        validParticipants.sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        leaderboard.value = validParticipants.take(50).toList();
      }
    } catch (e) {
      debugPrint('Error fetching stage leaderboard: $e');
    }
  }

  ParticipantStageLogModel? get userStageLog {
    if (currentParticipant.value == null || currentParticipant.value!.stageLogs == null) return null;
    return currentParticipant.value!.stageLogs!.firstWhereOrNull((log) => log.stageId == stageId);
  }

  Future<void> startExecution(BuildContext context) async {
    if (isStarting.value) return;

    final participant = currentParticipant.value;
    final currentStage = stage.value;

    if (participant == null || currentStage == null || userId == null) {
      _showWarning(context, 'System Error', 'Cannot verify your operative status.');
      return;
    }

    if (participant.survivalStatus == SurvivalStatus.eliminated) {
      _showWarning(context, 'Access Denied', 'You have been eliminated from this competition.');
      return;
    }

    // ==========================================
    // 🔹 VALIDASI WAKTU UJIAN
    // ==========================================
    final start = currentStage.startDate?.toDate();
    final end = currentStage.endDate?.toDate();

    // Perbarui waktu internet sekali lagi tepat sebelum klik eksekusi agar sangat akurat
    await _syncInternetTime();
    final now = currentTime.value ?? DateTime.now();

    if (start != null && now.isBefore(start)) {
      _showWarning(context, 'Mission Restricted', 'Terminal misi ini belum diotorisasi untuk dibuka. Silakan kembali sesuai jadwal yang telah ditentukan.');
      return;
    }

    if (end != null && now.isAfter(end)) {
      _showWarning(context, 'Mission Expired', 'Jendela waktu pengerjaan untuk operasi ini telah ditutup. Terminal tidak lagi menerima sinyal.');
      return;
    }

    if (currentStage.isTeamBased == true && currentStage.teamAssignmentMethod == TeamAssignmentMethod.self_select) {
      if (participant.schoolId == null || participant.schoolId!.isEmpty) {
        _showWarning(context, 'Deployment Blocked', 'Misi ini mewajibkan formasi regu. Silakan bergabung atau buat tim terlebih dahulu melalui panel SQUAD STATUS.');
        return;
      }
    }

    if (currentStage.requirePreviousStage == true && currentStage.prerequisiteStageId != null) {
      final previousStageLog = participant.stageLogs?.firstWhereOrNull((log) => log.stageId == currentStage.prerequisiteStageId);

      if (previousStageLog == null || previousStageLog.status != ParticipantStageStatus.passed) {
        _showWarning(context, 'Access Denied', 'You must pass the previous stage to unlock this mission.');
        return;
      }
    }

    final ParticipantStageStatus? oldLogStatus = userStageLog?.status;
    if (oldLogStatus != null && (oldLogStatus == ParticipantStageStatus.passed || oldLogStatus == ParticipantStageStatus.failed || oldLogStatus == ParticipantStageStatus.eliminated)) {
      _showWarning(context, 'Action Prohibited', 'You have already completed this mission sector.');
      return;
    }

    isStarting.value = true;

    try {
      final resultRef = dbRefs.competitionStageResultRef(competitionId, stageId);
      final existingResultQuery = await resultRef.where('userId', isEqualTo: userId).limit(1).get();

      if (existingResultQuery.docs.isEmpty) {
        final newResultDoc = resultRef.doc();
        int calcTime = 120 * (currentStage.questionIds?.length ?? 10);

        await newResultDoc.set({
          'competitionId': competitionId,
          'stageId': stageId,
          'participantId': participant.id,
          'userId': userId,
          'startAt': FieldValue.serverTimestamp(),
          'totalTimeSeconds': calcTime,
          'remainingSeconds': calcTime,
          'status': 'pending',
          'questionIds': currentStage.questionIds ?? [],
          'answers': [],
          'suspiciousAttempts': 0,
          'isPaused': false,
          'totalMark': 0.0,
          'isPassed': false,
        });
      }

      if (context.mounted) {
        if (currentStage.isMultiplayer == true && currentStage.roomAssignmentMethod == RoomAssignmentMethod.auto) {
          await AppRoutes.pushScreen(
            context: context,
            // child: MatchmakingScreen( ... ),
            child: const SizedBox(), // Placeholder
            type: TransitionType.slideFromBottom,
          );

          await _evaluatePostExecution(context, oldLogStatus);
        } else {
          if (existingResultQuery.docs.isNotEmpty) {
            await existingResultQuery.docs.first.reference.update({'status': 'playing', 'isPaused': false});
          }

          await AppRoutes.pushScreen(
            context: context,
            child: CompetitionPlayerScreen(
              competitionId: competitionId,
              stageId: stageId,
            ),
            type: TransitionType.slideFromBottom,
          );

          await _evaluatePostExecution(context, oldLogStatus);
        }
      }
    } catch (e) {
      debugPrint('Start execution error: $e');
      if (context.mounted) {
        _showWarning(context, 'Deployment Failed', 'Unable to establish secure connection to the arena.');
      }
    } finally {
      isStarting.value = false;
    }
  }

  Future<void> _evaluatePostExecution(BuildContext context, ParticipantStageStatus? oldLogStatus) async {
    await fetchCurrentParticipant();
    await fetchLeaderboard();

    final newLog = userStageLog;
    if (newLog != null && newLog.status != oldLogStatus) {
      final status = newLog.status;

      if (status == ParticipantStageStatus.passed || status == ParticipantStageStatus.failed) {
        final isPassed = (status == ParticipantStageStatus.passed);
        final score = newLog.score ?? 0.0;

        if (context.mounted) {
          _showPostExecutionFeedback(context, isPassed, score);
        }
      }
    }
  }

  void _showWarning(BuildContext context, String title, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE56A63).withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.error_warning_line, color: Color(0xFFE56A63), size: 40),
                const SizedBox(height: 16),
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE56A63),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('DISMISS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPostExecutionFeedback(BuildContext context, bool isPassed, double score) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isPassed ? const Color(0xFF10B981) : const Color(0xFFE56A63);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: color.withOpacity(0.5), width: 1.5),
              boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 40, spreadRadius: 5)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(isPassed ? Remix.medal_fill : Remix.skull_2_fill, color: color, size: 48),
                ),
                const SizedBox(height: 24),
                Text(
                  isPassed ? 'MISSION ACCOMPLISHED' : 'MISSION FAILED',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.3),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Data extraction complete. Your combat result is finalized.',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$score PTS',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color, letterSpacing: 1.0),
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('ACKNOWLEDGE', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
