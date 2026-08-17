import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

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

      final partSnap = await dbRefs.competitionParticipantRef(competitionId).get();
      for (var doc in partSnap.docs) {
        final p = CompetitionParticipantModel.fromFirestore(doc);
        if (p.userId != null) {
          participants[p.userId!] = p;
        }
      }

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
        // 🔹 FIX: Mengambil referensi dari assignedRooms, bukan dari stageLogs lagi.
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
          // 🔹 Jika ada roomName di participant model, kita gunakan, jika tidak pakai ID (atau logic dinamis lain)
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
        backgroundColor: isError ? const Color(0xFFE56A63) : const Color(0xFF10B981),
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

          // 🔹 FIX: Menambahkan parameter note saat tindakan administratif dilakukan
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

          // 🔹 FIX: Menambahkan parameter note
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

          // 🔹 FIX: Menambahkan parameter note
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
