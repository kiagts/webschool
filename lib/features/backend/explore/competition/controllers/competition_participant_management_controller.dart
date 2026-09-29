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

  // 🔹 HAPUS PESERTA SEKALIGUS HASIL UJIAN AKTIF (ATOMIC BATCH WRITE)
  Future<void> deleteParticipant(BuildContext context, CompetitionParticipantModel participant) async {
    isLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();

      // 1. Tambahkan operasi hapus dokumen peserta utama ke antrean Batch
      if (participant.id != null) {
        final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participant.id);
        batch.delete(participantRef);
      }

      // 2. Kumpulkan seluruh Stage ID yang mungkin memiliki Result/Ujian aktif
      Set<String> stagesToClear = {};
      if (stageId != null) stagesToClear.add(stageId!);
      if (participant.stageLogs != null) {
        for (var log in participant.stageLogs!) {
          if (log.stageId != null) stagesToClear.add(log.stageId!);
        }
      }

      // 3. Kueri seluruh hasil ujian di stage terkait
      if (participant.userId != null && stagesToClear.isNotEmpty) {
        for (String sId in stagesToClear) {
          final resultSnap = await dbRefs.competitionStageResultRef(competitionId, sId).where('userId', isEqualTo: participant.userId).get();

          // Tambahkan operasi hapus dokumen hasil ujian ke antrean Batch
          for (var doc in resultSnap.docs) {
            batch.delete(doc.reference);
          }
        }
      }

      // 4. Eksekusi seluruh penghapusan secara atomik (semua terhapus, atau gagal semua)
      await batch.commit();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("participant_data_deleted_permanently"));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_delete_participant", args: [e.toString()]));
      }
    } finally {
      isLoading.value = false;
    }
  }
}
