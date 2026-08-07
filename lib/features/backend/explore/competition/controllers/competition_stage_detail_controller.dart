import 'dart:async';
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

  // 🔹 VALIDASI UTAMA UNTUK UI INTERAKSI
  bool get canInteractWithStage {
    final participant = currentParticipant.value;
    if (participant == null) return false;
    if (participant.survivalStatus == SurvivalStatus.eliminated) return false;
    if (isLockedByPrerequisite) return false;
    return true;
  }

  ParticipantTeamModel? get currentStageTeam {
    return currentParticipant.value?.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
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
      _syncInternetTime(),
    ]);
    await fetchLeaderboard();
    isLoading.value = false;
  }

  Future<void> _syncInternetTime() async {
    try {
      final time = await AppService.getInternetTime();
      if (time != null) {
        currentTime.value = time;
      } else {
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
    // ... [Tetap Sama Persis Seperti Implementasi Tim Leaderboard Terakhir Anda]
    try {
      final isTeamBased = stage.value?.isTeamBased ?? false;
      final isMultiplayer = stage.value?.isMultiplayer ?? false;

      final currentUser = currentParticipant.value;
      final userLog = currentUser?.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
      final userTeam = currentStageTeam;

      if (isTeamBased) {
        final teamSnap = await dbRefs.competitionTeamRef(competitionId, stageId).orderBy('accumulative_score', descending: true).limit(50).get();

        List<CompetitionParticipantModel> mappedTeams = [];
        for (var doc in teamSnap.docs) {
          final data = doc.data() as Map<String, dynamic>;
          mappedTeams.add(
            CompetitionParticipantModel(
              id: doc.id,
              name: data['name'] as String? ?? 'Unknown Squad',
              schoolName: data['name'] as String? ?? 'Unknown Squad',
              accumulativeScore: (data['accumulative_score'] as num?)?.toDouble() ?? 0.0,
            ),
          );
        }
        leaderboard.value = mappedTeams;
      } else {
        final snapshot = await dbRefs.competitionParticipantRef(competitionId).get();
        List<CompetitionParticipantModel> validSoloParticipants = [];

        for (var doc in snapshot.docs) {
          var p = CompetitionParticipantModel.fromFirestore(doc);
          final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
          if (stageLog != null) {
            p = p.copyWith(accumulativeScore: stageLog.score ?? 0.0);
            validSoloParticipants.add(p);
          }
        }
        validSoloParticipants.sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        leaderboard.value = validSoloParticipants.take(50).toList();
      }

      if (isTeamBased && userTeam?.teamId != null) {
        final membersSnap = await dbRefs.competitionParticipantRef(competitionId).get();
        List<CompetitionParticipantModel> myMembers = [];
        for (var doc in membersSnap.docs) {
          var p = CompetitionParticipantModel.fromFirestore(doc);
          final pTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
          if (pTeam?.teamId == userTeam!.teamId) {
            final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
            p = p.copyWith(accumulativeScore: stageLog?.score ?? 0.0);
            myMembers.add(p);
          }
        }
        myTeamMembers.value = myMembers..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
      }

      if (isMultiplayer && userLog?.roomId != null) {
        final roomDoc = await dbRefs.publicStageRoomRef(competitionId, stageId).doc(userLog!.roomId).get();
        if (roomDoc.exists) {
          final data = roomDoc.data() as Map<String, dynamic>;
          final participantsList = data['participants'] as List<dynamic>? ?? [];

          myRoomOpponents.value = participantsList.map((pData) {
            final pMap = pData as Map<String, dynamic>;
            return CompetitionParticipantModel(
              id: pMap['participant_id'] as String?,
              userId: pMap['user_id'] as String?,
              name: pMap['name'] as String?,
              avatarUrl: pMap['avatar_url'] as String?,
              schoolName: pMap['school_name'] as String?,
              accumulativeScore: (pMap['score'] as num?)?.toDouble() ?? 0.0,
            );
          }).toList()..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        }
      }
    } catch (e) {
      debugPrint('Error fetching stage leaderboard & panels: $e');
    }
  }

  ParticipantStageLogModel? get userStageLog {
    if (currentParticipant.value == null || currentParticipant.value!.stageLogs == null) return null;
    return currentParticipant.value!.stageLogs!.firstWhereOrNull((log) => log.stageId == stageId);
  }

  // ===========================================================================
  // 🔹 START EXECUTION (PENGAMANAN TRANSACTION PENUH)
  // ===========================================================================
  Future<void> startExecution(BuildContext context) async {
    if (isStarting.value) return;

    if (!canInteractWithStage) {
      _showWarning(context, 'Access Denied', 'Otorisasi ditolak. Anda tidak berhak melakukan deployment di operasi ini.');
      return;
    }

    final participant = currentParticipant.value!;
    final currentStage = stage.value!;

    // 🔹 1. VALIDASI WAKTU LOKAL (Mencegah request sia-sia ke server jika jelas sudah expired)
    await _syncInternetTime();
    final now = currentTime.value ?? DateTime.now();
    final start = currentStage.startDate?.toDate();
    final end = currentStage.endDate?.toDate();

    if (start != null && now.isBefore(start)) {
      _showWarning(context, 'Mission Restricted', 'Terminal misi ini belum diotorisasi untuk dibuka.');
      return;
    }
    if (end != null && now.isAfter(end)) {
      _showWarning(context, 'Mission Expired', 'Jendela waktu pengerjaan untuk operasi ini telah ditutup.');
      return;
    }

    isStarting.value = true;

    try {
      // Kita gunakan `userId` sebagai ID dokumen *Result* agar bisa di-Lock di dalam Transaction
      final resultDocRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participant.id);

      DocumentReference? newTeamDocRef;
      String? autoTeamId;
      String? autoTeamName;
      List<Map<String, dynamic>> updatedTeamsMap = [];

      // 🔹 PRE-CALCULATE AUTO TEAM SEBELUM TRANSACTION (Jika Perlu Dibuatkan Tim Baru)
      if (currentStage.isTeamBased == true) {
        final currentTeam = currentStageTeam;

        if (currentStage.teamAssignmentMethod == TeamAssignmentMethod.self_select) {
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            _showWarning(context, 'Deployment Blocked', 'Misi ini mewajibkan formasi regu. Silakan bergabung atau buat tim terlebih dahulu melalui panel SQUAD STATUS.');
            isStarting.value = false;
            return;
          }
        } else {
          // Auto Assign (Buatkan draft team baru)
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            newTeamDocRef = dbRefs.competitionTeamRef(competitionId, stageId).doc();
            autoTeamId = newTeamDocRef.id;
            autoTeamName = 'Squad ${participant.name?.split(' ').first ?? 'Alpha'}';

            final newTeamPointer = ParticipantTeamModel(stageId: stageId, teamId: autoTeamId, teamName: autoTeamName);
            List<ParticipantTeamModel> updatedTeams = List.from(participant.assignedTeams ?? []);
            updatedTeams.add(newTeamPointer);
            updatedTeamsMap = updatedTeams.map((e) => e.toMap()).toList();
          }
        }
      }

      // 🔹 2. EKSEKUSI TRANSACTION (Mengunci Database agar bebas Cheat)
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // 1. Baca Dokumen (Rules Firestore: Read harus sebelum Write)
        final resultSnap = await transaction.get(resultDocRef);
        final partSnap = await transaction.get(participantDocRef);

        if (!partSnap.exists) throw Exception('Sistem gagal memverifikasi identitas profil peserta Anda.');

        final pData = CompetitionParticipantModel.fromFirestore(partSnap);

        // 2. Validasi Keras di Level Server
        if (pData.survivalStatus == SurvivalStatus.eliminated) {
          throw Exception('Akses ditolak. Anda telah tereliminasi secara global.');
        }

        if (currentStage.requirePreviousStage == true && currentStage.prerequisiteStageId != null) {
          final prevLog = pData.stageLogs?.firstWhereOrNull((log) => log.stageId == currentStage.prerequisiteStageId);
          if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) {
            throw Exception('Anda belum menyelesaikan atau tidak lulus pada tahapan prasyarat sebelumnya.');
          }
        }

        final currentLog = pData.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
        if (currentLog != null && (currentLog.status == ParticipantStageStatus.passed || currentLog.status == ParticipantStageStatus.failed || currentLog.status == ParticipantStageStatus.eliminated)) {
          throw Exception('Operasi diblokir. Anda sudah pernah menyelesaikan pengerjaan pada terminal misi ini.');
        }

        // 3. Tulis Dokumen Result
        if (!resultSnap.exists) {
          int calcTime = 120 * (currentStage.questionIds?.length ?? 10);
          transaction.set(resultDocRef, {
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
        } else {
          // Jika dokumen sudah ada, berarti status Resume (Lanjutkan Ujian)
          transaction.update(resultDocRef, {'status': 'playing', 'isPaused': false});
        }

        // 4. Tulis Dokumen Tim Baru (Hanya jika Auto-Assign ter-trigger)
        if (newTeamDocRef != null && autoTeamId != null && autoTeamName != null) {
          transaction.set(newTeamDocRef, {
            'stage_id': stageId,
            'name': autoTeamName,
            'leader_id': participant.id,
            'member_ids': [participant.id],
            'accumulative_score': 0.0,
            'max_members': currentStage.teamSize ?? 5,
            'created_at': FieldValue.serverTimestamp(),
          });
          transaction.update(participantDocRef, {'assigned_teams': updatedTeamsMap});
        }
      });

      // 🔹 3. SUKSES TRANSACTION -> NAVIGASI KE DALAM GAME
      if (context.mounted) {
        // Segarkan data lokal agar mendeteksi tim baru jika tadi di auto-create
        await fetchCurrentParticipant();
        final oldLogStatus = userStageLog?.status;

        if (currentStage.isMultiplayer == true && currentStage.roomAssignmentMethod == RoomAssignmentMethod.auto) {
          await AppRoutes.pushScreen(
            context: context,
            child: const SizedBox(), // TODO: Ganti dengan MatchmakingScreen
            type: TransitionType.slideFromBottom,
          );
          await _evaluatePostExecution(context, oldLogStatus);
        } else {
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
        // Membersihkan teks Exception dari Firestore agar enak dibaca user
        _showWarning(context, 'Deployment Failed', e.toString().replaceAll('Exception: ', ''));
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
