import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class StageLeaderboardController extends GetxController {
  final String competitionId;
  final String stageId;

  StageLeaderboardController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final allStageParticipants = RxList<CompetitionParticipantModel>([]);
  final leaderboard = RxList<CompetitionParticipantModel>([]);
  final isLoading = true.obs;

  @override
  void onInit() {
    super.onInit();
    fetchLeaderboard();
  }

  Future<void> fetchLeaderboard() async {
    isLoading.value = true;
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (stageDoc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(stageDoc);
      }

      final isTeamBased = stage.value?.isTeamBased ?? false;
      final scoringMethod = stage.value?.teamScoringMethod ?? TeamScoringMethod.average;

      final participantsSnap = await dbRefs.competitionParticipantRef(competitionId).get();
      List<CompetitionParticipantModel> allParticipants = participantsSnap.docs.map((doc) => CompetitionParticipantModel.fromFirestore(doc)).toList();
      allStageParticipants.value = allParticipants;

      if (isTeamBased) {
        final teamSnap = await dbRefs.competitionTeamRef(competitionId, stageId).get();
        List<CompetitionParticipantModel> mappedTeams = [];

        for (var doc in teamSnap.docs) {
          final team = CompetitionTeamModel.fromFirestore(doc);
          final teamId = doc.id;
          final teamName = team.name ?? 'Unknown Squad';

          List<double> memberScores = [];
          int totalTeamTime = 0;

          for (var p in allParticipants) {
            final pTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
            if (pTeam != null && pTeam.teamId == teamId) {
              final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);
              memberScores.add(log?.score ?? 0.0);
              totalTeamTime += log?.completionTimeSeconds ?? 0;
            }
          }

          double finalTeamScore = 0.0;
          if (memberScores.isNotEmpty) {
            if (scoringMethod == TeamScoringMethod.highest) {
              finalTeamScore = memberScores.reduce((a, b) => a > b ? a : b);
            } else if (scoringMethod == TeamScoringMethod.sum) {
              finalTeamScore = memberScores.fold(0.0, (a, b) => a + b);
            } else {
              finalTeamScore = memberScores.fold(0.0, (a, b) => a + b) / memberScores.length;
            }
          } else {
            finalTeamScore = team.accumulativeScore ?? 0.0;
          }

          mappedTeams.add(
            CompetitionParticipantModel(
              id: teamId,
              name: teamName,
              schoolName: teamName,
              accumulativeScore: finalTeamScore,
              stageLogs: [ParticipantStageLogModel(stageId: stageId, completionTimeSeconds: totalTeamTime)],
            ),
          );
        }

        mappedTeams.sort((a, b) {
          int scoreComp = (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0);
          if (scoreComp != 0) return scoreComp;

          int timeA = a.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId)?.completionTimeSeconds ?? 0;
          int timeB = b.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId)?.completionTimeSeconds ?? 0;
          return timeA.compareTo(timeB);
        });

        leaderboard.value = mappedTeams.take(50).toList();
      } else {
        List<CompetitionParticipantModel> validSoloParticipants = [];
        for (var p in allParticipants) {
          final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
          if (stageLog != null) {
            validSoloParticipants.add(p.copyWith(accumulativeScore: stageLog.score ?? 0.0));
          }
        }

        validSoloParticipants.sort((a, b) {
          int scoreComp = (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0);
          if (scoreComp != 0) return scoreComp;

          int timeA = a.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId)?.completionTimeSeconds ?? 0;
          int timeB = b.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId)?.completionTimeSeconds ?? 0;
          return timeA.compareTo(timeB);
        });

        leaderboard.value = validSoloParticipants.take(50).toList();
      }
    } catch (e) {
      debugPrint('Error fetching leaderboard: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void refreshLeaderboard() {
    fetchLeaderboard();
  }
}
