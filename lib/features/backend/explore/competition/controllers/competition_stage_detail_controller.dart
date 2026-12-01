import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/face_recognition/views/face_verification_view.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_player_screen.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

enum StageAccessStatus {
  notLoggedIn,
  notRegistered,
  adminSpectator,
  globallyEliminated,
  stagePendingAdmin,
  stageFinishedAdmin,
  prerequisiteLocked,
  stageCompleted,
  stageInProgress,
  stageReady,
  missingSquad,
  squadPendingApproval,
  missingArena,
  arenaPendingApproval,
  timeNotStarted,
  timeExpired,
  eligibleToDeploy,
}

class CompetitionStageDetailController extends GetxController with WidgetsBindingObserver {
  final String competitionId;
  final String stageId;

  CompetitionStageDetailController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();

  final competition = Rxn<PublicCompetitionModel>();
  StreamSubscription? _competitionSub;

  bool get isCurrentUserAdmin {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) return false;
    return competition.value?.isUserAdmin(currentUserId) ?? false;
  }

  final currentStageResult = Rxn<CompetitionStageResultModel>();

  final fullCurrentTeam = Rxn<CompetitionTeamModel>();
  final fullCurrentRoom = Rxn<StageRoomModel>();

  final allStageParticipants = RxList<CompetitionParticipantModel>([]);
  final myTeamMembers = RxList<CompetitionParticipantModel>([]);
  final myRoomOpponents = RxList<CompetitionParticipantModel>([]);
  final myCurrentScore = 0.0.obs;

  final isLoading = true.obs;
  final isStarting = false.obs;
  final isSyncing = false.obs;
  final isSharing = false.obs;

  final currentTime = Rxn<DateTime>();
  Timer? _clockTimer;

  final syncingParticipants = <String, CompetitionParticipantModel>{}.obs;
  final List<StreamSubscription> _syncSubscriptions = [];

  StreamSubscription? _stageSub;
  StreamSubscription? _participantSub;
  StreamSubscription? _teamStatusSub;
  StreamSubscription? _roomStatusSub;
  StreamSubscription? _combatantsSub;
  StreamSubscription? _resultSub;

  String? _activeListenedTeamId;
  String? _activeListenedRoomId;
  bool _isResolvingRoom = false;
  bool _isNavigatingToExam = false;

  String currentDeviceId = '';
  String currentDeviceInfo = '';
  String? _verifiedFaceProofUrl;

  ParticipantTeamModel? get currentStageTeam {
    return currentParticipant.value?.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
  }

  ParticipantRoomModel? get currentStageRoom {
    return currentParticipant.value?.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
  }

  ParticipantStageLogModel? get userStageLog {
    return currentParticipant.value?.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
  }

  bool get isLockedByPrerequisite {
    final currentStage = stage.value;
    final participant = currentParticipant.value;
    if (participant == null) return false;
    if (currentStage?.requirePreviousStage == true && currentStage?.prerequisiteStageId != null) {
      final previousStageLog = participant.stageLogs?.firstWhereOrNull((log) => log.stageId == currentStage!.prerequisiteStageId);
      if (previousStageLog == null || previousStageLog.status != ParticipantStageStatus.passed) return true;
    }
    return false;
  }

  StageAccessStatus get stageAccessStatus {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) {
      return StageAccessStatus.notLoggedIn;
    }

    final participant = currentParticipant.value;
    if (participant == null) {
      if (isCurrentUserAdmin) {
        return StageAccessStatus.adminSpectator;
      }
      return StageAccessStatus.notRegistered;
    }

    if (participant.survivalStatus == SurvivalStatus.eliminated) {
      return StageAccessStatus.globallyEliminated;
    }

    final currentStage = stage.value;
    if (currentStage != null) {
      if (currentStage.status == StageStatus.pending) {
        return StageAccessStatus.stagePendingAdmin;
      }
      if (currentStage.status == StageStatus.finished) {
        return StageAccessStatus.stageFinishedAdmin;
      }
    }

    if (isLockedByPrerequisite) {
      return StageAccessStatus.prerequisiteLocked;
    }

    final currentLog = userStageLog;
    final logStatus = currentLog?.status;

    if (currentLog != null && (logStatus == ParticipantStageStatus.passed || logStatus == ParticipantStageStatus.failed || logStatus == ParticipantStageStatus.eliminated || logStatus == ParticipantStageStatus.waiting)) {
      return StageAccessStatus.stageCompleted;
    }

    if (logStatus == ParticipantStageStatus.in_progress) {
      return StageAccessStatus.stageInProgress;
    }

    final now = currentTime.value ?? DateTime.now();
    final start = currentStage?.startDate?.toDate();
    final end = currentStage?.endDate?.toDate();

    if (start != null && now.isBefore(start)) {
      return StageAccessStatus.timeNotStarted;
    }
    if (end != null && now.isAfter(end)) {
      return StageAccessStatus.timeExpired;
    }

    final needsSquad = currentStage?.isTeamBased == true && currentStage?.teamAssignmentMethod == TeamAssignmentMethod.self_select;
    final currentTeam = currentStageTeam;
    final hasNoSquad = currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty;

    if (needsSquad && hasNoSquad) {
      return StageAccessStatus.missingSquad;
    }

    if (currentStage?.isTeamBased == true && !hasNoSquad) {
      final teamStatus = fullCurrentTeam.value?.registrationStatus;
      if (teamStatus != TeamRegistrationStatus.approved) {
        return StageAccessStatus.squadPendingApproval;
      }
    }

    final needsRoom = currentStage?.isMultiplayer == true && currentStage?.roomAssignmentMethod == RoomAssignmentMethod.self_select;
    final hasNoRoom = fullCurrentRoom.value == null;

    if (needsRoom && hasNoRoom) {
      return StageAccessStatus.missingArena;
    }

    if (currentStage?.isMultiplayer == true && !hasNoRoom) {
      final roomStatus = fullCurrentRoom.value?.registrationStatus;
      if (roomStatus != RoomRegistrationStatus.approved) {
        return StageAccessStatus.arenaPendingApproval;
      }
    }

    if (logStatus == ParticipantStageStatus.ready) {
      return StageAccessStatus.stageReady;
    }

    return StageAccessStatus.eligibleToDeploy;
  }

  bool get canInteractWithStage {
    final status = stageAccessStatus;
    return status == StageAccessStatus.eligibleToDeploy || status == StageAccessStatus.stageInProgress || status == StageAccessStatus.stageReady;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _initializeData();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _stageSub?.cancel();
    _competitionSub?.cancel();
    _participantSub?.cancel();
    _teamStatusSub?.cancel();
    _roomStatusSub?.cancel();
    _combatantsSub?.cancel();
    _resultSub?.cancel();
    stopParticipantSync();
    forceCancelSync();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached || state == AppLifecycleState.inactive) {
      forceCancelSync();
    }
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await _initDeviceData();
    await _syncInternetTime();
    _startClockTicker();

    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching initial stage detail: $e');
    }

    _listenToStageDetail();
    _listenToCompetition();
    _listenToCurrentParticipant();
    _listenToCombatantsData();
    _listenToResultStatus();

    isLoading.value = false;
  }

  Future<void> _initDeviceData() async {
    DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
    try {
      if (UniversalPlatform.isWeb) {
        WebBrowserInfo webInfo = await deviceInfoPlugin.webBrowserInfo;
        currentDeviceId = webInfo.vendor ?? webInfo.userAgent ?? 'web_browser';
        currentDeviceInfo = webInfo.browserName.toString();
      } else if (UniversalPlatform.isAndroid) {
        AndroidDeviceInfo androidInfo = await deviceInfoPlugin.androidInfo;
        currentDeviceId = androidInfo.id;
        currentDeviceInfo = "${androidInfo.brand} ${androidInfo.model}";
      } else if (UniversalPlatform.isIOS) {
        IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
        currentDeviceId = iosInfo.identifierForVendor ?? 'ios_device';
        currentDeviceInfo = iosInfo.name;
      }
    } catch (e) {
      debugPrint("Gagal mengambil info perangkat: $e");
    }
  }

  Future<void> _syncInternetTime() async {
    try {
      final time = await AppService.getInternetTime();
      currentTime.value = time ?? DateTime.now();
    } catch (e) {
      currentTime.value = DateTime.now();
    }
  }

  void _startClockTicker() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (currentTime.value != null) {
        currentTime.value = currentTime.value!.add(const Duration(seconds: 1));
      } else {
        currentTime.value = DateTime.now();
      }
    });
  }

  void _listenToCompetition() {
    _competitionSub?.cancel();
    _competitionSub = dbRefs.publicCompetitionRef.doc(competitionId).snapshots().listen((doc) {
      if (doc.exists) {
        competition.value = PublicCompetitionModel.fromFirestore(doc);
      } else {
        if (competition.value != null) competition.value = null;
      }
    }, onError: (e) => debugPrint('Error listening to competition: $e'));
  }

  void _listenToStageDetail() {
    _stageSub?.cancel();
    _stageSub = dbRefs.competitionStageRef(competitionId).doc(stageId).snapshots().listen((doc) {
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    }, onError: (e) => debugPrint('Error listening to stage detail: $e'));
  }

  void _listenToResultStatus() {
    if (userId == null) return;
    _resultSub?.cancel();
    _resultSub = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId).snapshots().listen((doc) {
      if (doc.exists) {
        currentStageResult.value = CompetitionStageResultModel.fromFirestore(doc);
      } else {
        if (currentStageResult.value != null) currentStageResult.value = null;
      }
    }, onError: (e) => debugPrint('Error listening to result data: $e'));
  }

  void _listenToCurrentParticipant() {
    if (userId == null) return;

    _participantSub?.cancel();
    _participantSub = dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).snapshots().listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
        _listenToFullTeamData();
        _resolveAndListenRoomData();
        _calculateDerivedCombatants();
      } else {
        if (currentParticipant.value != null) {
          currentParticipant.value = null;
          _listenToFullTeamData();
          _resolveAndListenRoomData();
        }
      }
    }, onError: (e) => debugPrint('Error listening to participant data: $e'));
  }

  void _listenToFullTeamData() {
    final teamPointer = currentStageTeam;
    final newTeamId = teamPointer?.teamId;

    if (newTeamId == null || newTeamId.isEmpty) {
      if (_activeListenedTeamId != null) {
        _teamStatusSub?.cancel();
        _teamStatusSub = null;
        _activeListenedTeamId = null;
        fullCurrentTeam.value = null;
        _calculateDerivedCombatants();
      }
      return;
    }

    if (_activeListenedTeamId == newTeamId && _teamStatusSub != null) return;

    _teamStatusSub?.cancel();
    _activeListenedTeamId = newTeamId;

    _teamStatusSub = dbRefs.competitionTeamRef(competitionId, stageId).doc(newTeamId).snapshots().listen((doc) {
      if (doc.exists) {
        var team = CompetitionTeamModel.fromFirestore(doc);
        fullCurrentTeam.value = team.copyWith(joinCode: team.joinCode);
      } else {
        fullCurrentTeam.value = null;
      }
      _resolveAndListenRoomData();
      _calculateDerivedCombatants();
    }, onError: (e) => debugPrint('Error listening to full team data: $e'));
  }

  void _resolveAndListenRoomData() async {
    if (_isResolvingRoom) return;
    _isResolvingRoom = true;

    try {
      String? pointerRoomId;
      final isTeam = stage.value?.isTeamBased ?? false;
      final teamId = currentStageTeam?.teamId;

      if (isTeam && teamId != null && teamId.isNotEmpty) {
        final leaderId = fullCurrentTeam.value?.leaderId;
        if (leaderId != null) {
          try {
            final leaderDoc = await dbRefs.competitionParticipantRef(competitionId).doc(leaderId).get();
            if (leaderDoc.exists) {
              final leaderP = CompetitionParticipantModel.fromFirestore(leaderDoc);
              pointerRoomId = leaderP.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId)?.roomId;
            }
          } catch (e) {
            debugPrint('Error fetching leader room pointer: $e');
          }
        }

        if (pointerRoomId == null || pointerRoomId.isEmpty) {
          try {
            final roomsSnap = await dbRefs.publicStageRoomRef(competitionId, stageId).get();
            for (var doc in roomsSnap.docs) {
              final data = doc.data() as Map<String, dynamic>;
              final participantsList = data['participants'] as List<dynamic>? ?? [];
              if (participantsList.any((p) => (p as Map<String, dynamic>)['participant_id'] == teamId)) {
                pointerRoomId = doc.id;
                break;
              }
            }
          } catch (e) {
            debugPrint('Error cross-checking room: $e');
          }
        }
      } else {
        pointerRoomId = currentStageRoom?.roomId;
      }

      if (pointerRoomId == null || pointerRoomId.isEmpty) {
        if (_activeListenedRoomId != null) {
          _roomStatusSub?.cancel();
          _roomStatusSub = null;
          _activeListenedRoomId = null;
          fullCurrentRoom.value = null;
          _calculateDerivedCombatants();
        }
        return;
      }

      if (_activeListenedRoomId == pointerRoomId && _roomStatusSub != null) return;

      _roomStatusSub?.cancel();
      _activeListenedRoomId = pointerRoomId;

      _roomStatusSub = dbRefs.publicStageRoomRef(competitionId, stageId).doc(pointerRoomId).snapshots().listen((doc) {
        if (doc.exists) {
          final roomData = StageRoomModel.fromFirestore(doc);
          final entityId = isTeam ? fullCurrentTeam.value?.id : currentParticipant.value?.id;

          bool actuallyInRoom = roomData.participants?.any((p) => p.participantId == entityId) ?? false;
          fullCurrentRoom.value = actuallyInRoom ? roomData : null;
        } else {
          fullCurrentRoom.value = null;
        }
        _calculateDerivedCombatants();
      }, onError: (e) => debugPrint('Error validating room data: $e'));
    } finally {
      _isResolvingRoom = false;
    }
  }

  void _listenToCombatantsData() {
    _combatantsSub?.cancel();

    _combatantsSub = dbRefs.competitionParticipantRef(competitionId).snapshots().listen((participantsSnap) {
      try {
        List<CompetitionParticipantModel> allParticipants = participantsSnap.docs.map((doc) => CompetitionParticipantModel.fromFirestore(doc)).toList();
        allStageParticipants.assignAll(allParticipants);

        _calculateDerivedCombatants();
      } catch (e) {
        debugPrint('Error fetching combatants data within listener: $e');
      }
    }, onError: (e) => debugPrint('Error listening to all combatants: $e'));
  }

  void _calculateDerivedCombatants() {
    try {
      final isTeamBased = stage.value?.isTeamBased ?? false;
      final isMultiplayer = stage.value?.isMultiplayer ?? false;

      final currentUser = currentParticipant.value;
      final userTeam = currentStageTeam;
      final currentRoom = fullCurrentRoom.value;
      final currentRoomId = currentRoom?.id;

      final allParticipants = allStageParticipants;
      if (allParticipants.isEmpty) return;

      if (isTeamBased && userTeam?.teamId != null) {
        List<CompetitionParticipantModel> myMembers = [];
        for (var p in allParticipants) {
          final pTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
          if (pTeam?.teamId == userTeam!.teamId) {
            final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
            myMembers.add(p.copyWith(accumulativeScore: stageLog?.score ?? 0.0));
          }
        }
        myMembers.sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        myTeamMembers.assignAll(myMembers);

        final scoringMethod = stage.value?.teamScoringMethod ?? TeamScoringMethod.average;
        List<double> memberScores = myMembers.map((m) => m.accumulativeScore ?? 0.0).toList();

        if (memberScores.isNotEmpty) {
          if (scoringMethod == TeamScoringMethod.highest) {
            myCurrentScore.value = memberScores.reduce((a, b) => a > b ? a : b);
          } else if (scoringMethod == TeamScoringMethod.sum) {
            myCurrentScore.value = memberScores.fold(0.0, (a, b) => a + b);
          } else {
            myCurrentScore.value = memberScores.fold(0.0, (a, b) => a + b) / memberScores.length;
          }
        } else {
          myCurrentScore.value = 0.0;
        }
      } else {
        if (myTeamMembers.isNotEmpty) myTeamMembers.clear();
        myCurrentScore.value = userStageLog?.score ?? 0.0;
      }

      if (isMultiplayer && currentRoom != null && currentRoomId != null && currentRoomId.isNotEmpty) {
        final participantsList = currentRoom.participants ?? [];
        final myEntityId = isTeamBased ? userTeam?.teamId : currentUser?.id;
        final scoringMethod = stage.value?.teamScoringMethod ?? TeamScoringMethod.average;

        List<CompetitionParticipantModel> opponents = [];

        for (var pSnap in participantsList) {
          final entityId = pSnap.participantId;
          if (entityId == null || entityId == myEntityId) continue;

          double latestScore = 0.0;

          if (isTeamBased) {
            List<double> memberScores = [];
            int totalTime = 0;

            for (var p in allParticipants) {
              final pTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
              if (pTeam?.teamId == entityId) {
                final stageLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
                memberScores.add(stageLog?.score ?? 0.0);
                totalTime += (stageLog?.completionTimeSeconds ?? 0);
              }
            }

            if (memberScores.isNotEmpty) {
              if (scoringMethod == TeamScoringMethod.highest) {
                latestScore = memberScores.reduce((a, b) => a > b ? a : b);
              } else if (scoringMethod == TeamScoringMethod.sum) {
                latestScore = memberScores.fold(0.0, (a, b) => a + b);
              } else {
                latestScore = memberScores.fold(0.0, (a, b) => a + b) / memberScores.length;
              }
            }

            final mockLog = ParticipantStageLogModel(
              stageId: stageId,
              score: latestScore,
              completionTimeSeconds: totalTime,
            );

            opponents.add(
              CompetitionParticipantModel(
                id: entityId,
                userId: pSnap.userId,
                name: pSnap.name,
                avatarUrl: pSnap.avatarUrl,
                schoolName: pSnap.schoolName,
                accumulativeScore: latestScore,
                stageLogs: [mockLog],
              ),
            );
          } else {
            final realParticipant = allParticipants.firstWhereOrNull((p) => p.id == entityId);

            if (realParticipant != null) {
              final stageLog = realParticipant.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
              latestScore = stageLog?.score ?? 0.0;
              opponents.add(realParticipant.copyWith(accumulativeScore: latestScore));
            } else {
              opponents.add(
                CompetitionParticipantModel(
                  id: entityId,
                  userId: pSnap.userId,
                  name: pSnap.name,
                  avatarUrl: pSnap.avatarUrl,
                  schoolName: pSnap.schoolName,
                  accumulativeScore: 0.0,
                ),
              );
            }
          }
        }
        opponents.sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        myRoomOpponents.assignAll(opponents);
      } else {
        if (myRoomOpponents.isNotEmpty) myRoomOpponents.clear();
      }
    } catch (e) {
      debugPrint('Error in _calculateDerivedCombatants: $e');
    }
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

      final sanitizedName = (fileName ?? 'competition_stage').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').toLowerCase();

      return XFile.fromData(
        bytes,
        name: '$sanitizedName.$ext',
        mimeType: mimeType,
      );
    } catch (e) {
      debugPrint('Gagal mengunduh gambar stage untuk share: $e');
      return null;
    }
  }

  String _formatPassingCriteriaLabel(CompetitionStageModel currentStage) {
    final criteria = currentStage.passingCriteriaType;
    final minScore = currentStage.minimumScore?.toStringAsFixed(0) ?? '0';
    final quota = currentStage.passingQuota ?? 0;

    switch (criteria) {
      case PassingCriteriaType.global_score:
        return 'Min. Score: $minScore Poin';
      case PassingCriteriaType.global_quota:
        return 'Top $quota Global';
      case PassingCriteriaType.global_quota_time_sorted:
        return 'Top $quota Global (Prioritas Waktu Tercepat)';
      case PassingCriteriaType.room_winner:
        return 'Arena Winner (Peringkat 1 Arena)';
      case PassingCriteriaType.room_quota:
        return 'Top $quota per Arena';
      case PassingCriteriaType.final_winner:
        return 'Champion Only (Penentuan Juara Utama)';
      default:
        return 'Evaluasi Skor Standar';
    }
  }

  Future<void> shareStage(BuildContext context) async {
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

      final fullSubject = compTitle != null ? '$compTitle - $stageTitle' : '$stageOrderStr: $stageTitle';
      final url = '${AppHelper.getFullDomainSchema()}/explore/competition-stage?compId=$competitionId&stageId=$stageId';

      final scoringMethodName = (currentStage.teamScoringMethod?.name ?? 'average').toUpperCase();
      final modeText = currentStage.isTeamBased == true ? 'Squad / Regu (Maks. ${currentStage.teamSize ?? 5} Anggota • Skor: $scoringMethodName)' : 'Solo Operative (Individu)';

      final combatText = currentStage.isMultiplayer == true ? 'Live Arena Matchmaking (Kapasitas: ${currentStage.roomCapacity ?? '?'} Kombatan)' : 'Standard Exam Terminal';

      final passingRuleText = _formatPassingCriteriaLabel(currentStage);
      final totalQuestions = currentStage.numberOfQuestion ?? currentStage.questionIds?.length ?? 0;

      final bool isProctoring = currentStage.enableAiObjectDetection == true || currentStage.disableScreenshot == true || currentStage.enableSuspiciousActivity == true;
      final securityText = isProctoring ? 'Overwatch Active (AI Camera & Anti-Cheat)' : 'Standard Security';

      final startStr = currentStage.startDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(currentStage.startDate!.toDate()) : 'Kapan Saja';
      final endStr = currentStage.endDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(currentStage.endDate!.toDate()) : 'Kapan Saja';

      final buffer = StringBuffer();
      buffer.writeln('⚔️ *$stageOrderStr: ${stageTitle.toUpperCase()}*');
      if (compTitle != null) {
        buffer.writeln('🏆 Kompetisi: *$compTitle*');
      }
      if (organizer != null) {
        buffer.writeln('🏢 Penyelenggara: $organizer');
      }
      buffer.writeln('');

      buffer.writeln('📊 *PARAMETER TAKTIS MISI:*');
      buffer.writeln('• *Mode Operasi:* $modeText');
      buffer.writeln('• *Protokol Tempur:* $combatText');
      buffer.writeln('• *Syarat Kelulusan:* $passingRuleText');
      buffer.writeln('• *Target Data:* $totalQuestions Datapoints (Soal)');
      buffer.writeln('• *Sistem Keamanan:* $securityText');
      buffer.writeln('• *Waktu Akses:* $startStr s/d $endStr');

      if (currentStage.description != null && currentStage.description!.trim().isNotEmpty) {
        final cleanDesc = currentStage.description!.trim();
        final shortDesc = cleanDesc.length > 240 ? '${cleanDesc.substring(0, 240)}...' : cleanDesc;
        buffer.writeln('\n🎯 *Objektif Misi:*');
        buffer.writeln(shortDesc);
      }

      buffer.writeln('\n🚀 *Akses Mission Hub & persiapkan diri Anda di:*');
      buffer.write(url);

      final shareText = buffer.toString();

      final imageUrlToDownload = (currentStage.imageUrl != null && currentStage.imageUrl!.trim().isNotEmpty) ? currentStage.imageUrl : comp?.bannerImage;

      final XFile? stageImageFile = await _downloadImageAsXFile(
        imageUrlToDownload,
        'stage_${stageOrderNum}_$stageId',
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
          debugPrint('Share stage dengan lampiran gambar gagal, beralih ke teks saja: $e');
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
      debugPrint('Error saat membagikan stage kompetisi: $e');
    } finally {
      isSharing.value = false;
    }
  }

  void startParticipantSync(List<String> memberIds) {
    stopParticipantSync();
    if (memberIds.isEmpty) return;

    final chunks = <List<String>>[];
    for (var i = 0; i < memberIds.length; i += 10) {
      chunks.add(memberIds.sublist(i, i + 10 > memberIds.length ? memberIds.length : i + 10));
    }

    for (final chunk in chunks) {
      final sub = dbRefs.competitionParticipantRef(competitionId).where(FieldPath.documentId, whereIn: chunk).snapshots().listen((snapshot) {
        final updatedMap = Map<String, CompetitionParticipantModel>.from(syncingParticipants);
        for (var doc in snapshot.docs) {
          updatedMap[doc.id] = CompetitionParticipantModel.fromFirestore(doc);
        }
        syncingParticipants.value = updatedMap;
      });
      _syncSubscriptions.add(sub);
    }
  }

  void stopParticipantSync() {
    for (var sub in _syncSubscriptions) {
      sub.cancel();
    }
    _syncSubscriptions.clear();
    syncingParticipants.clear();
  }

  Future<void> restartReadyStatus() async {
    if (currentParticipant.value == null || currentParticipant.value!.id == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      isSyncing.value = true;
    });

    try {
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(currentParticipant.value!.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(participantDocRef);
        if (snap.exists) {
          final pData = CompetitionParticipantModel.fromFirestore(snap);
          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          if (idx != -1 && updatedLogs[idx].status == ParticipantStageStatus.pending) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.ready);
            transaction.update(participantDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
          }
        }
      });
    } catch (e) {
      debugPrint('Restart ready status error: $e');
    }
  }

  Future<void> forceCancelSync() async {
    if (!isSyncing.value) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      isSyncing.value = false;
    });

    if (currentParticipant.value == null || currentParticipant.value!.id == null) return;

    try {
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(currentParticipant.value!.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(participantDocRef);
        if (snap.exists) {
          final pData = CompetitionParticipantModel.fromFirestore(snap);
          List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
          final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

          if (idx != -1 && updatedLogs[idx].status == ParticipantStageStatus.ready) {
            updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.pending);
            transaction.update(participantDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
          }
        }
      });
    } catch (e) {
      debugPrint('Force cancel sync error: $e');
    }
  }

  Future<void> forceStartTeamMembers(List<String> memberIds, CompetitionStageModel currentStage) async {
    final targetStatus = ParticipantStageStatus.ready;

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        for (String mId in memberIds) {
          if (mId == userId) continue;

          final ref = dbRefs.competitionParticipantRef(competitionId).doc(mId);
          final snap = await transaction.get(ref);

          if (snap.exists) {
            final pData = CompetitionParticipantModel.fromFirestore(snap);
            List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
            final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

            if (idx != -1) {
              final currentSt = updatedLogs[idx].status;
              if (currentSt == ParticipantStageStatus.pending) {
                updatedLogs[idx] = updatedLogs[idx].copyWith(status: targetStatus);
                transaction.update(ref, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
              }
            }
          }
        }
      });
    } catch (e) {
      debugPrint('Force start members error: $e');
    }
  }

  Future<String?> _uploadFaceProof(Uint8List bytes, String participantId) async {
    try {
      final fileName = 'face_verif_${participantId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child('competition_proofs/$competitionId/$stageId/$fileName');

      final uploadTask = await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Gagal mengunggah bukti wajah: $e");
      return null;
    }
  }

  Future<void> startExecution(BuildContext context, {String? enteredToken}) async {
    if (isStarting.value) return;

    if (!canInteractWithStage) {
      final status = stageAccessStatus;
      if (status == StageAccessStatus.notRegistered) {
        _showWarning(context, AppHelper.translate("access_denied"), "Anda belum terdaftar sebagai peserta dalam kompetisi ini. Silakan mendaftar terlebih dahulu.");
        return;
      }
      if (status == StageAccessStatus.adminSpectator) {
        _showWarning(context, "Akses Administrator", "Anda masuk sebagai administrator pengawas, bukan peserta tempur aktif.");
        return;
      }
      if (status == StageAccessStatus.stagePendingAdmin) {
        _showWarning(context, "Pending Authorization", "Terminal operasi ini masih dikunci oleh Panitia.");
        return;
      }
      if (status == StageAccessStatus.stageFinishedAdmin) {
        _showWarning(context, "Mission Closed", "Sesi operasi ini telah ditutup oleh Panitia.");
        return;
      }
      _showWarning(context, AppHelper.translate("access_denied"), AppHelper.translate('auth_denied_no_deployment_right'));
      return;
    }

    isStarting.value = true;

    try {
      final participant = currentParticipant.value!;
      final currentStage = stage.value!;

      // 🔹 PENGECEKAN PLATFORM PADA LEVEL CONTROLLER
      bool isSupported = true;
      final platforms = currentStage.supportedPlatforms;
      if (platforms != null && platforms.isNotEmpty) {
        isSupported = false;
        for (String p in platforms) {
          String platform = p.toLowerCase();
          if (platform.contains('web') && UniversalPlatform.isWeb) isSupported = true;
          if (platform.contains('android') && UniversalPlatform.isAndroid) isSupported = true;
          if ((platform.contains('ios') || platform.contains('apple')) && UniversalPlatform.isIOS) isSupported = true;
          if (platform.contains('windows') && UniversalPlatform.isWindows) isSupported = true;
          if (platform.contains('macos') && UniversalPlatform.isMacOS) isSupported = true;
          if (platform.contains('linux') && UniversalPlatform.isLinux) isSupported = true;
        }
      }

      if (!isSupported) {
        _showWarning(context, AppHelper.translate("access_denied"), "Perangkat atau sistem operasi yang Anda gunakan tidak diizinkan untuk menjalankan misi ini.");
        isStarting.value = false;
        return;
      }

      // 🔹 CEK APAKAH SUDAH TERKUNCI DI DEVICE LAIN
      if (currentStageResult.value != null) {
        final result = currentStageResult.value!;
        if (result.deviceId != null && result.deviceId != currentDeviceId) {
          _showWarning(
            context,
            "Perangkat Terkunci",
            "Sesi Anda sedang terkait di perangkat lain (${result.deviceInfo ?? 'Unknown'}). Harap lapor ke Panitia/Proktor untuk mereset perangkat Anda.",
          );
          isStarting.value = false;
          return;
        }
      }

      final existingLog = participant.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
      final bool isReady = existingLog?.status == ParticipantStageStatus.ready;

      final validToken = currentStage.startToken;
      final requiresToken = validToken != null && validToken.isNotEmpty;

      if (requiresToken && !isReady) {
        if (enteredToken == null || enteredToken != validToken) {
          AppSnackbar.error(context, 'Token atau QR Code tidak valid.');
          isStarting.value = false;
          return;
        }
      }

      _verifiedFaceProofUrl = null;

      // 🔹 PERBAIKAN: Wajibkan Face Auth HANYA jika dijalankan di Mobile (Android/iOS)
      final requiresFaceAuth = (currentStage.needsFaceVerification ?? false) && (UniversalPlatform.isAndroid || UniversalPlatform.isIOS);

      if (requiresFaceAuth) {
        final currentUser = userController.userData.value;
        if (currentUser == null || currentUser.id == null) {
          isStarting.value = false;
          return;
        }

        try {
          final faceDoc = await dbRefs.userFacesRef.doc(currentUser.id).get();

          if (!faceDoc.exists) {
            AppSnackbar.error(context, "Data wajah Anda belum terdaftar. Silakan rekam wajah di menu Profil terlebih dahulu.");
            isStarting.value = false;
            return;
          }

          final faceData = UserFaceModel.fromFirestore(faceDoc);
          final List<double>? userEmbedding = faceData.embedding;

          if (userEmbedding == null || userEmbedding.isEmpty) {
            AppSnackbar.error(context, "Data vektor wajah tidak valid. Silakan rekam ulang wajah di menu Profil.");
            isStarting.value = false;
            return;
          }

          final verifResult = await AppRoutes.pushScreen<Map<String, dynamic>>(
            context: context,
            child: FaceVerificationView(referenceEmbedding: userEmbedding),
          );

          if (verifResult == null || verifResult['isMatch'] != true) {
            AppSnackbar.error(context, "Verifikasi wajah gagal atau dibatalkan.");
            isStarting.value = false;
            return;
          }

          final Uint8List? imageBytes = verifResult['imageBytes'];
          if (imageBytes != null) {
            AppSnackbar.info(context, "Verifikasi sukses. Mengunggah bukti...");
            _verifiedFaceProofUrl = await _uploadFaceProof(imageBytes, currentUser.id!);

            if (_verifiedFaceProofUrl == null) {
              AppSnackbar.error(context, "Gagal mengunggah bukti keamanan, silakan coba lagi.");
              isStarting.value = false;
              return;
            }
          }
        } catch (e) {
          debugPrint("Error fetching face data: $e");
          AppSnackbar.error(context, "Terjadi kesalahan saat memuat data biometrik.");
          isStarting.value = false;
          return;
        }
      }

      final currentRoomId = fullCurrentRoom.value?.id;
      final currentTeam = currentStageTeam;

      final isLeader = fullCurrentTeam.value?.leaderId == participant.id;

      if (currentStage.isTeamBased == true && currentTeam != null && currentTeam.teamId != null && currentTeam.teamId!.isNotEmpty) {
        if (fullCurrentTeam.value != null && fullCurrentTeam.value!.registrationStatus != TeamRegistrationStatus.approved) {
          _showWarning(context, AppHelper.translate('deployment_blocked'), AppHelper.translate('auth_denied_squad_not_approved'));
          isStarting.value = false;
          return;
        }
      }

      if (currentStage.isMultiplayer == true && currentRoomId != null && currentRoomId.isNotEmpty) {
        if (fullCurrentRoom.value != null && fullCurrentRoom.value!.registrationStatus != RoomRegistrationStatus.approved) {
          _showWarning(context, AppHelper.translate('deployment_blocked'), AppHelper.translate('auth_denied_arena_not_approved'));
          isStarting.value = false;
          return;
        }
      }

      await _syncInternetTime();
      final now = currentTime.value ?? DateTime.now();
      final start = currentStage.startDate?.toDate();
      final end = currentStage.endDate?.toDate();

      if (start != null && now.isBefore(start)) {
        _showWarning(context, AppHelper.translate('mission_restricted'), AppHelper.translate('mission_terminal_not_authorized_to_open'));
        isStarting.value = false;
        return;
      }
      if (end != null && now.isAfter(end)) {
        _showWarning(context, AppHelper.translate('mission_expired'), AppHelper.translate('operation_time_window_closed'));
        isStarting.value = false;
        return;
      }

      if (existingLog != null && existingLog.status == ParticipantStageStatus.in_progress) {
        final resultDocExists = currentStageResult.value != null;
        if (resultDocExists) {
          // 🔹 UPDATE DEVICE LOGIN STATS KETIKA RESUME
          await dbRefs.competitionStageResultRef(competitionId, stageId).doc(currentStageResult.value!.id).update({
            'deviceId': currentDeviceId,
            'deviceInfo': currentDeviceInfo,
            'deviceLogs': FieldValue.arrayUnion([
              {
                'deviceId': currentDeviceId,
                'deviceInfo': currentDeviceInfo,
                'timestamp': Timestamp.now(),
              },
            ]),
          });

          isStarting.value = false;
          await AppRoutes.pushScreen(
            context: context,
            child: CompetitionPlayerScreen(competitionId: competitionId, stageId: stageId),
            type: TransitionType.slideFromBottom,
          );
          return;
        }
      }

      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participant.id);

      DocumentReference? newTeamDocRef;
      String? autoTeamId;
      String? autoTeamName;
      List<Map<String, dynamic>> updatedTeamsMap = [];

      bool requiresAutoMatchmaking = false;
      String? targetRoomIdToJoin;
      bool createNewRoomFlag = false;

      if (currentStage.isMultiplayer == true && currentStage.roomAssignmentMethod == RoomAssignmentMethod.auto) {
        if (currentRoomId == null || currentRoomId.isEmpty) {
          if (currentStage.isTeamBased == true && !isLeader) {
            _showWarning(context, AppHelper.translate('deployment_blocked'), AppHelper.translate('only_squad_leader_can_search_or_create_arena'));
            isStarting.value = false;
            return;
          }
          requiresAutoMatchmaking = true;
        }
      }

      if (requiresAutoMatchmaking) {
        final roomsSnap = await dbRefs.publicStageRoomRef(competitionId, stageId).get();
        List<StageRoomModel> allRooms = roomsSnap.docs.map((d) => StageRoomModel.fromFirestore(d)).toList();

        StageRoomModel? availableRoom;
        final capacityLimit = currentStage.roomCapacity ?? (currentStage.isTeamBased == true ? 2 : 10);

        for (var r in allRooms) {
          if (r.registrationStatus == RoomRegistrationStatus.open && (r.participants?.length ?? 0) < capacityLimit) {
            availableRoom = r;
            break;
          }
        }

        if (availableRoom != null) {
          targetRoomIdToJoin = availableRoom.id;
        } else {
          int totalParticipants = allStageParticipants.length;
          if (totalParticipants == 0) totalParticipants = 1;

          int maxRooms = currentStage.numberOfRooms ?? (totalParticipants / capacityLimit).ceil();

          if (allRooms.length < maxRooms) {
            createNewRoomFlag = true;
            targetRoomIdToJoin = dbRefs.publicStageRoomRef(competitionId, stageId).doc().id;
          } else {
            _showWarning(context, AppHelper.translate('arena_full'), AppHelper.translate('max_arena_capacity_reached_wait_next_round', args: [maxRooms.toString()]));
            isStarting.value = false;
            return;
          }
        }
      }

      if (currentStage.isTeamBased == true) {
        if (currentStage.teamAssignmentMethod == TeamAssignmentMethod.self_select) {
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            _showWarning(context, AppHelper.translate('deployment_blocked'), AppHelper.translate('mission_requires_squad_formation'));
            isStarting.value = false;
            return;
          }
        } else {
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            newTeamDocRef = dbRefs.competitionTeamRef(competitionId, stageId).doc();
            autoTeamId = newTeamDocRef.id;
            autoTeamName = 'Squad ${participant.name?.split(' ').first ?? 'Alpha'}';

            final newTeamPointer = ParticipantTeamModel(stageId: stageId, teamId: autoTeamId, teamName: autoTeamName);
            List<ParticipantTeamModel> updatedTeams = List.from(participant.assignedTeams ?? []);
            updatedTeams.add(newTeamPointer);
            updatedTeamsMap = updatedTeams.map((e) => e.toMap()).toList();
          }
        }
      }

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final partSnap = await transaction.get(participantDocRef);
        if (!partSnap.exists) throw Exception(AppHelper.translate('system_failed_to_verify_participant_identity'));

        DocumentSnapshot? targetRoomSnap;
        if (currentStage.isMultiplayer == true && requiresAutoMatchmaking && targetRoomIdToJoin != null && !createNewRoomFlag) {
          targetRoomSnap = await transaction.get(dbRefs.publicStageRoomRef(competitionId, stageId).doc(targetRoomIdToJoin));
        }

        DocumentSnapshot? teamSnap;
        if (currentStage.isTeamBased == true && currentTeam?.teamId != null) {
          teamSnap = await transaction.get(dbRefs.competitionTeamRef(competitionId, stageId).doc(currentTeam!.teamId!));
        }

        List<DocumentSnapshot> memberSnaps = [];
        if (teamSnap != null && teamSnap.exists) {
          final tModel = CompetitionTeamModel.fromFirestore(teamSnap);
          if (tModel.memberIds != null) {
            List<DocumentReference> refsToFetch = [];
            for (var mId in tModel.memberIds!) {
              if (mId != participant.id) {
                refsToFetch.add(dbRefs.competitionParticipantRef(competitionId).doc(mId));
              }
            }
            if (refsToFetch.isNotEmpty) {
              memberSnaps = await Future.wait(refsToFetch.map((ref) => transaction.get(ref)));
            }
          }
        }

        final pData = CompetitionParticipantModel.fromFirestore(partSnap);

        if (pData.survivalStatus == SurvivalStatus.eliminated) {
          throw Exception(AppHelper.translate('access_denied_globally_eliminated'));
        }

        final currentLog = pData.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
        if (currentLog != null && (currentLog.status == ParticipantStageStatus.passed || currentLog.status == ParticipantStageStatus.failed || currentLog.status == ParticipantStageStatus.eliminated || currentLog.status == ParticipantStageStatus.waiting)) {
          throw Exception(AppHelper.translate('operation_blocked_session_completed'));
        }

        String? finalRoomName;
        Map<String, dynamic>? roomSetData;
        Map<String, dynamic>? roomUpdateData;
        DocumentReference? roomDocRefTarget;

        if (currentStage.isMultiplayer == true) {
          if (currentStage.roomAssignmentMethod == RoomAssignmentMethod.self_select) {
            if (currentRoomId == null || currentRoomId.isEmpty) {
              throw Exception(AppHelper.translate('mission_requires_manual_arena_entry'));
            }
          } else if (requiresAutoMatchmaking && targetRoomIdToJoin != null) {
            roomDocRefTarget = dbRefs.publicStageRoomRef(competitionId, stageId).doc(targetRoomIdToJoin);
            final capacityLimit = currentStage.roomCapacity ?? (currentStage.isTeamBased == true ? 2 : 10);

            String entityId = pData.id ?? '';
            String entityName = pData.name ?? 'Unknown Operative';
            String? entityAvatar = pData.avatarUrl;
            String? entitySchool = pData.schoolName;

            if (currentStage.isTeamBased == true) {
              final currentCheckTeam = pData.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId) ?? (autoTeamId != null ? ParticipantTeamModel(stageId: stageId, teamId: autoTeamId, teamName: autoTeamName) : null);
              if (currentCheckTeam != null && currentCheckTeam.teamId != null) {
                entityId = currentCheckTeam.teamId!;
                entityName = currentCheckTeam.teamName ?? 'Unknown Squad';
                entityAvatar = null;
                entitySchool = currentCheckTeam.teamName;
              }
            }

            if (createNewRoomFlag) {
              final isFull = 1 >= capacityLimit;
              finalRoomName = 'Arena ${targetRoomIdToJoin!.substring(0, 5).toUpperCase()}';

              roomSetData = StageRoomModel(
                id: targetRoomIdToJoin,
                competitionId: competitionId,
                stageId: stageId,
                roomName: finalRoomName,
                roomCapacity: capacityLimit,
                registrationStatus: isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open,
                status: RoomStatus.waiting,
                participants: [
                  RoomParticipantSnapshot(
                    participantId: entityId,
                    userId: currentStage.isTeamBased == true ? null : pData.userId,
                    name: entityName,
                    avatarUrl: entityAvatar,
                    schoolName: entitySchool,
                    score: 0.0,
                    status: RoomParticipantStatus.ready,
                  ),
                ],
                createdAt: Timestamp.now(),
              ).toFirestore();
            } else {
              if (targetRoomSnap == null || !targetRoomSnap.exists) {
                throw Exception(AppHelper.translate('destination_arena_not_found'));
              }
              final roomData = StageRoomModel.fromFirestore(targetRoomSnap);
              finalRoomName = roomData.roomName;

              if (roomData.registrationStatus == RoomRegistrationStatus.locked || roomData.registrationStatus == RoomRegistrationStatus.approved) {
                throw Exception(AppHelper.translate('arena_locked_automatically_or_by_admin', args: [targetRoomIdToJoin!]));
              }

              final currentParticipants = roomData.participants ?? [];

              if (currentParticipants.length >= capacityLimit && !currentParticipants.any((cp) => cp.participantId == entityId)) {
                throw Exception(AppHelper.translate('destination_arena_full_please_redeploy'));
              }

              if (!currentParticipants.any((cp) => cp.participantId == entityId)) {
                currentParticipants.add(
                  RoomParticipantSnapshot(
                    participantId: entityId,
                    userId: currentStage.isTeamBased == true ? null : pData.userId,
                    name: entityName,
                    avatarUrl: entityAvatar,
                    schoolName: entitySchool,
                    score: 0.0,
                    status: RoomParticipantStatus.ready,
                  ),
                );
              }

              final isFull = currentParticipants.length >= capacityLimit;
              roomUpdateData = {
                'participants': currentParticipants.map((e) => e.toMap()).toList(),
                'registration_status': StageRoomModel.roomRegistrationStatusString(isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open),
              };
            }
          }
        }

        Map<String, dynamic>? newTeamPayload;
        if (newTeamDocRef != null && autoTeamId != null && autoTeamName != null) {
          newTeamPayload = {
            'stage_id': stageId,
            'name': autoTeamName,
            'leader_id': participant.id,
            'member_ids': [participant.id],
            'accumulative_score': 0.0,
            'max_members': currentStage.teamSize ?? 5,
            'registration_status': 'open',
            'created_at': FieldValue.serverTimestamp(),
          };
        }

        final targetStatus = (currentStage.isTeamBased == true || currentStage.isMultiplayer == true) ? ParticipantStageStatus.ready : ParticipantStageStatus.in_progress;

        final mainParticipantUpdate = _buildParticipantUpdateMap(
          participantData: pData,
          stageId: stageId,
          targetStatus: targetStatus,
          updatedTeamsMap: updatedTeamsMap,
          targetRoomIdToJoin: targetRoomIdToJoin,
          currentRoomId: currentRoomId,
          finalRoomName: finalRoomName,
          fullCurrentRoomName: fullCurrentRoom.value?.roomName,
        );

        Map<DocumentReference, Map<String, dynamic>> memberUpdatesMap = {};
        for (var mSnap in memberSnaps) {
          if (!mSnap.exists) continue;
          final mData = CompetitionParticipantModel.fromFirestore(mSnap);

          memberUpdatesMap[mSnap.reference] = _buildParticipantUpdateMap(
            participantData: mData,
            stageId: stageId,
            targetStatus: null,
            updatedTeamsMap: [],
            targetRoomIdToJoin: targetRoomIdToJoin,
            currentRoomId: currentRoomId,
            finalRoomName: finalRoomName,
            fullCurrentRoomName: fullCurrentRoom.value?.roomName,
          );
        }

        if (newTeamDocRef != null && newTeamPayload != null) {
          transaction.set(newTeamDocRef!, newTeamPayload);
        }

        if (roomDocRefTarget != null) {
          if (createNewRoomFlag && roomSetData != null) {
            transaction.set(roomDocRefTarget, roomSetData);
          } else if (roomUpdateData != null) {
            transaction.update(roomDocRefTarget, roomUpdateData);
          }
        }

        transaction.update(participantDocRef, mainParticipantUpdate);

        memberUpdatesMap.forEach((ref, data) {
          transaction.update(ref, data);
        });
      });

      if (context.mounted) {
        if (currentStage.isTeamBased == true) {
          _showTeamSyncDialog(context, currentStage);
        } else if (currentStage.isMultiplayer == true) {
          final finalRoomId = fullCurrentRoom.value?.id;
          if (finalRoomId != null) {
            _showArenaSyncDialog(context, currentStage, finalRoomId);
          }
        } else {
          await _initializeExamAndNavigate(context, currentStage);
        }
      }
    } catch (e) {
      debugPrint('Start execution error: $e');
      if (context.mounted) {
        _showWarning(context, AppHelper.translate('deployment_failed'), e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isStarting.value = false;
    }
  }

  Map<String, dynamic> _buildParticipantUpdateMap({
    required CompetitionParticipantModel participantData,
    required String stageId,
    required ParticipantStageStatus? targetStatus,
    required List<Map<String, dynamic>> updatedTeamsMap,
    required String? targetRoomIdToJoin,
    required String? currentRoomId,
    required String? finalRoomName,
    required String? fullCurrentRoomName,
  }) {
    Map<String, dynamic> updatePayload = {};

    List<ParticipantRoomModel> updatedRooms = List.from(participantData.assignedRooms ?? []);
    if (targetRoomIdToJoin != null || (currentRoomId != null && currentRoomId.isNotEmpty)) {
      final roomToApply = targetRoomIdToJoin ?? currentRoomId!;
      final nameToApply = finalRoomName ?? fullCurrentRoomName ?? 'Arena';

      final rIdx = updatedRooms.indexWhere((r) => r.stageId == stageId);
      if (rIdx != -1) {
        updatedRooms[rIdx] = ParticipantRoomModel(stageId: stageId, roomId: roomToApply, roomName: nameToApply, roomRegistrationCode: roomToApply);
      } else {
        updatedRooms.add(ParticipantRoomModel(stageId: stageId, roomId: roomToApply, roomName: nameToApply, roomRegistrationCode: roomToApply));
      }
      updatePayload['assigned_rooms'] = updatedRooms.map((e) => e.toMap()).toList();
    }

    if (targetStatus != null) {
      List<ParticipantStageLogModel> updatedLogs = List.from(participantData.stageLogs ?? []);
      final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

      if (idx != -1) {
        updatedLogs[idx] = updatedLogs[idx].copyWith(status: targetStatus);
      } else {
        updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: targetStatus));
      }
      updatePayload['stage_logs'] = updatedLogs.map((e) => e.toMap()).toList();
    }

    if (updatedTeamsMap.isNotEmpty) {
      updatePayload['assigned_teams'] = updatedTeamsMap;
    }

    return updatePayload;
  }

  void _showTeamSyncDialog(BuildContext screenContext, CompetitionStageModel currentStage) {
    final team = fullCurrentTeam.value;
    if (team == null || team.memberIds == null || team.memberIds!.isEmpty) {
      if (currentStage.isMultiplayer == true) {
        final rId = fullCurrentRoom.value?.id;
        if (rId != null) _showArenaSyncDialog(screenContext, currentStage, rId);
      } else {
        _initializeExamAndNavigate(screenContext, currentStage);
      }
      return;
    }

    final memberIds = team.memberIds!;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      isSyncing.value = true;
    });

    startParticipantSync(memberIds);

    showDialog(
      context: screenContext,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;

        final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
        final panelColor = isDark ? const Color(0xFF1E293B) : Colors.white;
        final accentColor = Theme.of(screenContext).primaryColor;
        final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
        final mutedColor = isDark ? Colors.white54 : Colors.black54;

        return PopScope(
          canPop: false,
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.9, end: 1.0),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (context, scale, child) {
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Obx(() {
                    final teamData = fullCurrentTeam.value;

                    if (teamData == null) {
                      return Container(
                        width: 320,
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(16)),
                        child: Center(child: CircularProgressIndicator(color: accentColor)),
                      );
                    }

                    final isApproved = teamData.registrationStatus == TeamRegistrationStatus.approved;
                    final bool isLeader = teamData.leaderId == currentParticipant.value?.id;

                    return Container(
                      width: 320,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accentColor.withOpacity(0.3), width: 1.5),
                        boxShadow: [
                          BoxShadow(color: accentColor.withOpacity(0.1), blurRadius: 30, spreadRadius: 5),
                          BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 15),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 64,
                                height: 64,
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(accentColor.withOpacity(0.8)),
                                  strokeWidth: 2,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(shape: BoxShape.circle, color: accentColor.withOpacity(0.1)),
                                child: Icon(isApproved ? Remix.team_line : Remix.lock_2_line, color: accentColor, size: 24),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          Text(
                            isApproved ? AppHelper.translate('squad_synchronization') : AppHelper.translate('awaiting_admin_approval'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: textColor, letterSpacing: 1.0),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isApproved ? AppHelper.translate('waiting_for_deployment_confirmation_from_all_squad_personnel') : AppHelper.translate('squad_formed_waiting_for_committee_authorization'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10, color: mutedColor, height: 1.5),
                          ),
                          const SizedBox(height: 24),

                          Obx(() {
                            if (syncingParticipants.isEmpty) {
                              return SizedBox(
                                height: 80,
                                child: Center(
                                  child: Text(AppHelper.translate("establishing_link"), style: const TextStyle(color: Colors.grey, fontSize: 10)),
                                ),
                              );
                            }

                            int readyCount = 0;
                            bool amIStillReady = false;
                            bool amIPending = false;
                            List<Widget> memberWidgets = [];

                            for (var memberId in memberIds) {
                              final p = syncingParticipants[memberId];
                              if (p == null) continue;

                              final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);

                              final isReady =
                                  log != null &&
                                  (log.status == ParticipantStageStatus.ready ||
                                      log.status == ParticipantStageStatus.in_progress ||
                                      log.status == ParticipantStageStatus.passed ||
                                      log.status == ParticipantStageStatus.failed ||
                                      log.status == ParticipantStageStatus.eliminated ||
                                      log.status == ParticipantStageStatus.waiting);

                              if (p.id == currentParticipant.value!.id) {
                                amIStillReady = isReady;
                                if (log?.status == ParticipantStageStatus.pending) {
                                  amIPending = true;
                                }
                              }

                              if (isReady) readyCount++;

                              memberWidgets.add(
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6.0),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isReady ? accentColor.withOpacity(0.05) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border(left: BorderSide(color: isReady ? const Color(0xFF10B981) : mutedColor.withOpacity(0.3), width: 3)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(isReady ? Remix.checkbox_circle_fill : Remix.loader_4_line, color: isReady ? const Color(0xFF10B981) : mutedColor, size: 14),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          (p.name ?? 'Unknown').toUpperCase(),
                                          style: TextStyle(fontSize: 11, fontWeight: isReady ? FontWeight.w700 : FontWeight.w500, color: isReady ? textColor : mutedColor, letterSpacing: 0.5),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            if (readyCount == memberIds.length && isApproved && isSyncing.value && !_isNavigatingToExam) {
                              _isNavigatingToExam = true;
                              WidgetsBinding.instance.addPostFrameCallback((_) async {
                                isSyncing.value = false;
                                stopParticipantSync();
                                if (currentStage.isMultiplayer == true) {
                                  final roomId = fullCurrentRoom.value?.id;
                                  if (roomId != null) {
                                    _isNavigatingToExam = false;
                                    _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                    return;
                                  }
                                }
                                await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                                _isNavigatingToExam = false;
                              });
                            }

                            return Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(8)),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: memberWidgets,
                                  ),
                                ),

                                if (!amIStillReady && amIPending) ...[
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF59E0B).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Remix.error_warning_fill, color: Color(0xFFF59E0B), size: 16),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                AppHelper.translate("pending_status_app_minimized_no_auto_pull"),
                                                style: const TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          width: double.infinity,
                                          height: 36,
                                          child: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFFF59E0B),
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                            ),
                                            onPressed: () => restartReadyStatus(),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                const Icon(Remix.refresh_line, size: 14),
                                                const SizedBox(width: 8),
                                                Text(AppHelper.translate("restart_to_ready"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                if (isLeader && amIStillReady && isApproved && readyCount < memberIds.length && !amIPending) ...[
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 40,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: accentColor,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      onPressed: () async {
                                        if (_isNavigatingToExam) return;
                                        _isNavigatingToExam = true;

                                        isSyncing.value = false;
                                        stopParticipantSync();

                                        await forceStartTeamMembers(memberIds, currentStage);

                                        if (currentStage.isMultiplayer == true) {
                                          final roomId = fullCurrentRoom.value?.id;
                                          if (roomId != null) {
                                            _isNavigatingToExam = false;
                                            _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                            return;
                                          }
                                        }
                                        await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                                        _isNavigatingToExam = false;
                                      },
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Remix.rocket_line, size: 16),
                                          const SizedBox(width: 8),
                                          Text(AppHelper.translate("force_deploy"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    AppHelper.translate('click_button_above_to_enter_first_leader_only'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 9, color: mutedColor),
                                  ),
                                ] else if (!isLeader && amIStillReady && isApproved && readyCount < memberIds.length && !amIPending) ...[
                                  const SizedBox(height: 16),
                                  Text(
                                    AppHelper.translate('waiting_for_leader_to_force_deploy_or_others_to_be_ready'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 10, color: mutedColor, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ],
                            );
                          }),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFE56A63),
                                side: BorderSide(color: const Color(0xFFE56A63).withOpacity(0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: () {
                                _cancelDeploymentSync(dialogCtx);
                              },
                              child: Text(AppHelper.translate("abort_deployment"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showArenaSyncDialog(BuildContext screenContext, CompetitionStageModel currentStage, String roomId, {BuildContext? previousDialogCtx}) {
    if (previousDialogCtx != null && Navigator.canPop(previousDialogCtx)) {
      Navigator.pop(previousDialogCtx);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      isSyncing.value = true;
    });

    showDialog(
      context: screenContext,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;

        final bgColor = isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC);
        final panelColor = isDark ? const Color(0xFF131B2F) : Colors.white;
        final accentColor = const Color(0xFFE56A63);
        final neonCyan = Theme.of(screenContext).primaryColor;
        final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
        final mutedColor = isDark ? Colors.white54 : Colors.black54;

        return PopScope(
          canPop: false,
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.85, end: 1.0),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) {
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Container(
                    width: 340,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accentColor.withOpacity(0.5), width: 1.5),
                      boxShadow: [
                        BoxShadow(color: accentColor.withOpacity(0.15), blurRadius: 30, spreadRadius: 5),
                        BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 20),
                      ],
                    ),
                    child: Obx(() {
                      final room = fullCurrentRoom.value;

                      if (room == null) {
                        return const SizedBox(
                          height: 200,
                          child: Center(child: CircularProgressIndicator(color: Color(0xFFE56A63))),
                        );
                      }

                      final isApproved = room.registrationStatus == RoomRegistrationStatus.approved;

                      if (room.status == RoomStatus.playing && isSyncing.value && !_isNavigatingToExam) {
                        _isNavigatingToExam = true;
                        WidgetsBinding.instance.addPostFrameCallback((_) async {
                          isSyncing.value = false;
                          await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                          _isNavigatingToExam = false;
                        });
                      }

                      final participants = room.participants ?? [];
                      final capacity = room.roomCapacity ?? 2;

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 80,
                                height: 80,
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(accentColor.withOpacity(0.7)),
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                height: 60,
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(neonCyan.withOpacity(0.4)),
                                  strokeWidth: 1,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accentColor.withOpacity(0.1),
                                ),
                                child: Icon(isApproved ? Remix.radar_line : Remix.lock_2_line, color: accentColor, size: 28),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Text(
                            room.registrationStatus == RoomRegistrationStatus.locked ? AppHelper.translate('awaiting_admin_approval') : AppHelper.translate('arena_matchmaking'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            room.registrationStatus == RoomRegistrationStatus.locked ? AppHelper.translate('arena_locked_waiting_for_committee_authorization') : AppHelper.translate('scanning_combat_grid'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10, color: room.registrationStatus == RoomRegistrationStatus.locked ? mutedColor : neonCyan, fontWeight: FontWeight.w700, letterSpacing: 1.0, height: 1.5),
                          ),
                          const SizedBox(height: 24),

                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: panelColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppHelper.translate('detected_entities'),
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: mutedColor, letterSpacing: 1.0),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: accentColor.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '${participants.length} / $capacity',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: accentColor),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                ...participants.map((p) {
                                  final isMe = p.participantId == currentParticipant.value?.id || (currentStageTeam != null && p.participantId == currentStageTeam!.teamId);
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8.0),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isMe ? neonCyan.withOpacity(0.05) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border(left: BorderSide(color: isMe ? neonCyan : mutedColor.withOpacity(0.3), width: 3)),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(currentStage.isTeamBased == true ? Remix.shield_star_fill : Remix.user_4_fill, color: isMe ? neonCyan : mutedColor, size: 14),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            (p.name ?? 'UNKNOWN').toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
                                              color: isMe ? neonCyan : textColor,
                                              letterSpacing: 0.5,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isMe)
                                          Text(
                                            AppHelper.translate("you_caps"),
                                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: neonCyan, letterSpacing: 1.0),
                                          ),
                                      ],
                                    ),
                                  );
                                }).toList(),

                                if (participants.length < capacity) ...[
                                  Container(
                                    margin: const EdgeInsets.only(top: 4.0),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: mutedColor)),
                                        const SizedBox(width: 10),
                                        Text(
                                          AppHelper.translate('awaiting_signal'),
                                          style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: mutedColor, letterSpacing: 0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          Obx(() {
                            final log = currentParticipant.value?.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);
                            final amIPending = log?.status == ParticipantStageStatus.pending;

                            if (amIPending) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Remix.error_warning_fill, color: Color(0xFFF59E0B), size: 16),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            AppHelper.translate("pending_status_app_minimized_no_auto_pull"),
                                            style: const TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 36,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFFF59E0B),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                        ),
                                        onPressed: () => restartReadyStatus(),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const Icon(Remix.refresh_line, size: 14),
                                            const SizedBox(width: 8),
                                            Text(AppHelper.translate("restart_to_ready"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          }),

                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accentColor,
                                side: BorderSide(color: accentColor.withOpacity(0.5)),
                                backgroundColor: accentColor.withOpacity(0.05),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: () {
                                _cancelDeploymentSync(dialogCtx);
                              },
                              child: Text(AppHelper.translate("abort_sequence"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _cancelDeploymentSync(BuildContext dialogCtx) async {
    stopParticipantSync();
    if (Navigator.canPop(dialogCtx)) Navigator.pop(dialogCtx);
    await forceCancelSync();
  }

  Future<void> _initializeExamAndNavigate(BuildContext screenContext, CompetitionStageModel currentStage, {BuildContext? dialogCtx}) async {
    try {
      final participant = currentParticipant.value!;
      final resultDocRef = dbRefs.competitionStageResultRef(competitionId, stageId).doc(userId);
      final participantDocRef = dbRefs.competitionParticipantRef(competitionId).doc(participant.id);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final resultSnap = await transaction.get(resultDocRef);
        final partSnap = await transaction.get(participantDocRef);

        if (!resultSnap.exists) {
          int calcTime = (currentStage.durationMinutes != null && currentStage.durationMinutes! > 0) ? currentStage.durationMinutes! * 60 : 120 * (currentStage.questionIds?.length ?? 10);
          transaction.set(resultDocRef, {
            'competitionId': competitionId,
            'stageId': stageId,
            'participantId': participant.id,
            'userId': userId,
            'startAt': FieldValue.serverTimestamp(),
            'totalTimeSeconds': calcTime,
            'remainingSeconds': calcTime,
            'status': 'playing',
            'questionIds': currentStage.questionIds ?? [],
            'answers': [],
            'suspiciousAttempts': 0,
            'isPaused': false,
            'totalMark': 0.0,
            'isPassed': false,

            // 🔹 RECORD DEVICE SAAT BARU MULAI
            'deviceId': currentDeviceId,
            'deviceInfo': currentDeviceInfo,
            'deviceLogs': [
              {
                'deviceId': currentDeviceId,
                'deviceInfo': currentDeviceInfo,
                'timestamp': Timestamp.now(),
              },
            ],

            if (_verifiedFaceProofUrl != null) 'faceVerificationUrls': [_verifiedFaceProofUrl],
          });
        } else {
          final resultModel = CompetitionStageResultModel.fromFirestore(resultSnap);
          final currentResultStatus = resultModel.status;

          if (currentResultStatus != StageResultStatus.submitted && currentResultStatus != StageResultStatus.auto_submitted && currentResultStatus != StageResultStatus.suspended) {
            Map<String, dynamic> updateData = {
              'status': 'playing',
              'isPaused': false,
              // 🔹 RECORD DEVICE SAAT RESUME (DITAMBAHKAN KE LOG ARRAY)
              'deviceId': currentDeviceId,
              'deviceInfo': currentDeviceInfo,
              'deviceLogs': FieldValue.arrayUnion([
                {
                  'deviceId': currentDeviceId,
                  'deviceInfo': currentDeviceInfo,
                  'timestamp': Timestamp.now(),
                },
              ]),
            };
            if (_verifiedFaceProofUrl != null) {
              updateData['faceVerificationUrls'] = FieldValue.arrayUnion([_verifiedFaceProofUrl]);
            }
            transaction.update(resultDocRef, updateData);
          }
        }

        final pData = CompetitionParticipantModel.fromFirestore(partSnap);
        List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
        final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);
        if (idx != -1) {
          updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.in_progress);
          transaction.update(participantDocRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
        }
      });

      if (dialogCtx != null && Navigator.canPop(dialogCtx)) {
        Navigator.pop(dialogCtx);
      }

      if (screenContext.mounted) {
        await AppRoutes.pushScreen(
          context: screenContext,
          child: CompetitionPlayerScreen(
            competitionId: competitionId,
            stageId: stageId,
          ),
          type: TransitionType.slideFromBottom,
        );
      }
    } catch (e) {
      debugPrint('Init exam error: $e');
      if (dialogCtx != null && Navigator.canPop(dialogCtx)) {
        Navigator.pop(dialogCtx);
      }
      if (screenContext.mounted) _showWarning(screenContext, AppHelper.translate('initialization_failed'), e.toString());
    }
  }

  void _showWarning(BuildContext context, String title, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = const Color(0xFFE56A63);

    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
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
                  Icon(Remix.error_warning_line, color: color, size: 40),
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
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);
  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: backgroundColor, child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _QuickMenuData {
  final String title;
  final IconData icon;
  final Color color;
  final String infoTitle;
  final String infoDesc;
  _QuickMenuData({required this.title, required this.icon, required this.color, required this.infoTitle, required this.infoDesc});
}

