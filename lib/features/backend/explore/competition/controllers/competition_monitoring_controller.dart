import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

// =========================================================================
// DATA MODELS UNTUK MONITORING
// =========================================================================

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
  final int totalQuestions;

  // State Animasi & Ranking
  int rank = 0;
  int previousRank = 0;
  double previousProgress = 0.0;

  MonitoringData({required this.participant, this.result, this.totalQuestions = 1});

  StageResultStatus get status => result?.status ?? StageResultStatus.pending;
  double get score => result?.totalMark ?? 0.0;

  int get timeSpentSeconds {
    if (result == null) return 0;
    return result!.totalTimeSeconds - result!.remainingSeconds;
  }

  int get answeredCount => result?.answers.length ?? 0;

  int get totalCount => totalQuestions > 0 ? totalQuestions : 1;

  double get progress => (answeredCount / totalCount).clamp(0.0, 1.0);
  int get warningCount => result?.violationLogs.length ?? 0;
}

class MonitoringGroup {
  final String id;
  final String title;
  final List<MonitoringData> members;
  final TeamScoringMethod scoringMethod;

  int rank = 0;
  int previousRank = 0;
  double previousProgress = 0.0;

  MonitoringGroup({
    required this.id,
    required this.title,
    required this.members,
    this.scoringMethod = TeamScoringMethod.average,
  });

  double get calculatedScore {
    if (members.isEmpty) return 0.0;
    List<double> scores = members.map((m) => m.score).toList();
    if (scoringMethod == TeamScoringMethod.highest)
      return scores.reduce((a, b) => a > b ? a : b);
    else if (scoringMethod == TeamScoringMethod.sum)
      return scores.fold(0.0, (a, b) => a + b);
    else
      return scores.fold(0.0, (a, b) => a + b) / scores.length;
  }

  double get calculatedProgress {
    if (members.isEmpty) return 0.0;
    return members.map((m) => m.progress).fold(0.0, (a, b) => a + b) / members.length;
  }
}

