import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class TeamLobbyController extends GetxController {
  final String competitionId;
  final String participantId;

  TeamLobbyController({required this.competitionId, required this.participantId});

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  final joinCodeController = TextEditingController();

  String _generateTeamCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return String.fromCharCodes(
      Iterable.generate(
        6,
        (_) => chars.codeUnitAt(Random().nextInt(chars.length)),
      ),
    );
  }

  Future<void> createTeam(BuildContext context) async {
    isLoading.value = true;
    try {
      final teamCode = _generateTeamCode();

      await dbRefs.competitionParticipantRef(competitionId).doc(participantId).update({
        'school_id': teamCode,
        'school_name': 'Squad $teamCode',
      });

      if (context.mounted) {
        context.pop(); // Tutup bottom sheet dengan GoRouter
        _showCustomDialog(context, 'SQUAD CREATED', 'Kode Tim Anda: $teamCode', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal membuat tim: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> joinTeam(BuildContext context) async {
    final code = joinCodeController.text.trim().toUpperCase();
    if (code.isEmpty || code.length < 6) {
      _showCustomDialog(context, 'Invalid Code', 'Masukkan 6 digit kode tim yang valid.');
      return;
    }

    isLoading.value = true;
    try {
      final teamSnapshot = await dbRefs.competitionParticipantRef(competitionId).where('school_id', isEqualTo: code).limit(1).get();

      if (teamSnapshot.docs.isEmpty) {
        if (context.mounted) _showCustomDialog(context, 'Target Not Found', 'Tim dengan kode $code tidak ditemukan.');
        return;
      }

      // 🔹 PARSING KE DALAM MODEL AGAR STRONGLY-TYPED & AMAN
      final teamParticipant = CompetitionParticipantModel.fromFirestore(teamSnapshot.docs.first);
      final teamName = teamParticipant.schoolName ?? 'Unknown Squad';

      await dbRefs.competitionParticipantRef(competitionId).doc(participantId).update({
        'school_id': code,
        'school_name': teamName,
      });

      if (context.mounted) {
        context.pop(); // Tutup bottom sheet dengan GoRouter
        _showCustomDialog(context, 'SQUAD JOINED', 'Berhasil bergabung dengan $teamName', isSuccess: true);
      }
    } catch (e) {
      if (context.mounted) _showCustomDialog(context, 'System Error', 'Gagal bergabung: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 Custom Dialog Diadaptasi dari CompetitionStageDetailController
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
                    onPressed: () => Navigator.pop(ctx), // Standar penutupan dialog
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
