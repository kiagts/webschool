import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class CompetitionParticipantManagementController extends GetxController {
  final String competitionId;
  final String? stageId;

  CompetitionParticipantManagementController({
    required this.competitionId,
    this.stageId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  final searchQuery = ''.obs;
  final selectedFilter = 'ALL'.obs;

  final participants = <CompetitionParticipantModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    _listenToParticipants();
  }

  Future<void> _listenToParticipants() async {
    try {
      bool requirePrev = false;
      String? prevStageId;

      if (stageId != null) {
        final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId!).get();
        if (stageDoc.exists) {
          final currentStage = CompetitionStageModel.fromFirestore(stageDoc);
          requirePrev = currentStage.requirePreviousStage ?? false;
          prevStageId = currentStage.prerequisiteStageId;
        }
      }

      dbRefs.competitionParticipantRef(competitionId).snapshots().listen((snapshot) {
        final list = <CompetitionParticipantModel>[];

        for (var doc in snapshot.docs) {
          final p = CompetitionParticipantModel.fromFirestore(doc);

          // Jika stageId dispesifikasi, filter berdasarkan syarat lulus stage sebelumnya
          if (stageId != null) {
            if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
              final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
              if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) {
                continue; // Jangan masukkan jika tidak lulus stage prasyarat
              }
            }
          }

          list.add(p);
        }

        list.sort((a, b) => (b.joinedAt?.millisecondsSinceEpoch ?? 0).compareTo(a.joinedAt?.millisecondsSinceEpoch ?? 0));
        participants.value = list;
      });
    } catch (e) {
      debugPrint('Error listening to participants: $e');
    }
  }

  // 🔹 UPDATE GLOBAL STATUS & NOTE
  Future<void> updateSurvivalStatus(BuildContext context, String participantId, SurvivalStatus newStatus, String? note) async {
    isLoading.value = true;
    try {
      await dbRefs.competitionParticipantRef(competitionId).doc(participantId).update({
        'survival_status': CompetitionParticipantModel.survivalStatusString(newStatus),
        'status_note': note,
        'eliminated_at': newStatus == SurvivalStatus.eliminated ? FieldValue.serverTimestamp() : null,
      });

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("participant_status_changed_success", args: [newStatus.name.toUpperCase()]));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_change_status", args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 UPDATE SPESIFIK STAGE STATUS & NOTE
  Future<void> updateStageStatus(BuildContext context, String participantId, String targetStageId, ParticipantStageStatus newStatus, String? note) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final ref = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
        final snap = await transaction.get(ref);

        if (!snap.exists) throw Exception(AppHelper.translate("participant_not_found"));

        final pData = CompetitionParticipantModel.fromFirestore(snap);
        List<ParticipantStageLogModel> logs = List.from(pData.stageLogs ?? []);

        final idx = logs.indexWhere((l) => l.stageId == targetStageId);
        if (idx != -1) {
          logs[idx] = logs[idx].copyWith(status: newStatus, note: note);
        } else {
          logs.add(ParticipantStageLogModel(stageId: targetStageId, status: newStatus, note: note));
        }

        transaction.update(ref, {'stage_logs': logs.map((e) => e.toMap()).toList()});
      });

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("stage_log_updated_successfully"));
      }
    } catch (e) {
      debugPrint('Error updating stage status: $e');
      if (context.mounted) AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteParticipant(BuildContext context, String participantId) async {
    isLoading.value = true;
    try {
      await dbRefs.competitionParticipantRef(competitionId).doc(participantId).delete();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("participant_data_deleted_permanently"));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_delete_participant", args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }
}