// =========================================================================
// CONTROLLER
// =========================================================================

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

  final sortBy = 'score'.obs;
  final activeFilter = 'Total'.obs;
  final viewMode = 'individual'.obs;

  final Map<String, int> rankHistory = {};
  final Map<String, double> progHistory = {};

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

  int _getStageTotalQuestions(CompetitionStageModel? stageData) {
    if (stageData == null) return 1;

    int numQ = stageData.numberOfQuestion ?? 0;
    int qLen = stageData.questionIds?.length ?? 0;

    int total = 1;
    if (numQ == 0) {
      total = qLen;
    } else if (qLen > 0) {
      if (qLen > numQ) {
        total = numQ;
      } else if (qLen < numQ) {
        total = qLen;
      } else {
        total = numQ;
      }
    } else {
      total = numQ;
    }

    return total > 0 ? total : 1;
  }

  Future<void> _initializeMonitoring() async {
    isLoading.value = true;
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (stageDoc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(stageDoc);

        if (stage.value?.isMultiplayer == true)
          viewMode.value = 'room';
        else if (stage.value?.isTeamBased == true)
          viewMode.value = 'team';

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

  Future<void> _refreshAllLocalParticipants() async {
    try {
      final partSnap = await dbRefs.competitionParticipantRef(competitionId).get();

      final currentStage = stage.value;
      final bool requirePrev = currentStage?.requirePreviousStage ?? false;
      final String? prevStageId = currentStage?.prerequisiteStageId;

      final newParticipants = <String, CompetitionParticipantModel>{};

      for (var doc in partSnap.docs) {
        final p = CompetitionParticipantModel.fromFirestore(doc);

        if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
          final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
          if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) continue;
        }

        if (p.userId != null) newParticipants[p.userId!] = p;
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
    final finalTotalQ = _getStageTotalQuestions(stage.value);

    List<MonitoringData> combinedData = participants.values.map((p) {
      return MonitoringData(participant: p, result: liveResults[p.userId], totalQuestions: finalTotalQ);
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
        return b.progress.compareTo(a.progress);
      } else {
        final timeA = a.result?.startAt?.toDate().millisecondsSinceEpoch ?? 0;
        final timeB = b.result?.startAt?.toDate().millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      }
    });

    for (int i = 0; i < combinedData.length; i++) {
      final d = combinedData[i];
      d.rank = i + 1;
      d.previousRank = rankHistory[d.participant.userId!] ?? d.rank;
      d.previousProgress = progHistory[d.participant.userId!] ?? d.progress;

      rankHistory[d.participant.userId!] = d.rank;
      progHistory[d.participant.userId!] = d.progress;
    }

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
      String title = AppHelper.translate("unassigned_lobby");
      if (key != 'unassigned') {
        if (viewMode.value == 'team')
          title = teams[key]?.name ?? AppHelper.translate("squad_name_placeholder", args: [key]);
        else {
          final roomData = members.first.participant.assignedRooms?.firstWhereOrNull((r) => r.roomId == key);
          title = roomData?.roomName ?? AppHelper.translate("arena_room_placeholder", args: [key]);
        }
      }

      if (viewMode.value == 'room') {
        members.sort((a, b) {
          int scoreComp = b.score.compareTo(a.score);
          if (scoreComp != 0) return scoreComp;
          return a.timeSpentSeconds.compareTo(b.timeSpentSeconds);
        });
        for (int i = 0; i < members.length; i++) {
          final d = members[i];
          d.rank = i + 1;
          d.previousRank = rankHistory['room_${key}_${d.participant.userId}'] ?? d.rank;
          d.previousProgress = progHistory['room_${key}_${d.participant.userId}'] ?? d.progress;

          rankHistory['room_${key}_${d.participant.userId}'] = d.rank;
          progHistory['room_${key}_${d.participant.userId}'] = d.progress;
        }
      } else {
        members.sort((a, b) => b.score.compareTo(a.score));
      }

      result.add(MonitoringGroup(id: key, title: title, members: members, scoringMethod: scoringMethod));
    });

    result.sort((a, b) {
      if (a.id == 'unassigned') return 1;
      if (b.id == 'unassigned') return -1;
      if (viewMode.value == 'room') return a.title.compareTo(b.title);

      int scoreComp = b.calculatedScore.compareTo(a.calculatedScore);
      if (scoreComp != 0) return scoreComp;
      return b.calculatedProgress.compareTo(a.calculatedProgress);
    });

    for (int i = 0; i < result.length; i++) {
      final g = result[i];
      g.rank = i + 1;
      g.previousRank = rankHistory['group_${g.id}'] ?? g.rank;
      g.previousProgress = progHistory['group_${g.id}'] ?? g.calculatedProgress;

      rankHistory['group_${g.id}'] = g.rank;
      progHistory['group_${g.id}'] = g.calculatedProgress;
    }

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

      if (criteria == PassingCriteriaType.global_score) {
        for (var e in entities) {
          e.isPassed = e.score >= minScore;
        }
      } else if (criteria == PassingCriteriaType.global_quota || criteria == PassingCriteriaType.global_quota_time_sorted) {
        // 1. Sort: Selalu urutkan berdasarkan skor tertinggi, lalu waktu tercepat (meskipun global_quota biasa)
        entities.sort((a, b) {
          int scoreComp = b.score.compareTo(a.score);
          if (scoreComp != 0) return scoreComp;
          return a.timeSpent.compareTo(b.timeSpent);
        });

        // 2. Evaluasi Kuota dan Toleransi Nilai Seri (Tie-breaker)
        if (entities.isNotEmpty && quota > 0) {
          // Cari batas terbawah (cutoff) yang masuk ke dalam kuota
          int cutoffIndex = (quota <= entities.length) ? quota - 1 : entities.length - 1;
          _EvalEntity cutoffEntity = entities[cutoffIndex];

          for (int i = 0; i < entities.length; i++) {
            if (i <= cutoffIndex) {
              // Jika masuk secara indeks murni dalam kuota, pasti lulus
              entities[i].isPassed = true;
            } else {
              // Jika di luar indeks kuota, cek apakah nilainya setara dengan nilai di batas terbawah
              if (criteria == PassingCriteriaType.global_quota) {
                // global_quota: Luluskan jika skor sama persis dengan skor terbawah yang lolos, tanpa mempedulikan waktu
                entities[i].isPassed = (entities[i].score == cutoffEntity.score);
              } else {
                // global_quota_time_sorted: Luluskan hanya jika SKOR dan WAKTU sama persis dengan yang terbawah
                entities[i].isPassed = (entities[i].score == cutoffEntity.score && entities[i].timeSpent == cutoffEntity.timeSpent);
              }
            }
          }
        } else {
          for (var e in entities) {
            e.isPassed = false;
          }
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

      List<_EvalEntity> passedEntities = entities.where((e) => e.isPassed).toList();
      List<_EvalEntity> failedEntities = entities.where((e) => !e.isPassed).toList();

      passedEntities.sort((a, b) => b.score.compareTo(a.score));
      failedEntities.sort((a, b) => b.score.compareTo(a.score));

      isLoading.value = false;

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
                          Expanded(
                            child: Text(AppHelper.translate("preview_finalization"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700), maxLines: 1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate("passing_simulation_criteria_warning", args: [s.passingCriteriaType?.name.toUpperCase().replaceAll('_', ' ') ?? 'SCORE']),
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
                                    AppHelper.translate("meet_requirements_count", args: [passedEntities.length.toString(), AppHelper.translate(s.isTeamBased == true ? "squad_label" : "operative_label")]),
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF10B981)),
                                  ),
                                ),
                                ...passedEntities.map(
                                  (e) => _PreviewEntityCard(
                                    entity: e,
                                    isPassed: true,
                                    isTeamBased: s.isTeamBased ?? false,
                                    title: s.isTeamBased == true ? (teams[e.id]?.name ?? AppHelper.translate("squad_name_placeholder", args: [e.id.substring(0, 4)])) : (e.members.first.participant.name ?? AppHelper.translate("anonymous")),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              if (failedEntities.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                                  child: Text(
                                    AppHelper.translate("eliminated_count", args: [failedEntities.length.toString(), AppHelper.translate(s.isTeamBased == true ? "squad_label" : "operative_label")]),
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFFEF4444)),
                                  ),
                                ),
                                ...failedEntities.map(
                                  (e) => _PreviewEntityCard(
                                    entity: e,
                                    isPassed: false,
                                    isTeamBased: s.isTeamBased ?? false,
                                    title: s.isTeamBased == true ? (teams[e.id]?.name ?? AppHelper.translate("squad_name_placeholder", args: [e.id.substring(0, 4)])) : (e.members.first.participant.name ?? AppHelper.translate("anonymous")),
                                  ),
                                ),
                              ],
                              if (passedEntities.isEmpty && failedEntities.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Center(
                                    child: Text(AppHelper.translate("no_operative_criteria"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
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
                            child: Text(AppHelper.translate("cancel_id"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6366F1), elevation: 0),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(AppHelper.translate("save_changes_id"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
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

      Map<String, SurvivalStatus> newSurvival = {};
      Map<String, ParticipantStageStatus> newStageStatus = {};

      for (var e in entities) {
        for (var m in e.members) {
          final uId = m.participant.userId!;
          newSurvival[uId] = e.isWinner ? SurvivalStatus.winner : (e.isPassed ? SurvivalStatus.alive : SurvivalStatus.eliminated);
          newStageStatus[uId] = e.isPassed ? ParticipantStageStatus.passed : ParticipantStageStatus.failed;
        }
      }

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        List<DocumentReference> refsToFetch = listData.map((d) => dbRefs.competitionParticipantRef(competitionId).doc(d.participant.id)).toList();
        List<DocumentSnapshot> participantSnapshots = await Future.wait(refsToFetch.map((ref) => transaction.get(ref)));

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
            logs[logIdx] = logs[logIdx].copyWith(status: nStatus, note: AppHelper.translate("evaluated_finalized_system"));
          } else {
            logs.add(ParticipantStageLogModel(stageId: stageId, status: nStatus, note: AppHelper.translate("evaluated_finalized_system")));
          }

          updateOperations[snap.reference] = {
            'survival_status': CompetitionParticipantModel.survivalStatusString(newSurvival[uId]),
            'stage_logs': logs.map((e) => e.toMap()).toList(),
          };
        }

        updateOperations.forEach((ref, data) {
          transaction.update(ref, data);
        });
      });

      await _refreshAllLocalParticipants();
      _showSnackBar(context, AppHelper.translate("finalization_applied_successfully"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_to_finalize", args: [e.toString()]), isError: true);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> sendParticipantMessage(BuildContext context, String userId, String message) async {
    try {
      String finalMessage = '';
      if (message.trim().isNotEmpty) finalMessage = AppHelper.translate("commander_message_prefix", args: [message]);
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId).update({'proctorMessage': finalMessage});
      _showSnackBar(context, AppHelper.translate("message_sent_successfully"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_to_send_message", args: [e.toString()]), isError: true);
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
        _showSnackBar(context, AppHelper.translate("operation_resumed"));
      } else {
        String finalMessage = '';
        if (pauseMessage != null && pauseMessage.isNotEmpty) finalMessage = AppHelper.translate("commander_message_prefix", args: [pauseMessage]);
        await dbRefs.competitionStageResultRef(competitionId, stageId).doc(result.userId).update({
          'isPaused': true,
          'status': stageResultStatusRequest(StageResultStatus.paused),
          if (finalMessage.isNotEmpty) 'proctorMessage': finalMessage,
        });
        _showSnackBar(context, AppHelper.translate("operation_paused"));
      }
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_pause_resume", args: [e.toString()]), isError: true);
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
      _showSnackBar(context, AppHelper.translate("operation_data_deleted_start_over"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_reset_operation", args: [e.toString()]), isError: true);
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
          'proctorMessage': AppHelper.translate("mission_force_stopped_violation"),
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = AppHelper.translate("suspended_live_monitoring_admin");
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.eliminated, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.eliminated, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, AppHelper.translate("operative_suspended_successfully"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_to_suspend", args: [e.toString()]), isError: true);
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
          'proctorMessage': AppHelper.translate("mission_completed_manually_commander"),
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = AppHelper.translate("marked_done_live_monitoring");
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.waiting, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.waiting, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, AppHelper.translate("operation_marked_completed"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_mark_completed", args: [e.toString()]), isError: true);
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
          'proctorMessage': AppHelper.translate("mission_access_reopened"),
        });

        if (partSnap.docs.isNotEmpty) {
          final partDocRef = partSnap.docs.first.reference;
          final pData = CompetitionParticipantModel.fromFirestore(partSnap.docs.first);

          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          final note = AppHelper.translate("reactivated_live_monitoring");
          if (idx != -1) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.in_progress, note: note);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.in_progress, note: note));
          }

          transaction.update(partDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      await _refreshLocalParticipant(userId);
      _showSnackBar(context, AppHelper.translate("access_reopened_successfully"));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate("failed_open_access", args: [e.toString()]), isError: true);
    }
  }

  // =====================================
  // 🔹 FUNGSI BARU: RESET DEVICE PESERTA
  // =====================================
  Future<void> resetParticipantDevice(BuildContext context, String userId) async {
    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId).update({
        'deviceId': null,
        'deviceInfo': null,
      });

      if (context.mounted) {
        _showSnackBar(context, "Sesi perangkat peserta berhasil di-reset.");
      }
    } catch (e) {
      debugPrint('Failed to reset device session: $e');
      if (context.mounted) {
        _showSnackBar(context, "Gagal me-reset sesi perangkat: $e", isError: true);
      }
    }
  }
}

// =========================================================================
// WIDGET & CUSTOM PAINTER PREVIEW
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
          onTap: widget.isTeamBased ? () => setState(() => _isExpanded = !_isExpanded) : null,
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
                            Text(
                              AppHelper.translate("members_count", args: [widget.entity.members.length.toString()]),
                              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                            ),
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
                                  m.participant.name ?? AppHelper.translate("anonymous"),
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

    final bgPaint = Paint()
      ..color = color.withOpacity(0.03)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    final borderPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    final accentPaint = Paint()
      ..color = color.withOpacity(0.8)
      ..style = PaintingStyle.fill;
    final accentRect = RRect.fromRectAndCorners(Rect.fromLTWH(0, 16, 3, size.height - 32), topRight: const Radius.circular(4), bottomRight: const Radius.circular(4));
    canvas.drawRRect(accentRect, accentPaint);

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
