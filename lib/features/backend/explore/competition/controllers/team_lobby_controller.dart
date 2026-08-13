import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class TeamLobbyController extends GetxController {
  final String competitionId;
  final String stageId;
  final String participantId;

  TeamLobbyController({
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  // Controller untuk input
  final joinCodeController = TextEditingController();
  final teamNameController = TextEditingController(); // Ditambahkan untuk nama regu kustom

  String _generateTeamCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(Random().nextInt(chars.length))),
    );
  }

  // 🔹 BUAT TIM BARU DENGAN NAMA KUSTOM
  Future<void> createTeam(BuildContext context) async {
    final inputName = teamNameController.text.trim();
    if (inputName.isEmpty) {
      _showCustomDialog(context, 'Invalid Name', 'Nama regu tidak boleh kosong. Silakan masukkan nama regu.');
      return;
    }

    isLoading.value = true;
    try {
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
      final stageDocRef = dbRefs.competitionStageRef(competitionId).doc(stageId);

      final snaps = await Future.wait([
        participantDocRef.get(),
        stageDocRef.get(),
      ]);

      final partSnap = snaps[0];
      final stageSnap = snaps[1];

      if (!partSnap.exists) throw Exception('Profil peserta tidak ditemukan.');
      final participant = CompetitionParticipantModel.fromFirestore(partSnap);

      // SECURITY 1: Cek apakah user sudah punya tim di stage ini
      final hasTeamInStage = participant.assignedTeams?.any((t) => t.stageId == stageId) ?? false;
      if (hasTeamInStage) {
        if (context.mounted) _showCustomDialog(context, 'Access Denied', 'Anda sudah bergabung dalam regu untuk stage ini.');
        return;
      }

      // SECURITY 2: Ambil kapasitas maksimal dari referensi Stage
      int maxMembers = 5;
      if (stageSnap.exists) {
        final stageData = stageSnap.data() as Map<String, dynamic>;
        maxMembers = stageData['team_size'] as int? ?? 5;
      }

      final teamCode = _generateTeamCode();
      final newTeamDocRef = dbRefs.competitionTeamRef(competitionId, stageId).doc();
      final teamName = inputName; // Menggunakan nama dari input user

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.set(newTeamDocRef, {
          'stage_id': stageId,
          'team_code': teamCode,
          'name': teamName,
          'leader_id': participantId,
          'member_ids': [participantId],
          'max_members': maxMembers,
          'accumulative_score': 0.0,
          'created_at': FieldValue.serverTimestamp(),
        });

        List<ParticipantTeamModel> updatedTeams = List.from(participant.assignedTeams ?? []);
        updatedTeams.add(ParticipantTeamModel(stageId: stageId, teamId: newTeamDocRef.id, teamName: teamName));

        transaction.update(participantDocRef, {
          'assigned_teams': updatedTeams.map((e) => e.toMap()).toList(),
        });
      });

      if (context.mounted) {
        Navigator.pop(context);
        _showCustomDialog(context, 'SQUAD CREATED', 'Regu "$teamName" berhasil dibentuk.\nKode Regu: $teamCode', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal membuat tim: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 BERGABUNG KE TIM (Tetap sama)
  Future<void> joinTeam(BuildContext context) async {
    final code = joinCodeController.text.trim().toUpperCase();
    if (code.isEmpty || code.length < 6) {
      _showCustomDialog(context, 'Invalid Code', 'Masukkan 6 digit kode regu yang valid.');
      return;
    }

    isLoading.value = true;
    try {
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
      final partSnap = await participantDocRef.get();
      if (!partSnap.exists) throw Exception('Profil peserta tidak ditemukan.');
      final participant = CompetitionParticipantModel.fromFirestore(partSnap);

      final hasTeamInStage = participant.assignedTeams?.any((t) => t.stageId == stageId) ?? false;
      if (hasTeamInStage) {
        if (context.mounted) _showCustomDialog(context, 'Access Denied', 'Anda sudah bergabung dalam regu untuk stage ini.');
        return;
      }

      final teamQuery = await dbRefs.competitionTeamRef(competitionId, stageId).where('team_code', isEqualTo: code).limit(1).get();

      if (teamQuery.docs.isEmpty) {
        if (context.mounted) _showCustomDialog(context, 'Not Found', 'Regu tidak ditemukan.');
        return;
      }

      final teamDoc = teamQuery.docs.first;
      final teamData = teamDoc.data() as Map<String, dynamic>;
      final members = List<String>.from(teamData['member_ids'] ?? []);
      final maxMembers = (teamData['max_members'] as num?)?.toInt() ?? 5;

      if (members.length >= maxMembers) {
        if (context.mounted) _showCustomDialog(context, 'Squad Full', 'Regu ini telah mencapai kapasitas maksimum ($maxMembers anggota).');
        return;
      }

      final teamName = teamData['name'] as String? ?? 'Squad $code';

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(teamDoc.reference, {
          'member_ids': FieldValue.arrayUnion([participantId]),
        });

        List<ParticipantTeamModel> updatedTeams = List.from(participant.assignedTeams ?? []);
        updatedTeams.add(ParticipantTeamModel(stageId: stageId, teamId: teamDoc.id, teamName: teamName));

        transaction.update(participantDocRef, {
          'assigned_teams': updatedTeams.map((e) => e.toMap()).toList(),
        });
      });

      if (context.mounted) {
        Navigator.pop(context);
        _showCustomDialog(context, 'SQUAD JOINED', 'Berhasil bergabung dengan regu $teamName.', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal bergabung: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }

  void _showCustomDialog(BuildContext context, String title, String message, {bool isSuccess = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isSuccess ? const Color(0xFFE56A63) : const Color(0xFF1E1E1E);
    final icon = isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill;

    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF18181B) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: isSuccess ? color.withOpacity(0.15) : Colors.black.withOpacity(0.05),
                  blurRadius: 40,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 36),
                ),
                const SizedBox(height: 24),
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.5, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Dismiss', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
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
