import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

// 🔹 Sub-Model untuk Data Individu Anggota Regu
class StreamRacerMember {
  final String id;
  final String name;
  final String avatarUrl;
  final double progress;
  final double score;
  final int timeSpentSeconds;
  final int answeredCount;
  final int totalCount;
  final int warningCount;

  StreamRacerMember({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.progress,
    required this.score,
    required this.timeSpentSeconds,
    required this.answeredCount,
    required this.totalCount,
    required this.warningCount,
  });
}

// 🔹 Model Data untuk Pembalap (Bisa Regu atau Individu)
class StreamRacer {
  final String id;
  final String name;
  final double progress;
  final double previousProgress;
  final double score;
  final String avatarUrl;
  final StageResultStatus status;
  final int timeSpentSeconds;
  final int answeredCount;
  final int totalCount;
  final int warningCount;

  final int rank;
  final int previousRank;

  final List<StreamRacerMember>? members;

  StreamRacer({
    required this.id,
    required this.name,
    required this.progress,
    required this.previousProgress,
    required this.score,
    required this.avatarUrl,
    required this.status,
    required this.timeSpentSeconds,
    required this.answeredCount,
    required this.totalCount,
    required this.warningCount,
    required this.rank,
    required this.previousRank,
    this.members,
  });

  StreamRacer copyWithRank({required int newRank, required int newPrevRank}) {
    return StreamRacer(
      id: id,
      name: name,
      progress: progress,
      previousProgress: previousProgress,
      score: score,
      avatarUrl: avatarUrl,
      status: status,
      timeSpentSeconds: timeSpentSeconds,
      answeredCount: answeredCount,
      totalCount: totalCount,
      warningCount: warningCount,
      rank: newRank,
      previousRank: newPrevRank,
      members: members,
    );
  }
}

class ArenaGroup {
  final String roomId;
  final String roomName;
  final List<StreamRacer> racers;

  ArenaGroup({required this.roomId, required this.roomName, required this.racers});
}

