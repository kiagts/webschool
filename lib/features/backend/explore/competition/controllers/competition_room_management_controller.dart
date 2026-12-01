import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart'; // IMPORT DITAMBAHKAN

import 'dart:math';

class CompetitionRoomManagementController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionRoomManagementController({
    required this.competitionId,
    required this.stageId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  final stage = Rxn<CompetitionStageModel>();

  // State UI
  final searchQuery = ''.obs;
  final selectedFilter = 'ALL'.obs;
  final isAutoAssign = false.obs;

  final participantsMap = <String, CompetitionParticipantModel>{}.obs;
  final teamsMap = <String, CompetitionTeamModel>{}.obs;

  @override
  void onInit() {
    super.onInit();
    _fetchStage();
    _listenToTeams();
    _listenToParticipants();
  }

  Future<void> _fetchStage() async {
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) {
        stage.value = CompetitionStageModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error fetching stage: $e');
    }
  }

  Future<void> _listenToTeams() async {
    try {
      dbRefs.competitionTeamRef(competitionId, stageId).snapshots().listen((snapshot) {
        final map = <String, CompetitionTeamModel>{};
        for (var doc in snapshot.docs) {
          final t = CompetitionTeamModel.fromFirestore(doc);
          if (t.id != null) map[t.id!] = t;
        }
        teamsMap.value = map;
      });
    } catch (e) {
      debugPrint('Error listening to teams: $e');
    }
  }

  Future<void> _listenToParticipants() async {
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (!stageDoc.exists) return;

      final currentStage = CompetitionStageModel.fromFirestore(stageDoc);
      final bool requirePrev = currentStage.requirePreviousStage ?? false;
      final String? prevStageId = currentStage.prerequisiteStageId;

      dbRefs.competitionParticipantRef(competitionId).snapshots().listen((snapshot) {
        final map = <String, CompetitionParticipantModel>{};

        for (var doc in snapshot.docs) {
          final p = CompetitionParticipantModel.fromFirestore(doc);

          if (p.survivalStatus != SurvivalStatus.alive) continue;

          if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
            final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
            if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) {
              continue;
            }
          }

          if (p.id != null) map[p.id!] = p;
        }
        participantsMap.value = map;
      });
    } catch (e) {
      debugPrint('Error listening to participants: $e');
    }
  }

  Stream<List<StageRoomModel>> getRoomsStream() {
    return dbRefs.publicStageRoomRef(competitionId, stageId).snapshots().map((snapshot) {
      final rooms = snapshot.docs.map((doc) => StageRoomModel.fromFirestore(doc)).toList();
      rooms.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });
      return rooms;
    });
  }

  List<CompetitionTeamModel> get unassignedTeams {
    return teamsMap.values.where((t) {
      if (t.registrationStatus != TeamRegistrationStatus.approved) return false;
      final leader = participantsMap[t.leaderId];
      final roomLog = leader?.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
      return roomLog == null || roomLog.roomId == null || roomLog.roomId!.isEmpty;
    }).toList();
  }

  List<CompetitionParticipantModel> get unassignedSoloParticipants {
    return participantsMap.values.where((p) {
      final roomLog = p.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
      return roomLog == null || roomLog.roomId == null || roomLog.roomId!.isEmpty;
    }).toList();
  }

  Future<void> updateRoomRegistrationStatus(BuildContext context, String roomId, RoomRegistrationStatus newStatus) async {
    isLoading.value = true;
    try {
      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).update({
        'registration_status': StageRoomModel.roomRegistrationStatusString(newStatus),
      });

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('arena_access_changed_to', args: [newStatus.name.toUpperCase()]));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 FUNGSI BARU UNTUK MERUBAH STATUS PERMAINAN ARENA
  Future<void> updateRoomStatus(BuildContext context, String roomId, RoomStatus newStatus) async {
    isLoading.value = true;
    try {
      final updateData = <String, dynamic>{
        'status': StageRoomModel.roomStatusString(newStatus),
      };

      // Rekam jejak waktu otomatis
      if (newStatus == RoomStatus.playing) {
        updateData['started_at'] = FieldValue.serverTimestamp();
      } else if (newStatus == RoomStatus.finished) {
        updateData['ended_at'] = FieldValue.serverTimestamp();
      }

      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).update(updateData);

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('battle_status_changed_to', args: [newStatus.name.toUpperCase()]));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> batchApproveRooms(BuildContext context) async {
    isLoading.value = true;
    try {
      final firestore = FirebaseFirestore.instance;
      WriteBatch batch = firestore.batch();
      int operationCount = 0;

      Future<void> commitBatch() async {
        if (operationCount > 0) {
          await batch.commit();
          batch = firestore.batch();
          operationCount = 0;
        }
      }

      final roomsQuery = await dbRefs.publicStageRoomRef(competitionId, stageId).get();
      int totalUpdated = 0;

      for (var doc in roomsQuery.docs) {
        final room = StageRoomModel.fromFirestore(doc);
        if (room.registrationStatus != RoomRegistrationStatus.approved) {
          batch.update(doc.reference, {'registration_status': StageRoomModel.roomRegistrationStatusString(RoomRegistrationStatus.approved)});
          operationCount++;
          totalUpdated++;
          if (operationCount >= 490) await commitBatch();
        }
      }

      await commitBatch();

      if (context.mounted) {
        if (totalUpdated > 0) {
          AppSnackbar.success(context, AppHelper.translate('arena_successfully_approved', args: [totalUpdated.toString()]));
        } else {
          AppSnackbar.success(context, AppHelper.translate('all_arenas_already_approved'));
        }
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_batch_approve', args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteRoom(BuildContext context, StageRoomModel room) async {
    isLoading.value = true;
    try {
      final participants = room.participants ?? [];
      final isTeamBased = stage.value?.isTeamBased ?? false;

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        List<DocumentReference> refsToUpdate = [];

        for (var rp in participants) {
          if (isTeamBased) {
            final tModel = teamsMap[rp.participantId];
            if (tModel != null && tModel.memberIds != null) {
              for (var mId in tModel.memberIds!) {
                refsToUpdate.add(dbRefs.competitionParticipantRef(competitionId).doc(mId));
              }
            }
          } else {
            refsToUpdate.add(dbRefs.competitionParticipantRef(competitionId).doc(rp.participantId!));
          }
        }

        refsToUpdate = refsToUpdate.toSet().toList();
        final snapshots = await Future.wait(refsToUpdate.map((ref) => transaction.get(ref)));

        for (int i = 0; i < snapshots.length; i++) {
          final snap = snapshots[i];
          final ref = refsToUpdate[i];

          if (snap.exists) {
            final pData = CompetitionParticipantModel.fromFirestore(snap);

            List<ParticipantRoomModel> updatedRooms = List.from(pData.assignedRooms ?? []);
            updatedRooms.removeWhere((r) => r.stageId == stageId);

            List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
            final idxLog = updatedLogs.indexWhere((l) => l.stageId == stageId);
            if (idxLog != -1) {
              updatedLogs[idxLog] = updatedLogs[idxLog].copyWith(status: ParticipantStageStatus.pending);
            }

            transaction.update(ref, {'assigned_rooms': updatedRooms.map((e) => e.toMap()).toList(), 'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
          }
        }

        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(room.id);
        transaction.delete(roomRef);
      });

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('arena_successfully_deleted'));
    } catch (e) {
      debugPrint('Error deleting room: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_delete_arena'));
    } finally {
      isLoading.value = false;
    }
  }

  String _generateRandomRoomName() {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const numbers = '0123456789';
    final rnd = Random();

    final strLetters = String.fromCharCodes(Iterable.generate(3, (_) => letters.codeUnitAt(rnd.nextInt(letters.length))));
    final strNumbers = String.fromCharCodes(Iterable.generate(3, (_) => numbers.codeUnitAt(rnd.nextInt(numbers.length))));

    return '$strLetters$strNumbers';
  }

  String _generateRoomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(Random().nextInt(chars.length))));
  }

  Future<void> batchGenerateRooms(BuildContext context, int roomCount, int capacity, bool autoAssign) async {
    isLoading.value = true;
    try {
      final firestore = FirebaseFirestore.instance;
      WriteBatch batch = firestore.batch();
      int operationCount = 0;

      Future<void> commitBatch() async {
        if (operationCount > 0) {
          await batch.commit();
          batch = firestore.batch();
          operationCount = 0;
        }
      }

      final isTeamBased = stage.value?.isTeamBased ?? false;
      List<dynamic> availableEntities = [];

      if (autoAssign) {
        if (isTeamBased) {
          availableEntities = List<dynamic>.from(unassignedTeams);
        } else {
          availableEntities = List<dynamic>.from(unassignedSoloParticipants);
        }
        availableEntities.shuffle();
      }

      int entityIndex = 0;

      for (int i = 0; i < roomCount; i++) {
        final roomCode = _generateRoomCode();
        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomCode);
        final roomName = _generateRandomRoomName();

        List<RoomParticipantSnapshot> rpSnapshots = [];

        if (autoAssign) {
          while (rpSnapshots.length < capacity && entityIndex < availableEntities.length) {
            final entity = availableEntities[entityIndex];

            String entityId;
            String entityName;
            String? entityAvatar;
            String? entitySchool;
            List<String> memberIdsToUpdate = [];

            if (isTeamBased) {
              final t = entity as CompetitionTeamModel;
              entityId = t.id!;
              entityName = t.name ?? 'Squad';
              entitySchool = t.name;
              entityAvatar = null;
              memberIdsToUpdate = t.memberIds ?? [];
            } else {
              final p = entity as CompetitionParticipantModel;
              entityId = p.id!;
              entityName = p.name ?? 'Unknown';
              entityAvatar = p.avatarUrl;
              entitySchool = p.schoolName;
              memberIdsToUpdate = [entityId];
            }

            rpSnapshots.add(
              RoomParticipantSnapshot(
                participantId: entityId,
                userId: isTeamBased ? null : (entity as CompetitionParticipantModel).userId,
                name: entityName,
                avatarUrl: entityAvatar,
                schoolName: entitySchool,
                score: 0.0,
                status: RoomParticipantStatus.ready,
              ),
            );

            for (var mId in memberIdsToUpdate) {
              final pRef = dbRefs.competitionParticipantRef(competitionId).doc(mId);
              final pDoc = await pRef.get();
              if (!pDoc.exists) continue;

              final pUpdate = CompetitionParticipantModel.fromFirestore(pDoc);

              List<ParticipantRoomModel> updatedRooms = List.from(pUpdate.assignedRooms ?? []);
              final rIdx = updatedRooms.indexWhere((r) => r.stageId == stageId);
              if (rIdx != -1) {
                updatedRooms[rIdx] = ParticipantRoomModel(stageId: stageId, roomId: roomCode, roomName: roomName, roomRegistrationCode: roomCode);
              } else {
                updatedRooms.add(ParticipantRoomModel(stageId: stageId, roomId: roomCode, roomName: roomName, roomRegistrationCode: roomCode));
              }

              List<ParticipantStageLogModel> updatedLogs = List.from(pUpdate.stageLogs ?? []);
              final lIdx = updatedLogs.indexWhere((l) => l.stageId == stageId);
              if (lIdx != -1) {
                updatedLogs[lIdx] = updatedLogs[lIdx].copyWith(status: ParticipantStageStatus.pending);
              } else {
                updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.pending));
              }

              batch.update(pRef, {
                'assigned_rooms': updatedRooms.map((e) => e.toMap()).toList(),
                'stage_logs': updatedLogs.map((e) => e.toMap()).toList(),
              });
              operationCount++;
              if (operationCount >= 490) await commitBatch();
            }

            entityIndex++;
          }
        }

        final isFull = rpSnapshots.length >= capacity;

        final newRoom = StageRoomModel(
          id: roomCode,
          competitionId: competitionId,
          stageId: stageId,
          roomName: roomName,
          roomCapacity: capacity,
          status: RoomStatus.waiting,
          registrationStatus: isFull ? RoomRegistrationStatus.locked : RoomRegistrationStatus.open,
          participants: rpSnapshots,
          createdAt: Timestamp.now(),
        );

        batch.set(roomRef, newRoom.toFirestore());
        operationCount++;
        if (operationCount >= 490) await commitBatch();
      }

      await commitBatch();

      if (context.mounted) {
        if (roomCount == 1) {
          AppSnackbar.success(context, AppHelper.translate('one_arena_successfully_created'));
        } else {
          AppSnackbar.success(context, AppHelper.translate('mass_arenas_successfully_generated', args: [roomCount.toString()]));
        }
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_process_arena', args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> removeRoomEntity(BuildContext context, String roomId, String entityId) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId);
        final roomSnap = await transaction.get(roomRef);

        if (!roomSnap.exists) throw Exception(AppHelper.translate('arena_not_found'));
        final roomData = StageRoomModel.fromFirestore(roomSnap);

        List<DocumentReference> refsToUpdate = [];
        final isTeamBased = stage.value?.isTeamBased ?? false;

        List<String> memberIdsToUpdate = [];
        if (isTeamBased) {
          final tModel = teamsMap[entityId];
          memberIdsToUpdate = tModel?.memberIds ?? [];
        } else {
          memberIdsToUpdate = [entityId];
        }

        for (var mId in memberIdsToUpdate) {
          refsToUpdate.add(dbRefs.competitionParticipantRef(competitionId).doc(mId));
        }

        final snapshots = await Future.wait(refsToUpdate.map((ref) => transaction.get(ref)));

        List<RoomParticipantSnapshot> currentParticipants = List.from(roomData.participants ?? []);
        currentParticipants.removeWhere((p) => p.participantId == entityId);

        transaction.update(roomRef, {
          'participants': currentParticipants.map((e) => e.toMap()).toList(),
          'registration_status': roomData.registrationStatus == RoomRegistrationStatus.locked ? StageRoomModel.roomRegistrationStatusString(RoomRegistrationStatus.open) : StageRoomModel.roomRegistrationStatusString(roomData.registrationStatus),
        });

        for (int i = 0; i < snapshots.length; i++) {
          final snap = snapshots[i];
          final ref = refsToUpdate[i];

          if (snap.exists) {
            final pData = CompetitionParticipantModel.fromFirestore(snap);

            List<ParticipantRoomModel> updatedRooms = List.from(pData.assignedRooms ?? []);
            updatedRooms.removeWhere((r) => r.stageId == stageId);

            List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
            final idx = updatedLogs.indexWhere((l) => l.stageId == stageId);
            if (idx != -1) {
              updatedLogs[idx] = updatedLogs[idx].copyWith(status: ParticipantStageStatus.pending);
            }

            transaction.update(ref, {'assigned_rooms': updatedRooms.map((e) => e.toMap()).toList(), 'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
          }
        }
      });

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('entity_successfully_removed_from_arena'));
    } catch (e) {
      debugPrint('Error removing entity: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_remove_entity'));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addOrMoveEntityToRoom(BuildContext context, String targetRoomId, String entityId) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final targetRoomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(targetRoomId);
        final targetRoomSnap = await transaction.get(targetRoomRef);

        if (!targetRoomSnap.exists) throw Exception(AppHelper.translate('destination_arena_not_found'));
        final targetRoom = StageRoomModel.fromFirestore(targetRoomSnap);

        final currentCount = targetRoom.participants?.length ?? 0;
        final maxCapacity = targetRoom.roomCapacity ?? 2;
        if (currentCount >= maxCapacity) {
          throw Exception(AppHelper.translate('destination_arena_full'));
        }

        final isTeamBased = stage.value?.isTeamBased ?? false;

        String resolvedEntityId = entityId;
        String entityName = 'Unknown';
        String? entityAvatar;
        String? entitySchool;
        String? soloUserId;
        List<String> memberIdsToUpdate = [];

        if (isTeamBased) {
          final tModel = teamsMap[entityId];
          if (tModel == null) throw Exception(AppHelper.translate('squad_not_found'));
          if (tModel.registrationStatus != TeamRegistrationStatus.approved) {
            throw Exception(AppHelper.translate('squad_not_approved_arena_only_accepts_approved'));
          }

          entityName = tModel.name ?? 'Squad';
          entitySchool = tModel.name;
          memberIdsToUpdate = tModel.memberIds ?? [];
        } else {
          final pModel = participantsMap[entityId];
          if (pModel == null) throw Exception(AppHelper.translate('participant_not_found'));

          entityName = pModel.name ?? 'Unknown';
          entityAvatar = pModel.avatarUrl;
          entitySchool = pModel.schoolName;
          soloUserId = pModel.userId;
          memberIdsToUpdate = [entityId];
        }

        if (targetRoom.participants?.any((p) => p.participantId == resolvedEntityId) == true) {
          throw Exception(AppHelper.translate('entity_already_in_this_arena'));
        }

        List<DocumentReference> refsToGet = memberIdsToUpdate.map((id) => dbRefs.competitionParticipantRef(competitionId).doc(id)).toList();
        final snapshots = await Future.wait(refsToGet.map((ref) => transaction.get(ref)));

        DocumentReference? oldRoomRef;

        if (snapshots.isNotEmpty && snapshots.first.exists) {
          final firstPart = CompetitionParticipantModel.fromFirestore(snapshots.first);
          final pRoom = firstPart.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
          if (pRoom != null && pRoom.roomId != null && pRoom.roomId!.isNotEmpty) {
            oldRoomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(pRoom.roomId);
          }
        }

        if (oldRoomRef != null) {
          final oldRoomSnap = await transaction.get(oldRoomRef);
          if (oldRoomSnap.exists) {
            final oldRoomData = StageRoomModel.fromFirestore(oldRoomSnap);
            List<RoomParticipantSnapshot> oldParts = List.from(oldRoomData.participants ?? []);
            oldParts.removeWhere((p) => p.participantId == resolvedEntityId);

            transaction.update(oldRoomRef, {
              'participants': oldParts.map((e) => e.toMap()).toList(),
            });
          }
        }

        List<RoomParticipantSnapshot> newParticipants = List.from(targetRoom.participants ?? []);
        newParticipants.add(
          RoomParticipantSnapshot(
            participantId: resolvedEntityId,
            userId: soloUserId,
            name: entityName,
            avatarUrl: entityAvatar,
            schoolName: entitySchool,
            score: 0.0,
            status: RoomParticipantStatus.ready,
          ),
        );

        final isNowFull = newParticipants.length >= maxCapacity;
        final newRegStatus = isNowFull && targetRoom.registrationStatus == RoomRegistrationStatus.open ? RoomRegistrationStatus.locked : targetRoom.registrationStatus;

        transaction.update(targetRoomRef, {
          'participants': newParticipants.map((e) => e.toMap()).toList(),
          'registration_status': StageRoomModel.roomRegistrationStatusString(newRegStatus),
        });

        for (var snap in snapshots) {
          if (!snap.exists) continue;

          final pUpdateData = CompetitionParticipantModel.fromFirestore(snap);

          List<ParticipantRoomModel> updatedRooms = List.from(pUpdateData.assignedRooms ?? []);
          final rIdx = updatedRooms.indexWhere((r) => r.stageId == stageId);
          if (rIdx != -1) {
            updatedRooms[rIdx] = ParticipantRoomModel(stageId: stageId, roomId: targetRoomId, roomName: targetRoom.roomName, roomRegistrationCode: targetRoom.id);
          } else {
            updatedRooms.add(ParticipantRoomModel(stageId: stageId, roomId: targetRoomId, roomName: targetRoom.roomName, roomRegistrationCode: targetRoom.id));
          }

          List<ParticipantStageLogModel> updatedLogs = List.from(pUpdateData.stageLogs ?? []);
          final lIdx = updatedLogs.indexWhere((l) => l.stageId == stageId);
          if (lIdx != -1) {
            updatedLogs[lIdx] = updatedLogs[lIdx].copyWith(status: ParticipantStageStatus.pending);
          } else {
            updatedLogs.add(ParticipantStageLogModel(stageId: stageId, status: ParticipantStageStatus.pending));
          }

          transaction.update(snap.reference, {
            'assigned_rooms': updatedRooms.map((e) => e.toMap()).toList(),
            'stage_logs': updatedLogs.map((e) => e.toMap()).toList(),
          });
        }
      });

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('entity_successfully_deployed_to_arena'));
      }
    } catch (e) {
      debugPrint('Error assigning entity: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isLoading.value = false;
    }
  }
}
