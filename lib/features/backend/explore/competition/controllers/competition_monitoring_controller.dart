import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class _EvalEntity {
  final String id;
  final double score;
  final int timeSpent;
  final List<MonitoringData> members;
  final String roomId;
  bool isPassed = false;
  bool isWinner = false;

  _EvalEntity({
    required this.id,
    required this.score,
    required this.timeSpent,
    required this.members,
    required this.roomId,
  });
}

class MonitoringData {
  final CompetitionParticipantModel participant;
  final CompetitionStageResultModel? result;

  MonitoringData({required this.participant, this.result});

  StageResultStatus get status => result?.status ?? StageResultStatus.pending;
  double get score => result?.totalMark ?? 0.0;

  int get timeSpentSeconds {
    if (result == null) return 0;
    return result!.totalTimeSeconds - result!.remainingSeconds;
  }
}

class MonitoringGroup {
  final String id;
  final String title;
  final List<MonitoringData> members;
  final TeamScoringMethod scoringMethod;

  MonitoringGroup({
    required this.id,
    required this.title,
    required this.members,
    this.scoringMethod = TeamScoringMethod.average,
  });

  double get calculatedScore {
    if (members.isEmpty) return 0.0;

    List<double> scores = members.map((m) => m.score).toList();

    if (scoringMethod == TeamScoringMethod.highest) {
      return scores.reduce((a, b) => a > b ? a : b);
    } else if (scoringMethod == TeamScoringMethod.sum) {
      return scores.fold(0.0, (a, b) => a + b);
    } else {
      return scores.fold(0.0, (a, b) => a + b) / scores.length;
    }
  }
}