class _ArenaVSPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  _ArenaVSPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;

    final path = Path();
    const double cut = 16.0;

    path.moveTo(cut, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height - cut);
    path.lineTo(size.width - cut, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, cut);
    path.close();

    canvas.drawPath(path, paint);

    final borderPaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(path, borderPaint);

    final accentPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawLine(const Offset(cut, 0), const Offset(cut + 30, 0), accentPaint);
    canvas.drawLine(Offset(size.width - cut, size.height), Offset(size.width - cut - 30, size.height), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ResultCardBackgroundPainter extends CustomPainter {
  final Color color;
  final bool isDark;
  final Color cardBg;
  final Color borderColor;
  _ResultCardBackgroundPainter({required this.color, required this.isDark, required this.cardBg, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint basePaint = Paint()
      ..color = cardBg
      ..style = PaintingStyle.fill;
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(16));
    canvas.drawRRect(rrect, basePaint);

    final Paint fillPaint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fillPaint);

    final borderP = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderP);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ModernSoftCardPainter extends CustomPainter {
  final Color accentColor;
  final Color bgColor;
  final Color borderColor;
  final bool isDark;

  _ModernSoftCardPainter({
    required this.accentColor,
    required this.bgColor,
    required this.borderColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(12);
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), radius);

    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    final RRect accentRRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 16, 4, size.height - 32),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );

    final accentFill = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(accentRRect, accentFill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
