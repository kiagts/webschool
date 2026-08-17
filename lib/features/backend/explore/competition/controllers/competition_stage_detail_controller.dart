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
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_player_screen.dart';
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

  final fullCurrentTeam = Rxn<CompetitionTeamModel>();
  final fullCurrentRoom = Rxn<StageRoomModel>(); // 🔹 VAR BARU UNTUK VALIDASI ARENA

  final allStageParticipants = RxList<CompetitionParticipantModel>([]);
  final myTeamMembers = RxList<CompetitionParticipantModel>([]);
  final myRoomOpponents = RxList<CompetitionParticipantModel>([]);
  final myCurrentScore = 0.0.obs;

  final isLoading = true.obs;
  final isStarting = false.obs;
  final isSyncing = false.obs;

  final currentTime = Rxn<DateTime>();

  // --- STREAMING & SYNC VARIABLES ---
  final syncingParticipants = <String, CompetitionParticipantModel>{}.obs;
  final List<StreamSubscription> _syncSubscriptions = [];

  StreamSubscription? _teamStatusSub; // 🔹 STREAM UNTUK REAL-TIME APPROVAL SQUAD
  StreamSubscription? _roomStatusSub; // 🔹 STREAM UNTUK REAL-TIME APPROVAL ARENA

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

  ParticipantTeamModel? get currentStageTeam => currentParticipant.value?.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
  ParticipantRoomModel? get currentStageRoom => currentParticipant.value?.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
  ParticipantStageLogModel? get userStageLog => currentParticipant.value?.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _initializeData();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _teamStatusSub?.cancel(); // 🔹 BERSIHKAN STREAM
    _roomStatusSub?.cancel(); // 🔹 BERSIHKAN STREAM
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

    isSyncing.value = true;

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
      await fetchCurrentParticipant();
    } catch (e) {
      debugPrint('Restart ready status error: $e');
    }
  }

  Future<void> forceCancelSync() async {
    if (!isSyncing.value) return;

    isSyncing.value = false;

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
      await fetchCurrentParticipant();
    } catch (e) {
      debugPrint('Force cancel sync error: $e');
    }
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await Future.wait([
      fetchStageDetail(),
      fetchCurrentParticipant(),
      _syncInternetTime(),
    ]);

    await fetchFullTeamData();
    await fetchFullRoomData();
    await fetchCombatantsData();
    _listenToApprovalStatus(); // 🔹 AKTIFKAN DETEKSI REAL-TIME APPROVAL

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

  Future<void> fetchStageDetail() async {
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) stage.value = CompetitionStageModel.fromFirestore(doc);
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

  Future<void> fetchFullTeamData() async {
    final teamPointer = currentStageTeam;
    if (teamPointer == null || teamPointer.teamId == null) {
      fullCurrentTeam.value = null;
      return;
    }
    try {
      final doc = await dbRefs.competitionTeamRef(competitionId, stageId).doc(teamPointer.teamId!).get();
      if (doc.exists) {
        var team = CompetitionTeamModel.fromFirestore(doc);
        fullCurrentTeam.value = team.copyWith(joinCode: team.joinCode);
      }
    } catch (e) {
      debugPrint('Error fetching full team data: $e');
    }
  }

  Future<void> fetchFullRoomData() async {
    final roomPointer = currentStageRoom;
    if (roomPointer == null || roomPointer.roomId == null || roomPointer.roomId!.isEmpty) {
      fullCurrentRoom.value = null;
      return;
    }
    try {
      final doc = await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomPointer.roomId!).get();
      if (doc.exists) {
        fullCurrentRoom.value = StageRoomModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching full room data: $e');
    }
  }

  // 🔹 FUNGSI STREAM UNTUK MEMANTAU APPROVAL ADMIN SECARA REAL-TIME
  void _listenToApprovalStatus() {
    _teamStatusSub?.cancel();
    _roomStatusSub?.cancel();

    final teamId = currentStageTeam?.teamId;
    if (teamId != null && teamId.isNotEmpty) {
      _teamStatusSub = dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId).snapshots().listen((doc) {
        if (doc.exists) {
          fullCurrentTeam.value = CompetitionTeamModel.fromFirestore(doc);
        }
      });
    }

    final roomId = currentStageRoom?.roomId;
    if (roomId != null && roomId.isNotEmpty) {
      _roomStatusSub = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).snapshots().listen((doc) {
        if (doc.exists) {
          fullCurrentRoom.value = StageRoomModel.fromFirestore(doc);
        }
      });
    }
  }

  Future<void> fetchCombatantsData() async {
    try {
      final isTeamBased = stage.value?.isTeamBased ?? false;
      final isMultiplayer = stage.value?.isMultiplayer ?? false;

      final currentUser = currentParticipant.value;
      final userTeam = currentStageTeam;
      final currentRoom = currentStageRoom;

      final participantsSnap = await dbRefs.competitionParticipantRef(competitionId).get();
      List<CompetitionParticipantModel> allParticipants = participantsSnap.docs.map((doc) => CompetitionParticipantModel.fromFirestore(doc)).toList();
      allStageParticipants.value = allParticipants;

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

        final teamDoc = await dbRefs.competitionTeamRef(competitionId, stageId).doc(userTeam!.teamId!).get();
        if (teamDoc.exists) {
          final team = CompetitionTeamModel.fromFirestore(teamDoc);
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
            myCurrentScore.value = team.accumulativeScore ?? 0.0;
          }
        }
      } else {
        myCurrentScore.value = userStageLog?.score ?? 0.0;
      }

      myRoomOpponents.clear();
      if (isMultiplayer && currentRoom?.roomId != null && currentRoom!.roomId!.isNotEmpty) {
        final roomDoc = await dbRefs.publicStageRoomRef(competitionId, stageId).doc(currentRoom.roomId).get();
        if (roomDoc.exists) {
          final data = roomDoc.data() as Map<String, dynamic>;
          final participantsList = data['participants'] as List<dynamic>? ?? [];

          final myEntityId = isTeamBased ? userTeam?.teamId : currentUser?.id;

          myRoomOpponents.value =
              participantsList
                  .map((pData) {
                    final pMap = pData as Map<String, dynamic>;
                    return CompetitionParticipantModel(
                      id: pMap['participant_id'] as String?,
                      userId: pMap['user_id'] as String?,
                      name: pMap['name'] as String?,
                      avatarUrl: pMap['avatar_url'] as String?,
                      schoolName: pMap['school_name'] as String?,
                      accumulativeScore: (pMap['score'] as num?)?.toDouble() ?? 0.0,
                    );
                  })
                  .where((p) => p.id != myEntityId)
                  .toList()
                ..sort((a, b) => (b.accumulativeScore ?? 0.0).compareTo(a.accumulativeScore ?? 0.0));
        }
      }
    } catch (e) {
      debugPrint('Error fetching combatants data: $e');
    }
  }

  Future<void> startExecution(BuildContext context) async {
    if (isStarting.value) return;

    if (!canInteractWithStage) {
      _showWarning(context, 'Access Denied', 'Otorisasi ditolak. Anda tidak berhak melakukan deployment di operasi ini.');
      return;
    }

    isStarting.value = true;

    try {
      final participant = currentParticipant.value!;
      final currentStage = stage.value!;

      final currentRoom = currentStageRoom;
      final currentTeam = currentStageTeam;

      // 🔹 LAPIS KE-2 KEAMANAN (HARD-BLOCK): Cegah spoofing jika belum di-approve
      if (currentStage.isTeamBased == true && currentTeam != null && currentTeam.teamId != null && currentTeam.teamId!.isNotEmpty) {
        if (fullCurrentTeam.value != null && fullCurrentTeam.value!.registrationStatus != TeamRegistrationStatus.approved) {
          _showWarning(context, 'Deployment Blocked', 'Otorisasi ditolak. Skuad/Regu Anda belum disetujui (APPROVED) oleh panitia.');
          isStarting.value = false;
          return;
        }
      }

      if (currentStage.isMultiplayer == true && currentRoom != null && currentRoom.roomId != null && currentRoom.roomId!.isNotEmpty) {
        if (fullCurrentRoom.value != null && fullCurrentRoom.value!.registrationStatus != RoomRegistrationStatus.approved) {
          _showWarning(context, 'Deployment Blocked', 'Otorisasi ditolak. Arena pertempuran belum disetujui (APPROVED) oleh panitia.');
          isStarting.value = false;
          return;
        }
      }

      await _syncInternetTime();
      final now = currentTime.value ?? DateTime.now();
      final start = currentStage.startDate?.toDate();
      final end = currentStage.endDate?.toDate();

      if (start != null && now.isBefore(start)) {
        _showWarning(context, 'Mission Restricted', 'Terminal misi ini belum diotorisasi untuk dibuka.');
        return;
      }
      if (end != null && now.isAfter(end)) {
        _showWarning(context, 'Mission Expired', 'Jendela waktu pengerjaan untuk operasi ini telah ditutup.');
        return;
      }

      final existingLog = participant.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);

      if (existingLog != null && existingLog.status == ParticipantStageStatus.in_progress) {
        isStarting.value = false;
        await AppRoutes.pushScreen(
          context: context,
          child: CompetitionPlayerScreen(competitionId: competitionId, stageId: stageId),
          type: TransitionType.slideFromBottom,
        );
        return;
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
        if (currentRoom == null || currentRoom.roomId == null || currentRoom.roomId!.isEmpty) {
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
            _showWarning(context, 'Arena Penuh', 'Kapasitas maksimal Arena untuk tahap ini telah tercapai ($maxRooms ruangan). Silakan tunggu ronde berikutnya.');
            return;
          }
        }
      }

      if (currentStage.isTeamBased == true) {
        if (currentStage.teamAssignmentMethod == TeamAssignmentMethod.self_select) {
          if (currentTeam == null || currentTeam.teamId == null || currentTeam.teamId!.isEmpty) {
            _showWarning(context, 'Deployment Blocked', 'Misi ini mewajibkan formasi regu. Silakan bergabung atau buat tim terlebih dahulu melalui panel SQUAD STATUS.');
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
        if (!partSnap.exists) throw Exception('Sistem gagal memverifikasi identitas profil peserta Anda.');
        final pData = CompetitionParticipantModel.fromFirestore(partSnap);

        if (pData.survivalStatus == SurvivalStatus.eliminated) {
          throw Exception('Akses ditolak. Anda telah tereliminasi secara global.');
        }

        final currentLog = pData.stageLogs?.firstWhereOrNull((log) => log.stageId == stageId);
        if (currentLog != null && (currentLog.status == ParticipantStageStatus.passed || currentLog.status == ParticipantStageStatus.failed || currentLog.status == ParticipantStageStatus.eliminated || currentLog.status == ParticipantStageStatus.waiting)) {
          throw Exception('Operasi diblokir. Anda sudah menyelesaikan sesi pada terminal misi ini.');
        }

        String? finalRoomName;

        if (currentStage.isMultiplayer == true) {
          if (currentStage.roomAssignmentMethod == RoomAssignmentMethod.self_select) {
            final checkRoom = pData.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
            if (checkRoom == null || checkRoom.roomId == null || checkRoom.roomId!.isEmpty) {
              throw Exception('Misi ini mewajibkan Anda untuk memasuki Arena secara mandiri. Silakan join/buat Arena pada panel ARENA STATUS.');
            }
          } else if (requiresAutoMatchmaking && targetRoomIdToJoin != null) {
            final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(targetRoomIdToJoin);
            final isTeamBased = currentStage.isTeamBased ?? false;
            final capacityLimit = currentStage.roomCapacity ?? (isTeamBased ? 2 : 10);

            String entityId = pData.id ?? '';
            String entityName = pData.name ?? 'Unknown Operative';
            String? entityAvatar = pData.avatarUrl;
            String? entitySchool = pData.schoolName;

            if (isTeamBased) {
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

              final newRoom = StageRoomModel(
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
                    userId: isTeamBased ? null : pData.userId,
                    name: entityName,
                    avatarUrl: entityAvatar,
                    schoolName: entitySchool,
                    score: 0.0,
                    status: RoomParticipantStatus.ready,
                  ),
                ],
                createdAt: Timestamp.now(),
              );
              transaction.set(roomRef, newRoom.toFirestore());
            } else {
              final roomDoc = await transaction.get(roomRef);
              if (roomDoc.exists) {
                final roomData = StageRoomModel.fromFirestore(roomDoc);
                finalRoomName = roomData.roomName;

                if (roomData.registrationStatus == RoomRegistrationStatus.locked || roomData.registrationStatus == RoomRegistrationStatus.approved) {
                  throw Exception('Arena $targetRoomIdToJoin sudah dikunci secara otomatis atau oleh Admin. Harap deploy ulang untuk matchmaking baru.');
                }

                final currentParticipants = roomData.participants ?? [];
                if (!currentParticipants.any((cp) => cp.participantId == entityId)) {
                  currentParticipants.add(
                    RoomParticipantSnapshot(
                      participantId: entityId,
                      userId: isTeamBased ? null : pData.userId,
                      name: entityName,
                      avatarUrl: entityAvatar,
                      schoolName: entitySchool,
                      score: 0.0,
                      status: RoomParticipantStatus.ready,
                    ),
                  );
                }

                final isFull = currentParticipants.length >= capacityLimit;
                transaction.update(roomRef, {
                  'participants': currentParticipants.map((e) => e.toMap()).toList(),
                  'registration_status': isFull ? StageRoomModel.roomRegistrationStatusString(RoomRegistrationStatus.locked) : StageRoomModel.roomRegistrationStatusString(RoomRegistrationStatus.open),
                });
              }
            }
          }
        }

        if (newTeamDocRef != null && autoTeamId != null && autoTeamName != null) {
          transaction.set(newTeamDocRef, {
            'stage_id': stageId,
            'name': autoTeamName,
            'leader_id': participant.id,
            'member_ids': [participant.id],
            'accumulative_score': 0.0,
            'max_members': currentStage.teamSize ?? 5,
            'registration_status': 'open',
            'created_at': FieldValue.serverTimestamp(),
          });
        }

        List<Map<String, dynamic>> updatedRoomsMap = [];
        if (targetRoomIdToJoin != null) {
          List<ParticipantRoomModel> updatedRooms = List.from(pData.assignedRooms ?? []);
          final rIdx = updatedRooms.indexWhere((r) => r.stageId == stageId);
          if (rIdx != -1) {
            updatedRooms[rIdx] = ParticipantRoomModel(stageId: stageId, roomId: targetRoomIdToJoin, roomName: finalRoomName, roomRegistrationCode: targetRoomIdToJoin);
          } else {
            updatedRooms.add(ParticipantRoomModel(stageId: stageId, roomId: targetRoomIdToJoin, roomName: finalRoomName, roomRegistrationCode: targetRoomIdToJoin));
          }
          updatedRoomsMap = updatedRooms.map((e) => e.toMap()).toList();
        }

        final targetStatus = (currentStage.isTeamBased == true || currentStage.isMultiplayer == true) ? ParticipantStageStatus.ready : ParticipantStageStatus.in_progress;
        List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
        final idx = updatedLogs.indexWhere((log) => log.stageId == stageId);

        if (idx != -1) {
          updatedLogs[idx] = updatedLogs[idx].copyWith(status: targetStatus);
        } else {
          updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: targetStatus));
        }

        Map<String, dynamic> updateData = {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()};
        if (updatedTeamsMap.isNotEmpty) updateData['assigned_teams'] = updatedTeamsMap;
        if (updatedRoomsMap.isNotEmpty) updateData['assigned_rooms'] = updatedRoomsMap;

        transaction.update(participantDocRef, updateData);
      });

      if (context.mounted) {
        await fetchCurrentParticipant();
        await fetchFullTeamData();
        await fetchFullRoomData();
        _listenToApprovalStatus(); // 🔹 Update Stream jika ada regu/arena baru ter-generate

        if (currentStage.isTeamBased == true) {
          _showTeamSyncDialog(context, currentStage);
        } else if (currentStage.isMultiplayer == true) {
          final finalRoomId = currentStageRoom?.roomId;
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
        _showWarning(context, 'Deployment Failed', e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isStarting.value = false;
    }
  }

  void _showTeamSyncDialog(BuildContext screenContext, CompetitionStageModel currentStage) {
    final team = fullCurrentTeam.value;
    if (team == null || team.memberIds == null || team.memberIds!.isEmpty) {
      if (currentStage.isMultiplayer == true) {
        _showArenaSyncDialog(screenContext, currentStage, currentStageRoom!.roomId!);
      } else {
        _initializeExamAndNavigate(screenContext, currentStage);
      }
      return;
    }

    final memberIds = team.memberIds!;
    isSyncing.value = true;

    startParticipantSync(memberIds);

    showDialog(
      context: screenContext,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;

        final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
        final panelColor = isDark ? const Color(0xFF1E293B) : Colors.white;
        final accentColor = const Color(0xFF6A82FB);
        final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
        final mutedColor = isDark ? Colors.white54 : Colors.black54;

        return PopScope(
          canPop: false,
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.9, end: 1.0),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: StreamBuilder<DocumentSnapshot>(
                  stream: dbRefs.competitionTeamRef(competitionId, stageId).doc(team.id).snapshots(),
                  builder: (teamCtx, teamSnap) {
                    if (!teamSnap.hasData || !teamSnap.data!.exists) {
                      return Container(
                        width: 320,
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(16)),
                        child: const Center(child: CircularProgressIndicator(color: Color(0xFF6A82FB))),
                      );
                    }

                    final teamData = CompetitionTeamModel.fromFirestore(teamSnap.data!);
                    final isApproved = teamData.registrationStatus == TeamRegistrationStatus.approved;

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
                            isApproved ? 'SQUAD SYNCHRONIZATION' : 'AWAITING ADMIN APPROVAL',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: textColor, letterSpacing: 1.0),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isApproved ? 'Menunggu konfirmasi deployment dari seluruh personel regu...' : 'Regu Anda telah terbentuk. Menunggu otorisasi panitia sebelum bertempur.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10, color: mutedColor, height: 1.5),
                          ),
                          const SizedBox(height: 24),

                          Obx(() {
                            if (syncingParticipants.isEmpty) {
                              return const SizedBox(
                                height: 80,
                                child: Center(
                                  child: Text("ESTABLISHING LINK...", style: TextStyle(color: Colors.grey, fontSize: 10)),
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
                                stopParticipantSync();
                                if (currentStage.isMultiplayer == true) {
                                  final roomId = currentStageRoom?.roomId;
                                  if (roomId != null) {
                                    _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                  }
                                } else {
                                  isSyncing.value = false;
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
                                        const Row(
                                          children: [
                                            Icon(Remix.error_warning_fill, color: Color(0xFFF59E0B), size: 16),
                                            SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                "Sistem mendeteksi Anda meminimize aplikasi. Status berubah menjadi PENDING.",
                                                style: TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600),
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
                                            child: const Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Remix.refresh_line, size: 14),
                                                SizedBox(width: 8),
                                                Text('RESTART TO READY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                if (amIStillReady && isApproved && readyCount < memberIds.length && !amIPending) ...[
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
                                        stopParticipantSync();
                                        if (currentStage.isMultiplayer == true) {
                                          final roomId = currentStageRoom?.roomId;
                                          if (roomId != null) {
                                            _showArenaSyncDialog(screenContext, currentStage, roomId, previousDialogCtx: dialogCtx);
                                          }
                                        } else {
                                          isSyncing.value = false;
                                          await _initializeExamAndNavigate(screenContext, currentStage, dialogCtx: dialogCtx);
                                        }
                                      },
                                      child: const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Remix.rocket_line, size: 16),
                                          SizedBox(width: 8),
                                          Text('FORCE DEPLOY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Klik tombol di atas untuk masuk duluan jika ada rekan yang belum siap.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 9, color: mutedColor),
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
                              child: const Text('ABORT DEPLOYMENT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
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

    isSyncing.value = true;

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
                  child: StreamBuilder<DocumentSnapshot>(
                    stream: dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).snapshots(),
                    builder: (streamCtx, snapshot) {
                      if (!snapshot.hasData || !snapshot.data!.exists) {
                        return const SizedBox(
                          height: 200,
                          child: Center(child: CircularProgressIndicator(color: Color(0xFFE56A63))),
                        );
                      }

                      final room = StageRoomModel.fromFirestore(snapshot.data!);
                      final isApproved = room.registrationStatus == RoomRegistrationStatus.approved;

                      // 🔹 PERBAIKAN: Hapus 'isApproved' dari trigger masuk ujian.
                      // User HANYA ditarik ke dalam jika status benar-benar 'playing'.
                      if (room.status == RoomStatus.playing && isSyncing.value) {
                        isSyncing.value = false;
                        WidgetsBinding.instance.addPostFrameCallback((_) async {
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
                            room.registrationStatus == RoomRegistrationStatus.locked ? 'AWAITING ADMIN APPROVAL' : 'ARENA MATCHMAKING',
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
                            room.registrationStatus == RoomRegistrationStatus.locked ? 'Arena terkunci. Menunggu otorisasi panitia untuk memulai pertempuran...' : 'SCANNING COMBAT GRID...',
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
                                      'DETECTED ENTITIES',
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
                                            'YOU',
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
                                          'AWAITING SIGNAL...',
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
                                    const Row(
                                      children: [
                                        Icon(Remix.error_warning_fill, color: Color(0xFFF59E0B), size: 16),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            "Status PENDING: Aplikasi di-minimize. Anda tidak akan ditarik ke dalam pertempuran otomatis.",
                                            style: TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600),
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
                                        child: const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Remix.refresh_line, size: 14),
                                            SizedBox(width: 8),
                                            Text('RESTART TO READY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.0)),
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
                              child: const Text('ABORT SEQUENCE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                            ),
                          ),
                        ],
                      );
                    },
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
      final oldLogStatus = userStageLog?.status;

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
          transaction.update(resultDocRef, {'status': 'playing', 'isPaused': false});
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

        await _evaluatePostExecution(screenContext, oldLogStatus);
      }
    } catch (e) {
      debugPrint('Init exam error: $e');
      if (dialogCtx != null && Navigator.canPop(dialogCtx)) {
        Navigator.pop(dialogCtx);
      }
      if (screenContext.mounted) _showWarning(screenContext, 'Initialization Failed', e.toString());
    }
  }

  Future<void> _evaluatePostExecution(BuildContext context, ParticipantStageStatus? oldLogStatus) async {
    await fetchCurrentParticipant();
    await fetchCombatantsData();

    final newLog = userStageLog;
    if (newLog != null && newLog.status != oldLogStatus) {
      final status = newLog.status;
      if (status == ParticipantStageStatus.passed || status == ParticipantStageStatus.failed) {
        final isPassed = (status == ParticipantStageStatus.passed);
        final score = newLog.score ?? 0.0;
        if (context.mounted) {
          _showPostExecutionFeedback(context, isPassed, score);
        }
      }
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

  void _showPostExecutionFeedback(BuildContext context, bool isPassed, double score) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isPassed ? const Color(0xFF10B981) : const Color(0xFFE56A63);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: color.withOpacity(0.5), width: 1.5),
              boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 40, spreadRadius: 5)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(isPassed ? Remix.medal_fill : Remix.skull_2_fill, color: color, size: 48),
                ),
                const SizedBox(height: 24),
                Text(
                  isPassed ? 'MISSION ACCOMPLISHED' : 'MISSION FAILED',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.3),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Data extraction complete. Your combat result is finalized.',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$score PTS',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color, letterSpacing: 1.0),
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('ACKNOWLEDGE', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0)),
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
