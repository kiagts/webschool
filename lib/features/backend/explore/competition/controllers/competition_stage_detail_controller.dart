import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_player_screen.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';

class CompetitionStageDetailController extends GetxController with WidgetsBindingObserver {
  final String competitionId;
  final String stageId;

  CompetitionStageDetailController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();

  // 🔹 Observables kompetisi induk & helper isCurrentUserAdmin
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

  final currentTime = Rxn<DateTime>();

  final syncingParticipants = <String, CompetitionParticipantModel>{}.obs;
  final List<StreamSubscription> _syncSubscriptions = [];

  // Master Subscriptions
  StreamSubscription? _stageSub;
  StreamSubscription? _participantSub;
  StreamSubscription? _teamStatusSub;
  StreamSubscription? _roomStatusSub;
  StreamSubscription? _combatantsSub;
  StreamSubscription? _resultSub;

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
    if (currentStage?.requirePreviousStage == true && currentStage?.prerequisiteStageId != null) {
      final previousStageLog = participant?.stageLogs?.firstWhereOrNull((log) => log.stageId == currentStage!.prerequisiteStageId);
      if (previousStageLog == null || previousStageLog.status != ParticipantStageStatus.passed) return true;
    }
    return false;
  }

  bool get canInteractWithStage {
    final participant = currentParticipant.value;
    if (participant == null) return false;
    if (participant.survivalStatus == SurvivalStatus.eliminated) return false;
    if (isLockedByPrerequisite) return false;
    return true;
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
    _stageSub?.cancel();
    _competitionSub?.cancel(); // 🔹 Batalkan subscription kompetisi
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
    await _syncInternetTime();

    // 1. Ambil data awal secara langsung (get) dan tunggu sampai selesai
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching initial stage detail: $e');
    }

    // 2. Jalankan listener untuk pembaruan realtime
    _listenToStageDetail();
    _listenToCompetition(); // 🔹 Dengarkan data kompetisi induk
    _listenToCurrentParticipant();
    _listenToCombatantsData();
    _listenToResultStatus();

    isLoading.value = false;
  }

  Future<void> _syncInternetTime() async {
    try {
      final time = await AppService.getInternetTime();
      currentTime.value = time ?? DateTime.now();
    } catch (e) {
      currentTime.value = DateTime.now();
    }
  }

  void _listenToCompetition() {
    _competitionSub?.cancel();
    _competitionSub = dbRefs.publicCompetitionRef.doc(competitionId).snapshots().listen((doc) {
      if (doc.exists) {
        competition.value = PublicCompetitionModel.fromFirestore(doc);
      } else {
        competition.value = null;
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
        currentStageResult.value = null;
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
        _listenToFullRoomData();
        _calculateDerivedCombatants();
      } else {
        currentParticipant.value = null;
      }
    }, onError: (e) => debugPrint('Error listening to participant data: $e'));
  }

  void _listenToFullTeamData() {
    _teamStatusSub?.cancel();
    final teamPointer = currentStageTeam;

    if (teamPointer == null || teamPointer.teamId == null) {
      fullCurrentTeam.value = null;
      _calculateDerivedCombatants();
      return;
    }

    _teamStatusSub = dbRefs.competitionTeamRef(competitionId, stageId).doc(teamPointer.teamId!).snapshots().listen((doc) {
      if (doc.exists) {
        var team = CompetitionTeamModel.fromFirestore(doc);
        fullCurrentTeam.value = team.copyWith(joinCode: team.joinCode);
      } else {
        fullCurrentTeam.value = null;
      }
      _calculateDerivedCombatants();
    }, onError: (e) => debugPrint('Error listening to full team data: $e'));
  }

  void _listenToFullRoomData() async {
    _roomStatusSub?.cancel();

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

    if (pointerRoomId != null && pointerRoomId.isNotEmpty) {
      _roomStatusSub = dbRefs.publicStageRoomRef(competitionId, stageId).doc(pointerRoomId).snapshots().listen((doc) {
        if (doc.exists) {
          final roomData = StageRoomModel.fromFirestore(doc);
          final entityId = isTeam ? fullCurrentTeam.value?.id : currentParticipant.value?.id;

          bool actuallyInRoom = roomData.participants?.any((p) => p.participantId == entityId) ?? false;

          if (actuallyInRoom) {
            fullCurrentRoom.value = roomData;
          } else {
            fullCurrentRoom.value = null;
          }
        } else {
          fullCurrentRoom.value = null;
        }
        _calculateDerivedCombatants();
      }, onError: (e) => debugPrint('Error validating room data: $e'));
    } else {
      fullCurrentRoom.value = null;
      _calculateDerivedCombatants();
    }
  }

  void _listenToCombatantsData() {
    _combatantsSub?.cancel();

    _combatantsSub = dbRefs.competitionParticipantRef(competitionId).snapshots().listen((participantsSnap) {
      try {
        List<CompetitionParticipantModel> allParticipants = participantsSnap.docs.map((doc) => CompetitionParticipantModel.fromFirestore(doc)).toList();
        allStageParticipants.value = allParticipants;

        _calculateDerivedCombatants();
      } catch (e) {
        debugPrint('Error fetching combatants data within listener: $e');
      }
    }, onError: (e) => debugPrint('Error listening to all combatants: $e'));
  }

  Future<void> _calculateDerivedCombatants() async {
    try {
      final isTeamBased = stage.value?.isTeamBased ?? false;
      final isMultiplayer = stage.value?.isMultiplayer ?? false;

      final currentUser = currentParticipant.value;
      final userTeam = currentStageTeam;
      final currentRoomId = fullCurrentRoom.value?.id;

      final allParticipants = allStageParticipants.toList();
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
        myTeamMembers.value = myMembers..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));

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
        myTeamMembers.clear();
        myCurrentScore.value = userStageLog?.score ?? 0.0;
      }

      if (isMultiplayer && currentRoomId != null && currentRoomId.isNotEmpty) {
        final roomDoc = await dbRefs.publicStageRoomRef(competitionId, stageId).doc(currentRoomId).get();
        if (roomDoc.exists) {
          final data = roomDoc.data() as Map<String, dynamic>;
          final participantsList = data['participants'] as List<dynamic>? ?? [];

          final myEntityId = isTeamBased ? userTeam?.teamId : currentUser?.id;
          final scoringMethod = stage.value?.teamScoringMethod ?? TeamScoringMethod.average;

          List<CompetitionParticipantModel> opponents = [];

          for (var pData in participantsList) {
            final pMap = pData as Map<String, dynamic>;
            final entityId = pMap['participant_id'] as String?;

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
                  userId: pMap['user_id'] as String?,
                  name: pMap['name'] as String?,
                  avatarUrl: pMap['avatar_url'] as String?,
                  schoolName: pMap['school_name'] as String?,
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
                    userId: pMap['user_id'] as String?,
                    name: pMap['name'] as String?,
                    avatarUrl: pMap['avatar_url'] as String?,
                    schoolName: pMap['school_name'] as String?,
                    accumulativeScore: 0.0,
                  ),
                );
              }
            }
          }
          myRoomOpponents.value = opponents..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        } else {
          myRoomOpponents.clear();
        }
      } else {
        myRoomOpponents.clear();
      }
    } catch (e) {
      debugPrint('Error in _calculateDerivedCombatants: $e');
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

  Future<void> startExecution(BuildContext context) async {
    if (isStarting.value) return;

    if (!canInteractWithStage) {
      _showWarning(context, AppHelper.translate("access_denied"), AppHelper.translate('auth_denied_no_deployment_right'));
      return;
    }

    isStarting.value = true;

    try {
      final participant = currentParticipant.value!;
      final currentStage = stage.value!;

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
        return;
      }
      if (end != null && now.isAfter(end)) {
        _showWarning(context, AppHelper.translate('mission_expired'), AppHelper.translate('operation_time_window_closed'));
        return;
      }

      final existingLog = participant.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);

      if (existingLog != null && existingLog.status == ParticipantStageStatus.in_progress) {
        final resultDocExists = currentStageResult.value != null;
        if (resultDocExists) {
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
            return;
          }
        }
      }

      if (currentStage.isTeamBased == true) {
        if (currentStage.teamAssignmentMethod == TeamAssignmentMethod.self_select) {
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            _showWarning(context, AppHelper.translate('deployment_blocked'), AppHelper.translate('mission_requires_squad_formation'));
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
        final activeTeamId = currentTeam?.teamId ?? autoTeamId;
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

                            if (readyCount == memberIds.length && isApproved && isSyncing.value) {
                              WidgetsBinding.instance.addPostFrameCallback((_) async {
                                isSyncing.value = false;
                                stopParticipantSync();
                                if (currentStage.isMultiplayer == true) {
                                  final roomId = fullCurrentRoom.value?.id;
                                  if (roomId != null) {
                                    _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                  }
                                } else {
                                  await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                                }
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
                                        isSyncing.value = false;
                                        stopParticipantSync();

                                        await forceStartTeamMembers(memberIds, currentStage);

                                        if (currentStage.isMultiplayer == true) {
                                          final roomId = fullCurrentRoom.value?.id;
                                          if (roomId != null) {
                                            _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                          }
                                        } else {
                                          await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                                        }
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

                      if (room.status == RoomStatus.playing && isSyncing.value) {
                        WidgetsBinding.instance.addPostFrameCallback((_) async {
                          isSyncing.value = false;
                          await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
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
          int calcTime = 120 * (currentStage.questionIds?.length ?? 10);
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
          });
        } else {
          final resultModel = CompetitionStageResultModel.fromFirestore(resultSnap);
          final currentResultStatus = resultModel.status;

          if (currentResultStatus != StageResultStatus.submitted && currentResultStatus != StageResultStatus.auto_submitted && currentResultStatus != StageResultStatus.suspended) {
            transaction.update(resultDocRef, {'status': 'playing', 'isPaused': false});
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