class CompetitionStageStreamController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionStageStreamController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = true.obs;
  final isSharing = false.obs;

  final stage = Rxn<CompetitionStageModel>();
  final competition = Rxn<PublicCompetitionModel>();
  final teams = <String, CompetitionTeamModel>{}.obs;
  final participants = <String, CompetitionParticipantModel>{}.obs;
  final liveResults = <String, CompetitionStageResultModel>{}.obs;

  final RxList<ArenaGroup> arenaGroups = <ArenaGroup>[].obs;

  final Map<String, double> _progressHistory = {};
  final Map<String, int> _rankHistory = {};

  final viewMode = 'individual'.obs;
  StreamSubscription? _resultSubscription;

  @override
  void onInit() {
    super.onInit();
    _initializeStream();
  }

  @override
  void onClose() {
    _resultSubscription?.cancel();
    super.onClose();
  }

  int _getStageTotalQuestions(CompetitionStageModel? stageData) {
    if (stageData == null) return 1;

    int numQ = stageData.numberOfQuestion ?? 0;
    int qLen = stageData.questionIds?.length ?? 0;

    int total = 1;
    if (numQ == 0) {
      total = qLen;
    } else if (qLen > 0) {
      if (qLen > numQ) {
        total = numQ;
      } else if (qLen < numQ) {
        total = qLen;
      } else {
        total = numQ;
      }
    } else {
      total = numQ;
    }

    return total > 0 ? total : 1;
  }

  Future<void> _initializeStream() async {
    try {
      final compDoc = await dbRefs.publicCompetitionRef.doc(competitionId).get();
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();

      if (compDoc.exists) {
        competition.value = PublicCompetitionModel.fromFirestore(compDoc);
      }

      if (stageDoc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(stageDoc);

        if (stage.value?.isMultiplayer == true) {
          viewMode.value = 'room';
        } else if (stage.value?.isTeamBased == true) {
          viewMode.value = 'team';
        }

        if (stage.value?.isTeamBased == true) {
          final teamSnap = await dbRefs.competitionTeamRef(competitionId, stageId).get();
          for (var doc in teamSnap.docs) {
            teams[doc.id] = CompetitionTeamModel.fromFirestore(doc);
          }
        }
      }

      await _fetchParticipants();

      _resultSubscription = dbRefs.competitionStageResultRef(competitionId, stageId).snapshots().listen((snapshot) {
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            liveResults.remove(change.doc.id);
          } else {
            final result = CompetitionStageResultModel.fromFirestore(change.doc);
            liveResults[result.userId] = result;
          }
        }
        _calculateArenaGroups();
      });
    } catch (e) {
      debugPrint('Error streaming data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 FILTER PESERTA MENYERUPAI MONITORING CONTROLLER 🔹
  Future<void> _fetchParticipants() async {
    final partSnap = await dbRefs.competitionParticipantRef(competitionId).get();
    final newParticipants = <String, CompetitionParticipantModel>{};

    final currentStage = stage.value;
    final bool requirePrev = currentStage?.requirePreviousStage ?? false;
    final String? prevStageId = currentStage?.prerequisiteStageId;

    for (var doc in partSnap.docs) {
      final p = CompetitionParticipantModel.fromFirestore(doc);

      // 🔥 KUNCI UTAMA: Cek apakah stage ini mensyaratkan kelulusan stage sebelumnya.
      // Jika syaratnya adalah lulus stage sebelumnya dan user tidak lulus, maka abaikan.
      if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
        final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
        if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) continue;
      }

      if (p.userId != null) {
        newParticipants[p.userId!] = p;
      }
    }
    participants.value = newParticipants;
    _calculateArenaGroups();
  }

  void _calculateArenaGroups() {
    final s = stage.value;
    if (s == null) return;

    final bool isTeam = s.isTeamBased == true;
    final bool isMulti = s.isMultiplayer == true;

    final TeamScoringMethod scoringMethod = s.teamScoringMethod ?? TeamScoringMethod.average;
    final finalTotalQ = _getStageTotalQuestions(s);

    Map<String, String> roomNames = {};
    Map<String, List<CompetitionParticipantModel>> roomParticipants = {};

    for (var p in participants.values) {
      // ⚠️ Note: Kita tidak lagi memfilter SurvivalStatus.eliminated di sini,
      // karena yang berhak masuk `participants.values` adalah mereka yang memang
      // benar-benar "lolos" hingga masuk ke stage ini (berdasarkan _fetchParticipants).

      String rId = 'GLOBAL';
      String rName = AppHelper.translate("global_operations");

      if (isMulti) {
        final assignedRoom = p.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
        if (assignedRoom != null && assignedRoom.roomId != null) {
          rId = assignedRoom.roomId!;
          rName = assignedRoom.roomName ?? AppHelper.translate('arena_prefix', args: [rId.substring(0, 4).toUpperCase()]);
        } else {
          rId = 'UNASSIGNED';
          rName = AppHelper.translate('unassigned_operatives');
        }
      }

      roomNames[rId] = rName;
      roomParticipants.putIfAbsent(rId, () => []).add(p);
    }

    List<ArenaGroup> newArenaGroups = [];

    roomParticipants.forEach((roomId, parts) {
      List<StreamRacer> roomRacers = [];

      if (isTeam) {
        Map<String, List<CompetitionParticipantModel>> teamMap = {};
        for (var p in parts) {
          String teamId = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId)?.teamId ?? 'unassigned';
          if (teamId != 'unassigned') teamMap.putIfAbsent(teamId, () => []).add(p);
        }

        teamMap.forEach((teamId, members) {
          double totalProgress = 0, totalScore = 0;
          int totalTime = 0, totalAnswered = 0, totalWarnings = 0;
          StageResultStatus derivedStatus = StageResultStatus.pending;
          bool allCompleted = true;

          List<StreamRacerMember> squadMembers = [];

          for (var m in members) {
            final r = liveResults[m.userId];
            int answered = r?.answers.length ?? 0;
            int warnings = r?.violationLogs.length ?? 0;
            double pProg = (answered / finalTotalQ).clamp(0.0, 1.0);
            int pTime = (r != null) ? (r.totalTimeSeconds - r.remainingSeconds) : 0;
            double pScore = r?.totalMark ?? 0.0;

            squadMembers.add(
              StreamRacerMember(
                id: m.userId!,
                name: m.name ?? AppHelper.translate('anonymous'),
                avatarUrl: m.avatarUrl ?? '',
                progress: pProg,
                score: pScore,
                timeSpentSeconds: pTime,
                answeredCount: answered,
                totalCount: finalTotalQ,
                warningCount: warnings,
              ),
            );

            totalProgress += pProg;
            totalScore += pScore;
            totalTime += pTime;
            totalAnswered += answered;
            totalWarnings += warnings;

            if (r != null && r.status == StageResultStatus.playing) derivedStatus = StageResultStatus.playing;
            if (r?.status != StageResultStatus.submitted && r?.status != StageResultStatus.auto_submitted) allCompleted = false;
          }

          if (allCompleted && members.isNotEmpty) derivedStatus = StageResultStatus.submitted;

          squadMembers.sort((a, b) {
            int scoreComp = b.score.compareTo(a.score);
            if (scoreComp != 0) return scoreComp;
            return a.timeSpentSeconds.compareTo(b.timeSpentSeconds);
          });

          final count = members.isNotEmpty ? members.length : 1;

          double finalScore = 0.0;
          if (members.isNotEmpty) {
            if (scoringMethod == TeamScoringMethod.sum) {
              finalScore = totalScore;
            } else if (scoringMethod == TeamScoringMethod.highest) {
              finalScore = members.map((m) => liveResults[m.userId]?.totalMark ?? 0.0).reduce((a, b) => a > b ? a : b);
            } else {
              finalScore = totalScore / count;
            }
          }

          roomRacers.add(
            StreamRacer(
              id: teamId,
              name: teams[teamId]?.name ?? AppHelper.translate('unknown_squad'),
              progress: totalProgress / count,
              previousProgress: _progressHistory[teamId] ?? (totalProgress / count),
              score: finalScore,
              avatarUrl: '',
              status: derivedStatus,
              timeSpentSeconds: totalTime ~/ count,
              answeredCount: totalAnswered,
              totalCount: finalTotalQ,
              warningCount: totalWarnings,
              rank: 0,
              previousRank: 0,
              members: squadMembers,
            ),
          );
          _progressHistory[teamId] = totalProgress / count;
        });
      } else {
        for (var p in parts) {
          final r = liveResults[p.userId];
          int answered = r?.answers.length ?? 0;
          double prog = (answered / finalTotalQ).clamp(0.0, 1.0);
          int warnings = r?.violationLogs.length ?? 0;

          roomRacers.add(
            StreamRacer(
              id: p.userId!,
              name: p.name ?? AppHelper.translate('anonymous'),
              progress: prog,
              previousProgress: _progressHistory[p.userId!] ?? prog,
              score: r?.totalMark ?? 0.0,
              avatarUrl: p.avatarUrl ?? '',
              status: r?.status ?? StageResultStatus.pending,
              timeSpentSeconds: r != null ? (r.totalTimeSeconds - r.remainingSeconds) : 0,
              answeredCount: answered,
              totalCount: finalTotalQ,
              warningCount: warnings,
              rank: 0,
              previousRank: 0,
            ),
          );
          _progressHistory[p.userId!] = prog;
        }
      }

      roomRacers.sort((a, b) {
        int weight(StageResultStatus st) {
          if (st == StageResultStatus.submitted || st == StageResultStatus.auto_submitted) return 3;
          if (st == StageResultStatus.playing) return 2;
          return 1;
        }

        int wA = weight(a.status);
        int wB = weight(b.status);

        if (wA != wB) return wB.compareTo(wA);

        if (wA == 2) {
          int ansComp = b.answeredCount.compareTo(a.answeredCount);
          if (ansComp != 0) return ansComp;
        }

        int scoreComp = b.score.compareTo(a.score);
        if (scoreComp != 0) return scoreComp;

        int timeComp = a.timeSpentSeconds.compareTo(b.timeSpentSeconds);
        if (timeComp != 0) return timeComp;

        return b.progress.compareTo(a.progress);
      });

      for (int i = 0; i < roomRacers.length; i++) {
        final int currentRank = i + 1;
        final int prevRank = _rankHistory[roomRacers[i].id] ?? currentRank;
        roomRacers[i] = roomRacers[i].copyWithRank(newRank: currentRank, newPrevRank: prevRank);
        _rankHistory[roomRacers[i].id] = currentRank;
      }

      newArenaGroups.add(ArenaGroup(roomId: roomId, roomName: roomNames[roomId]!, racers: roomRacers));
    });

    newArenaGroups.sort((a, b) => a.roomName.compareTo(b.roomName));
    arenaGroups.value = newArenaGroups;
  }

  int get totalActiveRacers {
    return arenaGroups.fold(0, (sum, group) => sum + group.racers.length);
  }

  Future<XFile?> _downloadImageAsXFile(String? imageUrl, String? fileName) async {
    if (imageUrl == null || imageUrl.trim().isEmpty) return null;
    try {
      final uri = Uri.parse(imageUrl);
      final ByteData byteData = await NetworkAssetBundle(uri).load(imageUrl).timeout(const Duration(seconds: 8));
      final Uint8List bytes = byteData.buffer.asUint8List();
      if (bytes.isEmpty) return null;

      final lowerUrl = imageUrl.toLowerCase();
      final isPng = lowerUrl.contains('.png');
      final isWebp = lowerUrl.contains('.webp');
      final mimeType = isPng
          ? 'image/png'
          : isWebp
          ? 'image/webp'
          : 'image/jpeg';
      final ext = isPng
          ? 'png'
          : isWebp
          ? 'webp'
          : 'jpg';

      final sanitizedName = (fileName ?? 'live_stream').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').toLowerCase();

      return XFile.fromData(bytes, name: '$sanitizedName.$ext', mimeType: mimeType);
    } catch (e) {
      debugPrint('Gagal mengunduh gambar stream untuk share: $e');
      return null;
    }
  }

  Future<void> shareStream(BuildContext context) async {
    final currentStage = stage.value;
    if (currentStage == null || isSharing.value) return;

    final box = context.findRenderObject() as RenderBox?;
    final Rect? shareOrigin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

    isSharing.value = true;

    try {
      final comp = competition.value;
      final stageOrderNum = currentStage.stageOrder ?? 1;
      final stageOrderStr = 'STAGE ${stageOrderNum.toString().padLeft(2, '0')}';
      final stageTitle = currentStage.title ?? 'Mission Stage';
      final compTitle = (comp?.title != null && comp!.title!.trim().isNotEmpty) ? comp.title!.trim() : null;
      final organizer = (comp?.organizer != null && comp!.organizer!.trim().isNotEmpty) ? comp.organizer!.trim() : null;

      final fullSubject = compTitle != null ? '🔴 LIVE STREAM: $stageTitle -$compTitle' : '🔴 LIVE STREAM: $stageOrderStr:$stageTitle';
      final url = '${AppHelper.getFullDomainSchema()}/competition-stage-stream?compId=$competitionId&stageId=$stageId';

      final bool isTeam = currentStage.isTeamBased == true;
      final bool isMulti = currentStage.isMultiplayer == true;
      final modeText = isTeam ? 'Squad Battle (Regu)' : 'Solo Operative (Individu)';
      final protocolText = isMulti ? 'Live Arena Matchmaking (${arenaGroups.length} Arena Terbuka)' : 'Standard Stream Grid';
      final activeCount = totalActiveRacers;

      StreamRacer? topRacer;
      if (arenaGroups.isNotEmpty) {
        for (var group in arenaGroups) {
          for (var r in group.racers) {
            if (r.rank == 1) {
              topRacer = r;
              break;
            }
          }
          if (topRacer != null) break;
        }
      }

      final buffer = StringBuffer();
      buffer.writeln('📡 *LIVE BROADCAST: ${stageTitle.toUpperCase()}*');
      if (compTitle != null) {
        buffer.writeln('🏆 Kompetisi: *$compTitle*');
      }
      if (organizer != null) {
        buffer.writeln('🏢 Penyelenggara: $organizer');
      }
      buffer.writeln('');

      buffer.writeln('⚡ *STATUS TELEMETRI LANGSUNG:*');
      buffer.writeln('• *Mode Pertempuran:* $modeText');
      buffer.writeln('• *Protokol Grid:* $protocolText');
      buffer.writeln('• *Kombatan Aktif:* $activeCount${isTeam ? "Regu" : "Peserta"}');

      if (topRacer != null) {
        buffer.writeln('• *Peringkat #01 Saat Ini:* ${topRacer.name} (${topRacer.score.toStringAsFixed(1)} Poin • ${(topRacer.progress * 100).toStringAsFixed(0)}% Selesai)');
      }

      if (currentStage.description != null && currentStage.description!.trim().isNotEmpty) {
        final cleanDesc = currentStage.description!.trim();
        final shortDesc = cleanDesc.length > 200 ? '${cleanDesc.substring(0, 200)}...' : cleanDesc;
        buffer.writeln('\n🎯 *Objektif Misi:*');
        buffer.writeln(shortDesc);
      }

      buffer.writeln('\n🔥 *Saksikan pergerakan leaderboard dan skor secara real-time di:*');
      buffer.write(url);

      final shareText = buffer.toString();

      final imageUrlToDownload = (currentStage.imageUrl != null && currentStage.imageUrl!.trim().isNotEmpty) ? currentStage.imageUrl : comp?.bannerImage;

      final XFile? stageImageFile = await _downloadImageAsXFile(
        imageUrlToDownload,
        'stream_${stageOrderNum}_$stageId',
      );

      if (stageImageFile != null) {
        try {
          await SharePlus.instance.share(
            ShareParams(
              title: fullSubject,
              subject: fullSubject,
              text: shareText,
              files: [stageImageFile],
              fileNameOverrides: [stageImageFile.name],
              sharePositionOrigin: shareOrigin,
            ),
          );
          return;
        } catch (e) {
          debugPrint('Share stream dengan gambar gagal, beralih ke teks saja: $e');
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          title: fullSubject,
          subject: fullSubject,
          text: shareText,
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (e) {
      debugPrint('Error saat membagikan stream kompetisi: $e');
    } finally {
      isSharing.value = false;
    }
  }
}
