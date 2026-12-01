import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class CompetitionRoomLobbyController extends GetxController {
  final String competitionId;
  final String stageId;
  final String participantId;

  CompetitionRoomLobbyController({
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;
  final joinCodeController = TextEditingController();

  Stream<List<StageRoomModel>> getAvailableRoomsStream() {
    return dbRefs.publicStageRoomRef(competitionId, stageId).where('status', isEqualTo: StageRoomModel.roomStatusString(RoomStatus.waiting)).where('registration_status', isEqualTo: StageRoomModel.roomRegistrationStatusString(RoomRegistrationStatus.open)).snapshots().map((snapshot) {
      final rooms = snapshot.docs.map((doc) => StageRoomModel.fromFirestore(doc)).toList();
      rooms.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });
      return rooms;
    });
  }

  Future<void> joinRoom(BuildContext context, {String? targetRoomId}) async {
    final code = targetRoomId ?? joinCodeController.text.trim().toUpperCase();

    if (code.isEmpty || code.length < 6) {
      _showCustomDialog(context, AppHelper.translate('invalid_code'), AppHelper.translate('enter_valid_6_digit_arena_code'));
      return;
    }

    isLoading.value = true;
    try {
      final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(code);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
      final stageDocRef = dbRefs.competitionStageRef(competitionId).doc(stageId);

      String? transactionError;

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // ==========================================
        // FASE 1: READ (Tarik semua data di awal)
        // ==========================================
        final stageDoc = await transaction.get(stageDocRef);
        final roomDoc = await transaction.get(roomRef);
        final participantDoc = await transaction.get(participantRef);

        if (!roomDoc.exists) {
          transactionError = AppHelper.translate('arena_with_code_not_found', args: [code]);
          return;
        }

        final stage = CompetitionStageModel.fromFirestore(stageDoc);
        final isTeamBased = stage.isTeamBased ?? false;
        final p = CompetitionParticipantModel.fromFirestore(participantDoc);

        CompetitionTeamModel? teamData;
        List<DocumentSnapshot> allMemberDocs = [participantDoc];

        if (isTeamBased) {
          final currentTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
          if (currentTeam != null && currentTeam.teamId != null) {
            final teamDoc = await transaction.get(dbRefs.competitionTeamRef(competitionId, stageId).doc(currentTeam.teamId!));
            if (teamDoc.exists) {
              teamData = CompetitionTeamModel.fromFirestore(teamDoc);

              // 🔹 BULLETPROOF FIX: Ambil juga semua profil anggotanya
              if (teamData.memberIds != null) {
                for (String mId in teamData.memberIds!) {
                  if (mId != participantId) {
                    // Hindari mengambil diri sendiri 2 kali
                    allMemberDocs.add(await transaction.get(dbRefs.competitionParticipantRef(competitionId).doc(mId)));
                  }
                }
              }
            }
          }
        }

        // ==========================================
        // FASE 2: VALIDASI
        // ==========================================
        final room = StageRoomModel.fromFirestore(roomDoc);

        if (room.registrationStatus == RoomRegistrationStatus.locked || room.registrationStatus == RoomRegistrationStatus.approved) {
          transactionError = AppHelper.translate('arena_entrance_closed');
          return;
        }
        if (room.status != RoomStatus.waiting) {
          transactionError = AppHelper.translate('arena_battle_started_or_finished');
          return;
        }

        final currentParticipants = room.participants ?? [];
        final capacityLimit = room.roomCapacity ?? (isTeamBased ? 2 : 10);

        if (currentParticipants.length >= capacityLimit) {
          transactionError = AppHelper.translate('arena_capacity_full');
          return;
        }

        String entityId = p.id ?? '';
        String entityName = p.name ?? 'Unknown Operative';
        String? entityAvatar = p.avatarUrl;
        String? entitySchool = p.schoolName;

        if (isTeamBased) {
          if (teamData == null) {
            transactionError = AppHelper.translate('no_squad_for_this_stage');
            return;
          }

          if (teamData.registrationStatus != TeamRegistrationStatus.approved) {
            transactionError = AppHelper.translate('squad_not_approved_yet');
            return;
          }

          entityId = teamData.id!;
          entityName = teamData.name ?? 'Unknown Squad';
          entityAvatar = null;
          entitySchool = teamData.name;
        }

        if (currentParticipants.any((cp) => cp.participantId == entityId)) {
          transactionError = isTeamBased ? AppHelper.translate('squad_already_in_arena') : AppHelper.translate('you_already_in_arena');
          return;
        }

        // ==========================================
        // FASE 3: WRITE PUSH UPDATE
        // ==========================================
        currentParticipants.add(
          RoomParticipantSnapshot(
            participantId: entityId,
            userId: isTeamBased ? null : p.userId,
            name: entityName,
            avatarUrl: entityAvatar,
            schoolName: entitySchool,
            score: 0.0,
            status: RoomParticipantStatus.ready,
          ),
        );

        final isFull = currentParticipants.length >= capacityLimit;

        transaction.update(roomRef, {
          'participants': currentParticipants.map((e) => e.toMap()).toList(),
          'registration_status': StageRoomModel.roomRegistrationStatusString(isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open),
        });

        // 🔹 BULLETPROOF FIX: Loop ke SELURUH dokumen anggota tim dan berikan data room ini!
        for (var mDoc in allMemberDocs) {
          if (!mDoc.exists) continue;

          final pMem = CompetitionParticipantModel.fromFirestore(mDoc);

          List<ParticipantRoomModel> updatedRooms = List.from(pMem.assignedRooms ?? []);
          final rIdx = updatedRooms.indexWhere((r) => r.stageId == stageId);
          final newRoomRef = ParticipantRoomModel(stageId: stageId, roomId: code, roomName: room.roomName, roomRegistrationCode: code);

          if (rIdx != -1)
            updatedRooms[rIdx] = newRoomRef;
          else
            updatedRooms.add(newRoomRef);

          List<ParticipantStageLogModel> updatedLogs = List.from(pMem.stageLogs ?? []);
          final lIdx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          if (lIdx != -1)
            updatedLogs[lIdx] = updatedLogs[lIdx].copyWith(status: ParticipantStageStatus.pending);
          else
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.pending));

          transaction.update(mDoc.reference, {
            'assigned_rooms': updatedRooms.map((e) => e.toMap()).toList(),
            'stage_logs': updatedLogs.map((e) => e.toMap()).toList(),
          });
        }
      });

      if (transactionError != null) {
        throw Exception(transactionError);
      }

      if (context.mounted) {
        context.pop();
        _showCustomDialog(context, AppHelper.translate('deployment_success'), AppHelper.translate('successfully_infiltrated_arena', args: [code]), isSuccess: true);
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
    final color = isSuccess ? const Color(0xFF10B981) : const Color(0xFFE56A63);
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
                    child: Text(AppHelper.translate("dismiss"), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
