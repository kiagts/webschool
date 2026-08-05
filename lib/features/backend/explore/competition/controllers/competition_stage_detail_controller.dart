import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart'; // 🔹 Import AppRoutes untuk pushScreen
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// 🔹 Import Player Screen (Pastikan path sesuai struktur Anda)
import 'package:skulhub/features/backend/explore/competition/views/competition_player_screen.dart';

class CompetitionStageDetailController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionStageDetailController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();
  final leaderboard = RxList<CompetitionParticipantModel>([]);

  final isLoading = true.obs;
  final isStarting = false.obs; // State loading saat klik tombol DEPLOY

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await Future.wait([
      fetchStageDetail(),
      fetchCurrentParticipant(),
      fetchLeaderboard(),
    ]);
    isLoading.value = false;
  }

  Future<void> fetchStageDetail() async {
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching stage detail: $e');
    }
  }

  Future<void> fetchCurrentParticipant() async {
    if (userId == null) return;
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
      }
    } catch (e) {
      debugPrint('Error fetching participant data: $e');
    }
  }

  Future<void> fetchLeaderboard() async {
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).orderBy('accumulative_score', descending: true).limit(50).get();

      leaderboard.value = snapshot.docs.map((doc) => CompetitionParticipantModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching leaderboard: $e');
    }
  }

  ParticipantStageLogModel? get userStageLog {
    if (currentParticipant.value == null || currentParticipant.value!.stageLogs == null) return null;
    return currentParticipant.value!.stageLogs!.firstWhereOrNull((log) => log.stageId == stageId);
  }

  // ===========================================================================
  // 🔹 VALIDASI & EKSEKUSI PERMAINAN
  // ===========================================================================
  Future<void> startExecution(BuildContext context) async {
    if (isStarting.value) return;

    final participant = currentParticipant.value;
    final currentStage = stage.value;

    // 1. VALIDASI DATA
    if (participant == null || currentStage == null || userId == null) {
      _showWarning(context, 'System Error', 'Cannot verify your operative status.');
      return;
    }

    if (participant.survivalStatus == 'eliminated') {
      _showWarning(context, 'Access Denied', 'You have been eliminated from this competition.');
      return;
    }

    final log = userStageLog;
    if (log != null && (log.status == 'passed' || log.status == 'failed' || log.status == 'submitted')) {
      _showWarning(context, 'Action Prohibited', 'You have already completed this mission sector.');
      return;
    }

    isStarting.value = true;

    try {
      // 2. CEK / BUAT SESI RESULT (CompetitionStageResultModel)
      final resultRef = FirebaseFirestore.instance.collection('competition_stage_results');
      final existingResultQuery = await resultRef.where('competitionId', isEqualTo: competitionId).where('stageId', isEqualTo: stageId).where('userId', isEqualTo: userId).limit(1).get();

      if (existingResultQuery.docs.isEmpty) {
        // Buat sesi baru jika belum ada
        final newResultDoc = resultRef.doc();

        // Kalkulasi waktu default jika tidak menggunakan total pertanyaan
        int calcTime = 120 * (currentStage.questionIds?.length ?? 10);

        await newResultDoc.set({
          'competitionId': competitionId,
          'stageId': stageId,
          'participantId': participant.id,
          'userId': userId,
          'startAt': FieldValue.serverTimestamp(),
          'totalTimeSeconds': calcTime,
          'remainingSeconds': calcTime,
          'status': 'playing', // Mengacu pada Enum Request
          'questionIds': currentStage.questionIds ?? [],
          'answers': [],
          'suspiciousAttempts': 0,
          'isPaused': false,
          'totalMark': 0.0,
          'isPassed': false,
        });
      } else {
        // Jika sudah ada (misal sempat terputus), kita update statusnya kembali
        await existingResultQuery.docs.first.reference.update({
          'status': 'playing',
          'isPaused': false,
        });
      }

      // 3. PUSH SCREEN SECARA AMAN (TANPA DEEP LINKING URL)
      if (context.mounted) {
        await AppRoutes.pushScreen(
          context: context,
          child: CompetitionPlayerScreen(
            competitionId: competitionId,
            stageId: stageId,
          ),
          type: TransitionType.slideFromBottom, // Efek transisi futuristik dari bawah
        );

        // Refresh data setelah kembali dari Player Screen
        await fetchCurrentParticipant();
      }
    } catch (e) {
      debugPrint('Start execution error: $e');
      if (context.mounted) {
        _showWarning(context, 'Deployment Failed', 'Unable to establish secure connection to the arena.');
      }
    } finally {
      isStarting.value = false;
    }
  }

  void _showWarning(BuildContext context, String title, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
              border: Border.all(color: const Color(0xFFE56A63).withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.error_warning_line, color: Color(0xFFE56A63), size: 40),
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
                      backgroundColor: const Color(0xFFE56A63),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => ctx.pop(),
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