class CompetitionMonitoringController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionMonitoringController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();

  final isLoading = true.obs;

  final stage = Rxn<CompetitionStageModel>();
  final teams = <String, CompetitionTeamModel>{}.obs;

  final participants = <String, CompetitionParticipantModel>{}.obs;
  final liveResults = <String, CompetitionStageResultModel>{}.obs;

  List<CompetitionParticipantModel> get allStageParticipants => participants.values.toList();

  final sortBy = 'start_time'.obs;
  final activeFilter = 'Total'.obs;
  final viewMode = 'individual'.obs;

  StreamSubscription? _resultSubscription;

  @override
  void onInit() {
    super.onInit();
    _initializeMonitoring();
  }

  @override
  void onClose() {
    _resultSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeMonitoring() async {
    isLoading.value = true;
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (stageDoc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(stageDoc);

        if (stage.value?.isMultiplayer == true) {
          viewMode.value = 'room';
        } else if (stage.value?.isTeamBased == true) {
          viewMode.value = 'team';
        }

        if (stage.value?.isTeamBased == true) {
          final teamSnap = await dbRefs.competitionTeamRef(competitionId, stageId).get();
          for (var doc in teamSnap.docs) {
            teams[doc.id] = CompetitionTeamModel.fromFirestore(doc);
          }
        }
      }

      await _refreshAllLocalParticipants();

      _resultSubscription = dbRefs.competitionStageResultRef(competitionId, stageId).snapshots().listen((snapshot) {
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            liveResults.remove(change.doc.id);
          } else {
            final result = CompetitionStageResultModel.fromFirestore(change.doc);
            liveResults[result.userId] = result;
          }
        }
      });
    } catch (e) {
      debugPrint('Error monitoring data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 FIX: Pengecekan Syarat Kelulusan (Prerequisite Filter)
  Future<void> _refreshAllLocalParticipants() async {
    try {
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).get();

      final currentStage = stage.value;
      final bool requirePrev = currentStage?.requirePreviousStage ?? false;
      final String? prevStageId = currentStage?.prerequisiteStageId;

      final newParticipants = <String, CompetitionParticipantModel>{};

      for (var doc in partSnap.docs) {
        final p = CompetitionParticipantModel.fromFirestore(doc);

        // 1. Filter: Abaikan peserta yang sudah tereliminasi secara global
        //if (p.survivalStatus == SurvivalStatus.eliminated) continue;

        // 2. Filter: Prerequisite Stage (Hanya yang berstatus PASSED di stage sebelumnya yang lolos ditarik)
        if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
          final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
          if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) {
            continue; // Skip peserta ini dari daftar monitoring
          }
        }

        if (p.userId != null) {
          newParticipants[p.userId!] = p;
        }
      }

      participants.value = newParticipants;
    } catch (e) {
      debugPrint('Error refreshing participants: $e');
    }
  }

  void changeSorting(String newSort) => sortBy.value = newSort;
  void setFilter(String filter) => activeFilter.value = filter;
  void setViewMode(String mode) => viewMode.value = mode;

  List<MonitoringData> get processedData {
    List<MonitoringData> combinedData = participants.values.map((p) {
      return MonitoringData(participant: p, result: liveResults[p.userId]);
    }).toList();

    final filter = activeFilter.value;
    combinedData = combinedData.where((data) {
      if (filter == 'Total') return true;
      if (filter == 'Playing') return data.status == StageResultStatus.playing;
      if (filter == 'Submitted') return data.status == StageResultStatus.submitted || data.status == StageResultStatus.auto_submitted;
      if (filter == 'Pending') return data.status == StageResultStatus.pending;
      if (filter == 'Issues') return data.status == StageResultStatus.paused || data.status == StageResultStatus.suspended || (data.result?.violationLogs.isNotEmpty ?? false);
      return true;
    }).toList();

    combinedData.sort((a, b) {
      if (sortBy.value == 'score') {
        int scoreComp = b.score.compareTo(a.score);
        if (scoreComp != 0) return scoreComp;

        int timeComp = a.timeSpentSeconds.compareTo(b.timeSpentSeconds);
        if (timeComp != 0) return timeComp;

        return 0;
      } else {
        final timeA = a.result?.startAt?.toDate().millisecondsSinceEpoch ?? 0;
        final timeB = b.result?.startAt?.toDate().millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      }
    });

    return combinedData;
  }

  List<MonitoringGroup> get groupedProcessedData {
    final flatData = processedData;
    final scoringMethod = stage.value?.teamScoringMethod ?? TeamScoringMethod.average;

    Map<String, List<MonitoringData>> tempMap = {};
    for (var d in flatData) {
      String groupId = 'unassigned';
      if (viewMode.value == 'team') {
        groupId = d.participant.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId)?.teamId ?? 'unassigned';
      } else if (viewMode.value == 'room') {
        groupId = d.participant.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId)?.roomId ?? 'unassigned';
      }
      tempMap.putIfAbsent(groupId, () => []).add(d);
    }

    List<MonitoringGroup> result = [];
    tempMap.forEach((key, members) {
      String title = 'Unassigned / Lobby';
      if (key != 'unassigned') {
        if (viewMode.value == 'team') {
          title = teams[key]?.name ?? 'Squad $key';
        } else {
          final roomData = members.first.participant.assignedRooms?.firstWhereOrNull((r) => r.roomId == key);
          title = roomData?.roomName ?? 'Arena / Room $key';
        }
      }

      result.add(
        MonitoringGroup(
          id: key,
          title: title,
          members: members,
          scoringMethod: scoringMethod,
        ),
      );
    });

    result.sort((a, b) {
      if (a.id == 'unassigned') return 1;
      if (b.id == 'unassigned') return -1;
      return a.title.compareTo(b.title);
    });

    return result;
  }

  int get totalParticipants => participants.length;
  int get playingParticipants => liveResults.values.where((r) => r.status == StageResultStatus.playing).length;
  int get submittedParticipants => liveResults.values.where((r) => r.status == StageResultStatus.submitted || r.status == StageResultStatus.auto_submitted).length;
  int get pendingParticipants => totalParticipants - playingParticipants - submittedParticipants - suspendedParticipants;
  int get suspendedParticipants => liveResults.values.where((r) => r.status == StageResultStatus.suspended).length;
  int get suspiciousParticipants => liveResults.values.where((r) => r.violationLogs.isNotEmpty).length;

  void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
        backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _refreshLocalParticipant(String userId) async {
    final pDoc = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();
    if (pDoc.docs.isNotEmpty) {
      participants[userId] = CompetitionParticipantModel.fromFirestore(pDoc.docs.first);
    }
  }

  Future<void> finalizeStage(BuildContext context) async {
    final s = stage.value;
    if (s == null) return;

    isLoading.value = true;
    try {
      final criteria = s.passingCriteriaType ?? PassingCriteriaType.global_score;
      final quota = s.passingQuota ?? 0;
      final minScore = s.minimumScore ?? 0.0;
      final scoringMethod = s.teamScoringMethod ?? TeamScoringMethod.average;

      List<MonitoringData> listData = participants.values.map((p) => MonitoringData(participant: p, result: liveResults[p.userId])).toList();

      List<_EvalEntity> entities = [];

      // 1. Grouping Entitas (Sebagai Kesatuan Tim atau Individu Murni)
      if (s.isTeamBased == true) {
        Map<String, List<MonitoringData>> teamMap = {};
        for (var d in listData) {
          String teamId = d.participant.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId)?.teamId ?? 'unassigned_${d.participant.userId}';
          teamMap.putIfAbsent(teamId, () => []).add(d);
        }

        teamMap.forEach((teamId, members) {
          double teamScore = 0.0;
          int teamTime = 0;
          List<double> scores = members.map((m) => m.score).toList();

          if (scores.isNotEmpty) {
            if (scoringMethod == TeamScoringMethod.highest) {
              teamScore = scores.reduce((a, b) => a > b ? a : b);
            } else if (scoringMethod == TeamScoringMethod.sum) {
              teamScore = scores.fold(0.0, (a, b) => a + b);
            } else {
              teamScore = scores.fold(0.0, (a, b) => a + b) / scores.length;
            }
          }

          teamTime = members.fold(0, (sum, m) => sum + m.timeSpentSeconds);
          String rId = members.first.participant.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId)?.roomId ?? 'unassigned';

          entities.add(_EvalEntity(id: teamId, score: teamScore, timeSpent: teamTime, members: members, roomId: rId));
        });
      } else {
        for (var d in listData) {
          String rId = d.participant.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId)?.roomId ?? 'unassigned';
          entities.add(_EvalEntity(id: d.participant.userId!, score: d.score, timeSpent: d.timeSpentSeconds, members: [d], roomId: rId));
        }
      }

      // 2. Evaluasi Entitas berdasarkan Kriteria Kelulusan
      if (criteria == PassingCriteriaType.global_score) {
        for (var e in entities) {
          e.isPassed = e.score >= minScore;
        }
      } else if (criteria == PassingCriteriaType.global_quota || criteria == PassingCriteriaType.global_quota_time_sorted) {
        entities.sort((a, b) {
          int scoreComp = b.score.compareTo(a.score);
          if (scoreComp != 0) return scoreComp;
          if (criteria == PassingCriteriaType.global_quota_time_sorted) return a.timeSpent.compareTo(b.timeSpent);
          return 0;
        });
        for (int i = 0; i < entities.length; i++) {
          entities[i].isPassed = i < quota;
        }
      } else if (criteria == PassingCriteriaType.room_winner || criteria == PassingCriteriaType.room_quota) {
        int roomQuota = criteria == PassingCriteriaType.room_winner ? 1 : quota;
        Map<String, List<_EvalEntity>> roomMap = {};
        for (var e in entities) {
          roomMap.putIfAbsent(e.roomId, () => []).add(e);
        }
        roomMap.forEach((roomId, roomEntities) {
          roomEntities.sort((a, b) => b.score.compareTo(a.score));
          for (int i = 0; i < roomEntities.length; i++) {
            roomEntities[i].isPassed = i < roomQuota && roomId != 'unassigned';
          }
        });
      } else if (criteria == PassingCriteriaType.final_winner) {
        entities.sort((a, b) => b.score.compareTo(a.score));
        for (int i = 0; i < entities.length; i++) {
          entities[i].isPassed = i == 0;
          entities[i].isWinner = i == 0;
        }
      }

      // 3. Persiapkan Data Preview untuk UI
      List<_EvalEntity> passedEntities = entities.where((e) => e.isPassed).toList();
      List<_EvalEntity> failedEntities = entities.where((e) => !e.isPassed).toList();

      passedEntities.sort((a, b) => b.score.compareTo(a.score));
      failedEntities.sort((a, b) => b.score.compareTo(a.score));

      isLoading.value = false;

      // 4. Tampilkan Preview Dialog Modern
      bool confirm =
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              backgroundColor: Theme.of(context).cardColor,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 500, maxHeight: MediaQuery.of(context).size.height * 0.85),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(0.1), shape: BoxShape.circle),
                            child: const Icon(Remix.check_double_line, color: Color(0xFF6366F1)),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text("Preview Finalisasi", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700), maxLines: 1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Berikut simulasi kelulusan berdasarkan kriteria: ${s.passingCriteriaType?.name.toUpperCase().replaceAll('_', ' ') ?? 'SCORE'}. Harap tinjau kembali sebelum dikunci ke database.",
                        style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, height: 1.5),
                      ),
                      const SizedBox(height: 20),

                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListView(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.all(12),
                            children: [
                              if (passedEntities.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                                  child: Text(
                                    "Memenuhi Syarat (${passedEntities.length} ${s.isTeamBased == true ? 'Regu' : 'Operative'})",
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF10B981)),
                                  ),
                                ),
                                ...passedEntities.map(
                                  (e) => _PreviewEntityCard(
                                    entity: e,
                                    isPassed: true,
                                    isTeamBased: s.isTeamBased ?? false,
                                    title: s.isTeamBased == true ? (teams[e.id]?.name ?? 'Squad ${e.id.substring(0, 4)}') : (e.members.first.participant.name ?? 'Anonim'),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (failedEntities.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                                  child: Text(
                                    "Tereliminasi (${failedEntities.length} ${s.isTeamBased == true ? 'Regu' : 'Operative'})",
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFFEF4444)),
                                  ),
                                ),
                                ...failedEntities.map(
                                  (e) => _PreviewEntityCard(
                                    entity: e,
                                    isPassed: false,
                                    isTeamBased: s.isTeamBased ?? false,
                                    title: s.isTeamBased == true ? (teams[e.id]?.name ?? 'Squad ${e.id.substring(0, 4)}') : (e.members.first.participant.name ?? 'Anonim'),
                                  ),
                                ),
                              ],
                              if (passedEntities.isEmpty && failedEntities.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Center(
                                    child: Text("Tidak ada operative yang memenuhi kriteria.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text("Batal", style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6366F1), elevation: 0),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text("Simpan Perubahan", style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ) ??
          false;

      if (!confirm) return;

      isLoading.value = true;

      // 5. Unroll Status ke Individu
      Map<String, SurvivalStatus> newSurvival = {};
      Map<String, ParticipantStageStatus> newStageStatus = {};

      for (var e in entities) {
        for (var m in e.members) {
          final uId = m.participant.userId!;
          newSurvival[uId] = e.isWinner ? SurvivalStatus.winner : (e.isPassed ? SurvivalStatus.alive : SurvivalStatus.eliminated);
          newStageStatus[uId] = e.isPassed ? ParticipantStageStatus.passed : ParticipantStageStatus.failed;
        }
      }

      // 6. Terapkan menggunakan Transaction yang AMAN (Semua GET dieksekusi di awal)
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // -------------------------------------------------------------
        // FASE 1: READ SEMUA DOKUMEN YANG DIPERLUKAN
        // -------------------------------------------------------------
        List<DocumentReference> refsToFetch = listData.map((d) => dbRefs.competitionParticipantRef(competitionId).doc(d.participant.id)).toList();

        // Lakukan pembacaan secara parallel untuk efisiensi
        List<DocumentSnapshot> participantSnapshots = await Future.wait(refsToFetch.map((ref) => transaction.get(ref)));

        // -------------------------------------------------------------
        // FASE 2: KALKULASI & VALIDASI BATCH UPDATE
        // -------------------------------------------------------------
        Map<DocumentReference, Map<String, dynamic>> updateOperations = {};

        for (int i = 0; i < participantSnapshots.length; i++) {
          final snap = participantSnapshots[i];
          if (!snap.exists) continue;

          final freshData = CompetitionParticipantModel.fromFirestore(snap);
          final uId = freshData.userId!;

          List<ParticipantStageLogModel> logs = List.from(freshData.stageLogs ?? []);
          final logIdx = logs.indexWhere((l) => l.stageId == stageId);
          final nStatus = newStageStatus[uId] ?? ParticipantStageStatus.failed;

          if (logIdx != -1) {
            logs[logIdx] = logs[logIdx].copyWith(status: nStatus, note: 'Evaluated & Finalized by System');
          } else {
            logs.add(ParticipantStageLogModel(stageId: stageId, status: nStatus, note: 'Evaluated & Finalized by System'));
          }

          updateOperations[snap.reference] = {
            'survival_status': CompetitionParticipantModel.survivalStatusString(newSurvival[uId]),
            'stage_logs': logs.map((e) => e.toMap()).toList(),
          };
        }

        // -------------------------------------------------------------
        // FASE 3: EKSEKUSI WRITE
        // -------------------------------------------------------------
        updateOperations.forEach((ref, data) {
          transaction.update(ref, data);
        });
      });

      await _refreshAllLocalParticipants();
      _showSnackBar(context, 'Finalisasi berhasil diterapkan.');
    } catch (e) {
      _showSnackBar(context, 'Gagal melakukan finalisasi: $e', isError: true);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> sendParticipantMessage(BuildContext context, String userId, String message) async {
    try {
      String finalMessage = '';
      if (message.trim().isNotEmpty) finalMessage = '[Commander]: $message';
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId).update({'proctorMessage': finalMessage});
      _showSnackBar(context, 'Pesan berhasil dikirim.');
    } catch (e) {
      _showSnackBar(context, 'Gagal mengirim pesan: $e', isError: true);
    }
  }

  Future<void> toggleParticipantPause(BuildContext context, CompetitionStageResultModel result, {String? pauseMessage}) async {
    try {
      if (result.isPaused) {
        await dbRefs.competitionStageResultRef(competitionId, stageId).doc(result.userId).update({
          'isPaused': false,
          'status': stageResultStatusRequest(StageResultStatus.playing),
          'proctorMessage': '',
        });
        _showSnackBar(context, 'Operasi dilanjutkan.');
      } else {
        String finalMessage = '';
        if (pauseMessage != null && pauseMessage.isNotEmpty) finalMessage = '[Commander]: $pauseMessage';
        await dbRefs.competitionStageResultRef(competitionId, stageId).doc(result.userId).update({
          'isPaused': true,
          'status': stageResultStatusRequest(StageResultStatus.paused),
          if (finalMessage.isNotEmpty) 'proctorMessage': finalMessage,
        });
        _showSnackBar(context, 'Operasi dijeda.');
      }
    } catch (e) {
      _showSnackBar(context, 'Gagal menjeda/melanjutkan: $e', isError: true);
    }
  }

  Future<void> resetParticipant(BuildContext context, String userId) async {
    try {
      final resultRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.delete(resultRef);

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          updatedLogs.removeWhere((log) => log.stageId == stageId);

          transaction.update(partDocRef, {
            'stage_logs': updatedLogs.map((e) => e.toMap()).toList(),
          });
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, 'Data operasi dihapus. Operative dapat memulai dari awal.');
    } catch (e) {
      _showSnackBar(context, 'Gagal mereset operasi: $e', isError: true);
    }
  }

  Future<void> suspendParticipant(BuildContext context, String userId) async {
    try {
      final resultRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(resultRef, {
          'status': stageResultStatusRequest(StageResultStatus.suspended),
          'finishAt': FieldValue.serverTimestamp(),
          'proctorMessage': 'Misi dihentikan paksa oleh Commander (Pelanggaran).',
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = 'Suspended in Live Monitoring by Admin.';
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.eliminated, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.eliminated, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, 'Operative berhasil disuspend.');
    } catch (e) {
      _showSnackBar(context, 'Gagal melakukan suspend: $e', isError: true);
    }
  }

  Future<void> markParticipantAsDone(BuildContext context, String userId) async {
    try {
      final resultRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(resultRef, {
          'status': stageResultStatusRequest(StageResultStatus.submitted),
          'finishAt': FieldValue.serverTimestamp(),
          'proctorMessage': 'Misi diselesaikan manual oleh Commander.',
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = 'Marked as Done in Live Monitoring by Admin.';
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.waiting, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.waiting, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, 'Operasi ditandai selesai.');
    } catch (e) {
      _showSnackBar(context, 'Gagal menandai selesai: $e', isError: true);
    }
  }

  Future<void> reactivateParticipant(BuildContext context, String userId) async {
    try {
      final resultRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(resultRef, {
          'status': stageResultStatusRequest(StageResultStatus.playing),
          'finishAt': FieldValue.delete(),
          'isPaused': false,
          'proctorMessage': "Akses misi dibuka kembali. Silakan lanjutkan.",
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = 'Reactivated in Live Monitoring by Admin.';
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.in_progress, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.in_progress, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, 'Akses berhasil dibuka kembali.');
    } catch (e) {
      _showSnackBar(context, 'Gagal membuka akses: $e', isError: true);
    }
  }
}

// =========================================================================
// 🔹 MODERN WIDGET & CUSTOM PAINTER UNTUK PREVIEW KELULUSAN
// =========================================================================

class _PreviewEntityCard extends StatefulWidget {
  final _EvalEntity entity;
  final bool isPassed;
  final bool isTeamBased;
  final String title;

  const _PreviewEntityCard({
    required this.entity,
    required this.isPassed,
    required this.isTeamBased,
    required this.title,
  });

  @override
  State<_PreviewEntityCard> createState() => _PreviewEntityCardState();
}

class _PreviewEntityCardState extends State<_PreviewEntityCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.isPassed ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: CustomPaint(
        painter: _ModernPreviewCardPainter(color: color, isDark: isDark),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.isTeamBased
              ? () {
                  setState(() {
                    _isExpanded = !_isExpanded;
                  });
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (widget.isTeamBased) ...[
                            const SizedBox(height: 4),
                            Text('${widget.entity.members.length} Anggota', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        '${widget.entity.score.toStringAsFixed(1)} %',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                      ),
                    ),
                    if (widget.isTeamBased) ...[
                      const SizedBox(width: 12),
                      Icon(_isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line, size: 18, color: Theme.of(context).disabledColor),
                    ],
                  ],
                ),
                if (_isExpanded && widget.isTeamBased) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16.0),
                    child: Column(
                      children: widget.entity.members.map((m) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10.0),
                          child: Row(
                            children: [
                              Icon(Remix.user_line, size: 14, color: Theme.of(context).disabledColor),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  m.participant.name ?? 'Anonim',
                                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${m.score.toStringAsFixed(1)} %',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernPreviewCardPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  _ModernPreviewCardPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final radius = const Radius.circular(12);
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(rect, radius);

    // Subtle background
    final bgPaint = Paint()
      ..color = color.withOpacity(0.03)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    // Soft modern border
    final borderPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    // Left modern indicator pill
    final accentPaint = Paint()
      ..color = color.withOpacity(0.8)
      ..style = PaintingStyle.fill;
    final accentRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 16, 3, size.height - 32),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(accentRect, accentPaint);

    // Decorative geometric pattern (right side)
    canvas.save();
    canvas.clipRRect(rrect);
    final patternPaint = Paint()
      ..color = color.withOpacity(0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (double i = size.width - 60; i < size.width + 20; i += 8) {
      canvas.drawLine(Offset(i, -10), Offset(i - 20, 40), patternPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
