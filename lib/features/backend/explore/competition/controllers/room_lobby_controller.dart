import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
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

      // Ambil kapasitas maksimal dari konfigurasi stage
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      final stage = CompetitionStageModel.fromFirestore(stageDoc);

      final participantDoc = await dbRefs.competitionParticipantRef(competitionId).doc(participantId).get();
      final p = CompetitionParticipantModel.fromFirestore(participantDoc);

      // Buat instance room baru
      final newRoom = StageRoomModel(
        id: roomCode,
        competitionId: competitionId,
        stageId: stageId,
        roomName: 'Arena $roomCode',
        roomCapacity: stage.roomCapacity ?? 10,
        status: RoomStatus.waiting,
        participants: [
          RoomParticipantSnapshot(
            participantId: p.id,
            userId: p.userId,
            name: p.name,
            avatarUrl: p.avatarUrl,
            schoolName: p.schoolName,
            score: 0.0,
            status: RoomParticipantStatus.ready,
          ),
        ],
        createdAt: Timestamp.now(),
      );

      // Simpan room ke Firestore
      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomCode).set(newRoom.toFirestore());

      // Tandai participant sedang berada di room ini (untuk referensi deployment)
      await dbRefs.competitionParticipantRef(competitionId).doc(participantId).update({
        'current_room_id': roomCode,
      });

      if (context.mounted) {
        context.pop();
        _showCustomDialog(context, 'ARENA CREATED', 'Kode Arena Anda: $roomCode. Silakan bagikan ke lawan Anda.', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal membuat arena: $e');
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

      // 🔹 Menggunakan Transaction agar kapasitas room terkunci aman
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final roomDoc = await transaction.get(roomRef);

        if (!roomDoc.exists) {
          throw Exception('Arena dengan kode $code tidak ditemukan.');
        }

        final room = StageRoomModel.fromFirestore(roomDoc);
        if (room.status != RoomStatus.waiting) {
          throw Exception('Pertempuran di Arena ini sudah dimulai atau telah selesai.');
        }

        final currentParticipants = room.participants ?? [];
        if (currentParticipants.length >= (room.roomCapacity ?? 10)) {
          throw Exception('Kapasitas Arena sudah penuh.');
        }

        if (currentParticipants.any((p) => p.participantId == participantId)) {
          throw Exception('Anda sudah berada di dalam Arena ini.');
        }

        final participantDoc = await transaction.get(dbRefs.competitionParticipantRef(competitionId).doc(participantId));
        final p = CompetitionParticipantModel.fromFirestore(participantDoc);

        currentParticipants.add(
          RoomParticipantSnapshot(
            participantId: p.id,
            userId: p.userId,
            name: p.name,
            avatarUrl: p.avatarUrl,
            schoolName: p.schoolName,
            score: 0.0,
            status: RoomParticipantStatus.ready,
          ),
        );

        final isFull = currentParticipants.length >= (room.roomCapacity ?? 10);

        transaction.update(roomRef, {
          'participants': currentParticipants.map((e) => e.toMap()).toList(),
          'status': isFull ? StageRoomModel.roomStatusString(RoomStatus.playing) : StageRoomModel.roomStatusString(RoomStatus.waiting),
          'started_at': isFull ? FieldValue.serverTimestamp() : null,
        });

        transaction.update(dbRefs.competitionParticipantRef(competitionId).doc(participantId), {
          'current_room_id': code,
        });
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
