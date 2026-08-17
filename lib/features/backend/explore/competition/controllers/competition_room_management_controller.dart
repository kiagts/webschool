import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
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

  // 🔹 Ambil Regu yang belum punya Arena
  List<CompetitionTeamModel> get unassignedTeams {
    return teamsMap.values.where((t) {
      // Hanya regu yang sudah di Approve yang boleh diterjunkan
      if (t.registrationStatus != TeamRegistrationStatus.approved) return false;

      // Cek apakah ketua regu ini sudah memiliki assigned_room
      final leader = participantsMap[t.leaderId];
      final roomLog = leader?.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);

      return roomLog == null || roomLog.roomId == null || roomLog.roomId!.isEmpty;
    }).toList();
  }

  // 🔹 Ambil Individu yang belum punya Arena (Untuk mode non-team)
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
        AppSnackbar.success(context, 'Akses arena berhasil diubah menjadi ${newStatus.name.toUpperCase()}');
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
          AppSnackbar.success(context, '$totalUpdated Arena berhasil di-approve.');
        } else {
          AppSnackbar.success(context, 'Semua arena sudah berstatus APPROVED.');
        }
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal melakukan batch approve: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> forceStartRoom(BuildContext context, String roomId) async {
    isLoading.value = true;
    try {
      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).update({
        'status': StageRoomModel.roomStatusString(RoomStatus.playing),
        'started_at': FieldValue.serverTimestamp(),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Pertempuran di arena ini telah dimulai secara paksa!');
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteRoom(BuildContext context, StageRoomModel room) async {
    isLoading.value = true;
    try {
      final participants = room.participants ?? [];

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        List<DocumentReference> refsToUpdate = [];

        for (var rp in participants) {
          final pListToUpdate = participantsMap.values.where((p) => p.id == rp.participantId || p.assignedTeams?.any((t) => t.teamId == rp.participantId) == true).toList();
          for (var p in pListToUpdate) {
            refsToUpdate.add(dbRefs.competitionParticipantRef(competitionId).doc(p.id));
          }
        }

        refsToUpdate = refsToUpdate.toSet().toList();
        final snapshots = await Future.wait(refsToUpdate.map((ref) => transaction.get(ref)));

        for (int i = 0; i < snapshots.length; i++) {
          final snap = snapshots[i];
          final ref = refsToUpdate[i];

          if (snap.exists) {
            final pData = CompetitionParticipantModel.fromFirestore(snap);

            // Hapus ruang dari daftar ruangan peserta
            List<ParticipantRoomModel> updatedRooms = List.from(pData.assignedRooms ?? []);
            updatedRooms.removeWhere((r) => r.stageId == stageId);

            // Kembalikan log ke pending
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

      if (context.mounted) AppSnackbar.success(context, 'Arena berhasil dihapus.');
    } catch (e) {
      debugPrint('Error deleting room: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal menghapus arena.');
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

      // 🔹 PERBAIKAN: Gunakan List.from agar tipe data aman dan list original tidak teracak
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
            List<CompetitionParticipantModel> partsToUpdate = [];

            if (isTeamBased) {
              final t = entity as CompetitionTeamModel;
              entityId = t.id!;
              entityName = t.name ?? 'Squad';
              entitySchool = t.name;
              entityAvatar = null;

              // Kumpulkan semua individu yang merupakan anggota regu ini
              partsToUpdate = participantsMap.values.where((p) => t.memberIds?.contains(p.id) == true).toList();
            } else {
              final p = entity as CompetitionParticipantModel;
              entityId = p.id!;
              entityName = p.name ?? 'Unknown';
              entityAvatar = p.avatarUrl;
              entitySchool = p.schoolName;
              partsToUpdate = [p];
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

            // Update status seluruh individu yang bersangkutan ke pending & rekam room ID
            for (var pUpdate in partsToUpdate) {
              final pRef = dbRefs.competitionParticipantRef(competitionId).doc(pUpdate.id!);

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
          AppSnackbar.success(context, '1 Arena berhasil dibuat.');
        } else {
          AppSnackbar.success(context, '$roomCount arena berhasil di-generate secara massal.');
        }
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal memproses arena: $e');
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

        if (!roomSnap.exists) throw Exception('Arena tidak ditemukan');
        final roomData = StageRoomModel.fromFirestore(roomSnap);

        List<DocumentReference> refsToUpdate = [];
        final isTeamBased = stage.value?.isTeamBased ?? false;

        List<CompetitionParticipantModel> pListToUpdate;
        if (isTeamBased) {
          pListToUpdate = participantsMap.values.where((p) => p.assignedTeams?.any((t) => t.teamId == entityId) == true).toList();
        } else {
          pListToUpdate = participantsMap.values.where((p) => p.id == entityId).toList();
        }

        for (var p in pListToUpdate) {
          refsToUpdate.add(dbRefs.competitionParticipantRef(competitionId).doc(p.id));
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

      if (context.mounted) AppSnackbar.success(context, 'Entitas berhasil dikeluarkan dari arena.');
    } catch (e) {
      debugPrint('Error removing entity: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal mengeluarkan entitas.');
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

        if (!targetRoomSnap.exists) throw Exception('Arena tujuan tidak ditemukan.');
        final targetRoom = StageRoomModel.fromFirestore(targetRoomSnap);

        final currentCount = targetRoom.participants?.length ?? 0;
        final maxCapacity = targetRoom.roomCapacity ?? 2;
        if (currentCount >= maxCapacity) {
          throw Exception('Arena tujuan sudah penuh.');
        }

        final isTeamBased = stage.value?.isTeamBased ?? false;

        String resolvedEntityId = entityId;
        String entityName = 'Unknown';
        String? entityAvatar;
        String? entitySchool;
        String? soloUserId;
        List<CompetitionParticipantModel> partsToUpdate = [];

        if (isTeamBased) {
          final tModel = teamsMap[entityId];
          if (tModel == null) throw Exception('Regu tidak ditemukan.');
          if (tModel.registrationStatus != TeamRegistrationStatus.approved) {
            throw Exception('Regu belum di-approve. Arena hanya menerima regu yang berstatus APPROVED.');
          }

          entityName = tModel.name ?? 'Squad';
          entitySchool = tModel.name;
          partsToUpdate = participantsMap.values.where((p) => tModel.memberIds?.contains(p.id) == true).toList();
        } else {
          final pModel = participantsMap[entityId];
          if (pModel == null) throw Exception('Peserta tidak ditemukan.');

          entityName = pModel.name ?? 'Unknown';
          entityAvatar = pModel.avatarUrl;
          entitySchool = pModel.schoolName;
          soloUserId = pModel.userId;
          partsToUpdate = [pModel];
        }

        if (targetRoom.participants?.any((p) => p.participantId == resolvedEntityId) == true) {
          throw Exception('Entitas sudah berada di arena ini.');
        }

        List<DocumentReference> refsToGet = [];
        DocumentReference? oldRoomRef;

        // Cek apakah entitas sudah punya arena sebelumnya dari data partisipan pertama
        if (partsToUpdate.isNotEmpty) {
          final firstPart = partsToUpdate.first;
          final pRoom = firstPart.assignedRooms?.firstWhereOrNull((r) => r.stageId == stageId);
          final existingRoomId = pRoom?.roomId;

          if (existingRoomId != null && existingRoomId.isNotEmpty) {
            oldRoomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(existingRoomId);
            refsToGet.add(oldRoomRef);
          }
        }

        for (var p in partsToUpdate) {
          refsToGet.add(dbRefs.competitionParticipantRef(competitionId).doc(p.id!));
        }

        final snapshots = await Future.wait(refsToGet.map((ref) => transaction.get(ref)));

        if (oldRoomRef != null) {
          final oldRoomSnap = snapshots.firstWhereOrNull((s) => s.id == oldRoomRef!.id);
          if (oldRoomSnap != null && oldRoomSnap.exists) {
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
          if (snap.id == oldRoomRef?.id) continue;

          if (snap.exists) {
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
        }
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Entitas berhasil diterjunkan ke arena.');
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
