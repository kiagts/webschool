import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class CompetitionTeamManagementController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionTeamManagementController({
    required this.competitionId,
    required this.stageId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  Stream<List<CompetitionTeamModel>> getTeamsStream() {
    return dbRefs.competitionTeamRef(competitionId, stageId).snapshots().map((snapshot) {
      final teams = snapshot.docs.map((doc) => CompetitionTeamModel.fromFirestore(doc)).toList();

      teams.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });

      return teams;
    });
  }

  // 🔹 Menambahkan parameter BuildContext untuk AppSnackbar
  Future<void> updateTeamRegistrationStatus(BuildContext context, String teamId, TeamRegistrationStatus newStatus) async {
    isLoading.value = true;
    try {
      await dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId).update({
        'registration_status': CompetitionTeamModel.teamRegistrationStatusString(newStatus),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Status regu berhasil diubah menjadi ${newStatus.name.toUpperCase()}');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> removeTeamMember(BuildContext context, String teamId, String memberId) async {
    try {
      await dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId).update({
        'member_ids': FieldValue.arrayRemove([memberId]),
      });
    } catch (e) {
      debugPrint('Error removing member: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal mengeluarkan anggota dari regu.');
      }
    }
  }
}
