import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class CompetitionTeamLobbyController extends GetxController {
  final String competitionId;
  final String stageId;
  final String participantId;

  CompetitionTeamLobbyController({
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;
  final joinCodeController = TextEditingController();

  // 隼 Stream untuk mengambil daftar Regu yang tersedia (Hanya yang berstatus Open)
  Stream<List<CompetitionTeamModel>> getAvailableTeamsStream() {
    return dbRefs.competitionTeamRef(competitionId, stageId).where('registration_status', isEqualTo: CompetitionTeamModel.teamRegistrationStatusString(TeamRegistrationStatus.open)).snapshots().map((snapshot) {
      final teams = snapshot.docs.map((doc) => CompetitionTeamModel.fromFirestore(doc)).toList();

      // 隼 PERBAIKAN: Mengubah rooms.sort menjadi teams.sort
      teams.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });
      return teams;
    });
  }

  // 隼 Fungsi Join Regu (Bisa lewat input kode ATAU klik dari list)
  Future<void> joinTeam(BuildContext context, {String? targetTeamCode}) async {
    final code = targetTeamCode ?? joinCodeController.text.trim().toUpperCase();

    if (code.isEmpty || code.length < 6) {
      _showCustomDialog(context, AppHelper.translate('invalid_code'), AppHelper.translate('enter_valid_6_digit_squad_code'));
      return;
    }

    isLoading.value = true;
    try {
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);

      // 隼 Lakukan query untuk mencari regu berdasarkan kode (Dilakukan DI LUAR transaksi)
      final teamQuery = await dbRefs.competitionTeamRef(competitionId, stageId).where('join_code', isEqualTo: code).limit(1).get();

      if (teamQuery.docs.isEmpty) {
        _showCustomDialog(context, AppHelper.translate('not_found'), AppHelper.translate('squad_not_found'));
        isLoading.value = false;
        return;
      }

      final teamDocRef = teamQuery.docs.first.reference;

      // Penampung error transaksi
      String? transactionError;

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // ==========================================
        // FASE 1: READ
        // ==========================================
        final partSnap = await transaction.get(participantDocRef);
        final teamSnap = await transaction.get(teamDocRef);

        // ==========================================
        // FASE 2: VALIDASI
        // ==========================================
        if (!partSnap.exists) {
          transactionError = AppHelper.translate('participant_profile_not_found');
          return;
        }
        final participant = CompetitionParticipantModel.fromFirestore(partSnap);

        if (!teamSnap.exists) {
          transactionError = AppHelper.translate("squad_data_not_found");
          return;
        }
        final team = CompetitionTeamModel.fromFirestore(teamSnap);

        final hasTeamInStage = participant.assignedTeams?.any((t) => t.stageId == stageId) ?? false;
        if (hasTeamInStage) {
          transactionError = AppHelper.translate("already_joined_squad_operation");
          return;
        }

        final regStatus = team.registrationStatus ?? TeamRegistrationStatus.open;
        if (regStatus == TeamRegistrationStatus.locked || regStatus == TeamRegistrationStatus.approved) {
          transactionError = AppHelper.translate('squad_registration_closed');
          return;
        }

        final members = team.memberIds ?? [];
        final maxMembers = team.maxMembers ?? 5;

        if (members.length >= maxMembers) {
          transactionError = AppHelper.translate('squad_capacity_reached', args: [maxMembers.toString()]);
          return;
        }
        if (members.contains(participantId)) {
          transactionError = AppHelper.translate("already_in_this_squad");
          return;
        }

        // ==========================================
        // FASE 3: WRITE
        // ==========================================
        final teamName = team.name ?? AppHelper.translate('squad_with_code', args: [code]);
        final isFull = (members.length + 1) >= maxMembers;

        List<String> updatedMembers = List.from(members);
        updatedMembers.add(participantId);

        // Jika regu kosong atau belum ada leader, tunjuk orang pertama ini sebagai leader otomatis
        String? currentLeaderId = team.leaderId;
        if (currentLeaderId == null || currentLeaderId.isEmpty || members.isEmpty) {
          currentLeaderId = participantId;
        }

        transaction.update(teamDocRef, {
          'member_ids': updatedMembers,
          'leader_id': currentLeaderId,
          'registration_status': CompetitionTeamModel.teamRegistrationStatusString(isFull ? TeamRegistrationStatus.locked : TeamRegistrationStatus.open),
        });

        List<ParticipantTeamModel> updatedTeams = List.from(participant.assignedTeams ?? []);
        updatedTeams.add(ParticipantTeamModel(stageId: stageId, teamId: teamDocRef.id, teamName: teamName, teamRegistrationCode: code));

        transaction.update(participantDocRef, {
          'assigned_teams': updatedTeams.map((e) => e.toMap()).toList(),
        });
      });

      if (transactionError != null) {
        throw Exception(transactionError);
      }

      if (context.mounted) {
        context.pop();
        _showCustomDialog(context, AppHelper.translate('squad_joined'), AppHelper.translate("successfully_joined_squad"), isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) {
        _showCustomDialog(context, AppHelper.translate("access_denied"), e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isLoading.value = false;
    }
  }

  void _showCustomDialog(BuildContext context, String title, String message, {bool isSuccess = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isSuccess ? const Color(0xFF6A82FB) : const Color(0xFFE56A63);
    final icon = isSuccess ? Remix.shield_check_line : Remix.error_warning_line;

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
              border: Border.all(color: color.withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 40),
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
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(AppHelper.translate("dismiss"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
