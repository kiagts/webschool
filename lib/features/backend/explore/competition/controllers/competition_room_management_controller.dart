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

  List<CompetitionParticipantModel> get unassignedParticipants {
    final isTeamBased = stage.value?.isTeamBased ?? false;

    return participantsMap.values.where((p) {
      final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);
      final hasNoRoom = log?.roomId == null || log!.roomId!.isEmpty;
      if (!hasNoRoom) return false;

      if (isTeamBased) {
        final teamLog = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
        if (teamLog == null) return false;

        final teamData = teamsMap[teamLog.teamId];
        if (teamData == null || teamData.registrationStatus != TeamRegistrationStatus.approved) {
          return false;
        }
      }

      return true;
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
            List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
            final idx = updatedLogs.indexWhere((l) => l.stageId == stageId);

            if (idx != -1) {
              updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: '');
              transaction.update(ref, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
            }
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

  // 🔹 FUNGSI HELPER: GENERATE NAMA RANDOM (Contoh: ABC123)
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

  Future<void> addRoom(BuildContext context, int capacity) async {
    isLoading.value = true;
    try {
      final roomCode = _generateRoomCode();
      final roomName = _generateRandomRoomName(); // 🔹 Auto Generate
      final newRoom = StageRoomModel(
        id: roomCode,
        competitionId: competitionId,
        stageId: stageId,
        roomName: roomName,
        roomCapacity: capacity,
        status: RoomStatus.waiting,
        registrationStatus: RoomRegistrationStatus.open,
        participants: [],
        createdAt: Timestamp.now(),
      );

      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomCode).set(newRoom.toFirestore());

      if (context.mounted) AppSnackbar.success(context, 'Arena "$roomName" berhasil dibuat.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal membuat arena: $e');
    } finally {
      isLoading.value = false;
    }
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
      List<CompetitionParticipantModel> availableParts = [];

      if (autoAssign) {
        availableParts = unassignedParticipants;
        availableParts.shuffle();
      }

      int partIndex = 0;
      Set<String> processedTeamIds = {};

      for (int i = 0; i < roomCount; i++) {
        final roomCode = _generateRoomCode();
        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomCode);
        final roomName = _generateRandomRoomName(); // 🔹 Auto Generate

        List<RoomParticipantSnapshot> rpSnapshots = [];

        if (autoAssign) {
          while (rpSnapshots.length < capacity && partIndex < availableParts.length) {
            final p = availableParts[partIndex];

            String entityId = p.id!;
            String entityName = p.name ?? 'Unknown';
            String? entityAvatar = p.avatarUrl;
            String? entitySchool = p.schoolName;

            bool skipParticipant = false;

            if (isTeamBased) {
              final teamLog = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
              if (teamLog == null) {
                skipParticipant = true;
              } else {
                if (processedTeamIds.contains(teamLog.teamId)) {
                  skipParticipant = true;
                } else {
                  entityId = teamLog.teamId!;
                  entityName = teamLog.teamName ?? 'Squad';
                  entityAvatar = null;
                  entitySchool = teamLog.teamName;
                  processedTeamIds.add(entityId);
                }
              }
            }

            if (!skipParticipant) {
              rpSnapshots.add(
                RoomParticipantSnapshot(
                  participantId: entityId,
                  userId: isTeamBased ? null : p.userId,
                  name: entityName,
                  avatarUrl: entityAvatar,
                  schoolName: entitySchool,
                  score: 0.0,
                  status: RoomParticipantStatus.ready,
                ),
              );

              final partsToUpdate = isTeamBased ? participantsMap.values.where((up) => up.assignedTeams?.any((t) => t.teamId == entityId) == true).toList() : [p];

              for (var pUpdate in partsToUpdate) {
                final pRef = dbRefs.competitionParticipantRef(competitionId).doc(pUpdate.id!);
                List<ParticipantStageLogModel> updatedLogs = List.from(pUpdate.stageLogs ?? []);
                final idx = updatedLogs.indexWhere((l) => l.stageId == stageId);

                if (idx != -1) {
                  updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: roomCode, status: ParticipantStageStatus.pending);
                } else {
                  updatedLogs.add(ParticipantStageLogModel(stageId: stageId, roomId: roomCode, status: ParticipantStageStatus.pending));
                }

                batch.update(pRef, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
                operationCount++;
                if (operationCount >= 490) await commitBatch();
              }
            }
            partIndex++;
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

  Future<void> removeRoomParticipant(BuildContext context, String roomId, String entityId) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final roomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId);
        final roomSnap = await transaction.get(roomRef);

        if (!roomSnap.exists) throw Exception('Arena tidak ditemukan');
        final roomData = StageRoomModel.fromFirestore(roomSnap);

        List<DocumentReference> refsToUpdate = [];
        final pListToUpdate = participantsMap.values.where((p) => p.id == entityId || p.assignedTeams?.any((t) => t.teamId == entityId) == true).toList();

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
            List<ParticipantStageLogModel> updatedLogs = List.from(pData.stageLogs ?? []);
            final idx = updatedLogs.indexWhere((l) => l.stageId == stageId);

            if (idx != -1) {
              updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: '');
              transaction.update(ref, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
            }
          }
        }
      });

      if (context.mounted) AppSnackbar.success(context, 'Entitas berhasil dikeluarkan dari arena.');
    } catch (e) {
      debugPrint('Error removing participant: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal mengeluarkan dari arena.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addOrMoveParticipantToRoom(BuildContext context, String targetRoomId, String participantId) async {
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

        final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
        final partSnap = await transaction.get(participantRef);
        if (!partSnap.exists) throw Exception('Data peserta tidak ditemukan.');

        final pData = CompetitionParticipantModel.fromFirestore(partSnap);
        final isTeamBased = stage.value?.isTeamBased ?? false;

        String entityId = pData.id!;
        String entityName = pData.name ?? 'Unknown';
        String? entityAvatar = pData.avatarUrl;
        String? entitySchool = pData.schoolName;

        if (isTeamBased) {
          final tModel = pData.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
          if (tModel == null) throw Exception('Peserta ini tidak memiliki regu. Operasi dibatalkan.');

          final teamData = teamsMap[tModel.teamId];
          if (teamData == null || teamData.registrationStatus != TeamRegistrationStatus.approved) {
            throw Exception('Regu belum di-approve. Arena hanya menerima regu yang berstatus APPROVED.');
          }

          entityId = tModel.teamId!;
          entityName = tModel.teamName ?? 'Squad';
          entityAvatar = null;
          entitySchool = tModel.teamName;
        }

        if (targetRoom.participants?.any((p) => p.participantId == entityId) == true) {
          throw Exception('Entitas sudah berada di arena ini.');
        }

        List<DocumentReference> refsToGet = [];
        DocumentReference? oldRoomRef;

        final pLog = pData.stageLogs?.firstWhereOrNull((l) => l.stageId == stageId);
        final existingRoomId = pLog?.roomId;

        if (existingRoomId != null && existingRoomId.isNotEmpty) {
          oldRoomRef = dbRefs.publicStageRoomRef(competitionId, stageId).doc(existingRoomId);
          refsToGet.add(oldRoomRef);
        }

        final pListToUpdate = isTeamBased ? participantsMap.values.where((up) => up.assignedTeams?.any((t) => t.teamId == entityId) == true).toList() : [pData];
        for (var p in pListToUpdate) {
          refsToGet.add(dbRefs.competitionParticipantRef(competitionId).doc(p.id!));
        }

        final snapshots = await Future.wait(refsToGet.map((ref) => transaction.get(ref)));

        if (oldRoomRef != null) {
          final oldRoomSnap = snapshots.firstWhereOrNull((s) => s.id == existingRoomId);
          if (oldRoomSnap != null && oldRoomSnap.exists) {
            final oldRoomData = StageRoomModel.fromFirestore(oldRoomSnap);
            List<RoomParticipantSnapshot> oldParts = List.from(oldRoomData.participants ?? []);
            oldParts.removeWhere((p) => p.participantId == entityId);

            transaction.update(oldRoomRef, {
              'participants': oldParts.map((e) => e.toMap()).toList(),
            });
          }
        }

        List<RoomParticipantSnapshot> newParticipants = List.from(targetRoom.participants ?? []);
        newParticipants.add(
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

        final isNowFull = newParticipants.length >= maxCapacity;
        final newRegStatus = isNowFull && targetRoom.registrationStatus == RoomRegistrationStatus.open ? RoomRegistrationStatus.locked : targetRoom.registrationStatus;

        transaction.update(targetRoomRef, {
          'participants': newParticipants.map((e) => e.toMap()).toList(),
          'registration_status': StageRoomModel.roomRegistrationStatusString(newRegStatus),
        });

        for (var snap in snapshots) {
          if (snap.id == existingRoomId) continue;

          if (snap.exists) {
            final pUpdateData = CompetitionParticipantModel.fromFirestore(snap);
            List<ParticipantStageLogModel> updatedLogs = List.from(pUpdateData.stageLogs ?? []);
            final idx = updatedLogs.indexWhere((l) => l.stageId == stageId);

            if (idx != -1) {
              updatedLogs[idx] = updatedLogs[idx].copyWith(roomId: targetRoomId, status: ParticipantStageStatus.pending);
            } else {
              updatedLogs.add(ParticipantStageLogModel(stageId: stageId, roomId: targetRoomId, status: ParticipantStageStatus.pending));
            }

            transaction.update(snap.reference, {'stage_logs': updatedLogs.map((e) => e.toMap()).toList()});
          }
        }
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Entitas berhasil diterjunkan ke arena.');
      }
    } catch (e) {
      debugPrint('Error assigning member: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isLoading.value = false;
    }
  }

  List<CompetitionParticipantModel> getAllAvailableParticipants() {
    return participantsMap.values.toList();
  }
}
