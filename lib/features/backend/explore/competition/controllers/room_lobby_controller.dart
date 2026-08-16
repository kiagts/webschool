import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class RoomLobbyController extends GetxController {
  final String competitionId;
  final String stageId;
  final String participantId;

  RoomLobbyController({required this.competitionId, required this.stageId, required this.participantId});

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;
  final joinCodeController = TextEditingController();

  String _generateRoomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(Random().nextInt(chars.length))));
  }

  Future<void> createRoom(BuildContext context) async {
    isLoading.value = true;
    try {
      final roomCode = _generateRoomCode();

      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      final stage = CompetitionStageModel.fromFirestore(stageDoc);

      final participantDoc = await dbRefs.competitionParticipantRef(competitionId).doc(participantId).get();
      final p = CompetitionParticipantModel.fromFirestore(participantDoc);

      final isTeamBased = stage.isTeamBased ?? false;
      String entityId = p.id ?? '';
      String entityName = p.name ?? 'Unknown Operative';
      String? entityAvatar = p.avatarUrl;
      String? entitySchool = p.schoolName;

      if (isTeamBased) {
        final currentTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
        if (currentTeam == null || currentTeam.teamId == null) {
          throw Exception('Anda belum memiliki regu/tim untuk tahapan ini.');
        }

        final teamDoc = await dbRefs.competitionTeamRef(competitionId, stageId).doc(currentTeam.teamId!).get();
        if (!teamDoc.exists) throw Exception('Data regu tidak ditemukan.');

        final teamData = CompetitionTeamModel.fromFirestore(teamDoc);

        entityId = teamData.id!;
        entityName = teamData.name ?? 'Unknown Squad';
        entityAvatar = null;
        entitySchool = teamData.name;
      }

      final capacityLimit = stage.roomCapacity ?? (isTeamBased ? 2 : 10);
      final isFull = 1 >= capacityLimit;

      // 🔹 MEMBUAT INSTANCE DARI MODEL SECARA LANGSUNG
      final newRoom = StageRoomModel(
        id: roomCode,
        competitionId: competitionId,
        stageId: stageId,
        roomName: 'Arena $roomCode',
        roomCapacity: capacityLimit,
        status: RoomStatus.waiting,
        registrationStatus: isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open,
        participants: [
          RoomParticipantSnapshot(
            participantId: entityId,
            userId: isTeamBased ? null : p.userId,
            name: entityName,
            avatarUrl: entityAvatar,
            schoolName: entitySchool,
            score: 0.0,
            status: RoomParticipantStatus.ready,
          ),
        ],
        createdAt: Timestamp.now(),
        startedAt: null,
      );

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomCode);
        final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);

        // 🔹 Menyimpan secara aman menggunakan toFirestore()
        transaction.set(roomRef, newRoom.toFirestore());

        List<ParticipantStageLogModel> updatedLogs = List.from(p.stageLogs ?? []);
        final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

        if (idx != -1) {
          updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: roomCode, status: ParticipantStageStatus.pending);
        } else {
          updatedLogs.add(ParticipantStageLogModel(stageId: stageId, roomId: roomCode, status: ParticipantStageStatus.pending));
        }

        transaction.update(participantRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
      });

      if (context.mounted) {
        context.pop();
        _showCustomDialog(context, 'ARENA CREATED', 'Kode Arena Anda: $roomCode. Silakan bagikan ke lawan Anda.', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal membuat arena: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> joinRoom(BuildContext context) async {
    final code = joinCodeController.text.trim().toUpperCase();
    if (code.isEmpty || code.length < 6) {
      _showCustomDialog(context, 'Invalid Code', 'Masukkan 6 digit kode arena yang valid.');
      return;
    }

    isLoading.value = true;
    try {
      final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(code);
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
      final stageDocRef = dbRefs.competitionStageRef(competitionId).doc(stageId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final stageDoc = await transaction.get(stageDocRef);
        final stage = CompetitionStageModel.fromFirestore(stageDoc);
        final isTeamBased = stage.isTeamBased ?? false;

        final roomDoc = await transaction.get(roomRef);

        if (!roomDoc.exists) {
          throw Exception('Arena dengan kode $code tidak ditemukan.');
        }

        final room = StageRoomModel.fromFirestore(roomDoc);

        if (room.registrationStatus == RoomRegistrationStatus.locked || room.registrationStatus == RoomRegistrationStatus.approved) {
          throw Exception('Pintu masuk Arena ini sudah ditutup (Locked).');
        }
        if (room.status != RoomStatus.waiting) {
          throw Exception('Pertempuran di Arena ini sudah dimulai atau telah selesai.');
        }

        final currentParticipants = room.participants ?? [];
        final capacityLimit = room.roomCapacity ?? (isTeamBased ? 2 : 10);

        if (currentParticipants.length >= capacityLimit) {
          throw Exception('Kapasitas Arena sudah penuh.');
        }

        final participantDoc = await transaction.get(participantRef);
        final p = CompetitionParticipantModel.fromFirestore(participantDoc);

        String entityId = p.id ?? '';
        String entityName = p.name ?? 'Unknown Operative';
        String? entityAvatar = p.avatarUrl;
        String? entitySchool = p.schoolName;

        if (isTeamBased) {
          final currentTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
          if (currentTeam == null || currentTeam.teamId == null) {
            throw Exception('Anda belum memiliki regu/tim untuk tahapan ini.');
          }

          final teamDoc = await transaction.get(dbRefs.competitionTeamRef(competitionId, stageId).doc(currentTeam.teamId!));
          if (!teamDoc.exists) throw Exception('Data regu tidak ditemukan.');

          final teamData = CompetitionTeamModel.fromFirestore(teamDoc);

          entityId = teamData.id!;
          entityName = teamData.name ?? 'Unknown Squad';
          entityAvatar = null;
          entitySchool = teamData.name;
        }

        if (currentParticipants.any((cp) => cp.participantId == entityId)) {
          throw Exception(isTeamBased ? 'Regu Anda sudah berada di dalam Arena ini.' : 'Anda sudah berada di dalam Arena ini.');
        }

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

        // 🔹 Menggunakan string enum converter bawaan model untuk keamanan type
        transaction.update(roomRef, {
          'participants': currentParticipants.map((e) => e.toMap()).toList(),
          'registration_status': StageRoomModel.roomRegistrationStatusString(isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open),
        });

        List<ParticipantStageLogModel> updatedLogs = List.from(p.stageLogs ?? []);
        final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

        if (idx != -1) {
          updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: code, status: ParticipantStageStatus.pending);
        } else {
          updatedLogs.add(ParticipantStageLogModel(stageId: stageId, roomId: code, status: ParticipantStageStatus.pending));
        }

        transaction.update(participantRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
      });

      if (context.mounted) {
        context.pop();
        _showCustomDialog(context, 'ARENA JOINED', 'Berhasil menyusup ke Arena $code.', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) {
        _showCustomDialog(context, 'Access Denied', e.toString().replaceAll('Exception: ', ''));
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
}
