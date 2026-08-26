import 'dart:async'; // 🔹 Tambahkan import ini untuk StreamSubscription
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'dart:math';

class CompetitionTeamManagementController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionTeamManagementController({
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

  // 🔹 Variabel untuk menyimpan subscription agar bisa dibatalkan (mencegah memory leak)
  StreamSubscription? _participantsSubscription;

  @override
  void onInit() {
    super.onInit();
    _fetchStage();
    _listenToParticipants();
  }

  // 🔹 Membersihkan subscription saat controller dihapus dari memori
  @override
  void onClose() {
    _participantsSubscription?.cancel();
    super.onClose();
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

  Future<void> _listenToParticipants() async {
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (!stageDoc.exists) return;

      final currentStage = CompetitionStageModel.fromFirestore(stageDoc);
      final bool requirePrev = currentStage.requirePreviousStage ?? false;
      final String? prevStageId = currentStage.prerequisiteStageId;

      // 🔹 Simpan listener ke dalam variabel _participantsSubscription
      _participantsSubscription = dbRefs.competitionParticipantRef(competitionId).snapshots().listen((snapshot) {
        final map = <String, CompetitionParticipantModel>{};

        for (var doc in snapshot.docs) {
          final p = CompetitionParticipantModel.fromFirestore(doc);

          // ❌ FILTER STATUS ALIVE DIHAPUS DARI SINI (agar nama anggota yang gugur tetap muncul di regu)
          // if (p.survivalStatus != SurvivalStatus.alive) continue;

          if (requirePrev && prevStageId != null && prevStageId.isNotEmpty) {
            final prevLog = p.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);

            if (prevLog == null || prevLog.status != ParticipantStageStatus.passed) {
              continue;
            }
          }

          if (p.id != null) {
            map[p.id!] = p;
          }
        }
        participantsMap.value = map;
      });
    } catch (e) {
      debugPrint('Error listening to participants: $e');
    }
  }

  Stream<List<CompetitionTeamModel>> getTeamsStream() {
    return dbRefs.competitionTeamRef(competitionId, stageId).snapshots().map((snapshot) {
      final teams = snapshot.docs.map((doc) => CompetitionTeamModel.fromFirestore(doc)).toList();

      teams.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });

      return teams;
    });
  }

  List<CompetitionParticipantModel> get unassignedParticipants {
    return participantsMap.values.where((p) {
      final existingTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == stageId);
      // 🔹 Pastikan hanya menghitung/mengambil peserta yang masih alive untuk unassigned/auto-assign
      return existingTeam == null && p.survivalStatus == SurvivalStatus.alive;
    }).toList();
  }

  Future<void> updateTeamRegistrationStatus(BuildContext context, String teamId, TeamRegistrationStatus newStatus) async {
    isLoading.value = true;
    try {
      await dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId).update({
        'registration_status': CompetitionTeamModel.teamRegistrationStatusString(newStatus),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Status regu berhasil diubah.');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteTeam(BuildContext context, CompetitionTeamModel team) async {
    isLoading.value = true;
    try {
      final roomsQuery = await dbRefs.publicStageRoomRef(competitionId, stageId).get();
      bool isAssignedToRoom = false;

      for (var roomDoc in roomsQuery.docs) {
        final roomData = roomDoc.data() as Map<String, dynamic>;
        final participants = roomData['participants'] as List<dynamic>? ?? [];

        if (participants.any((p) => (p as Map<String, dynamic>)['participant_id'] == team.id)) {
          isAssignedToRoom = true;
          break;
        }
      }

      if (isAssignedToRoom) {
        throw Exception('Regu ini sudah ditugaskan ke dalam Arena. Harap keluarkan regu dari Arena terlebih dahulu sebelum membongkarnya.');
      }

      final members = team.memberIds ?? [];
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final partRefs = members.map((id) => dbRefs.competitionParticipantRef(competitionId).doc(id)).toList();
        final partSnaps = await Future.wait(partRefs.map((ref) => transaction.get(ref)));

        for (int i = 0; i < partSnaps.length; i++) {
          final snap = partSnaps[i];
          final ref = partRefs[i];

          if (snap.exists) {
            final pData = CompetitionParticipantModel.fromFirestore(snap);
            List<ParticipantTeamModel> updatedTeams = List.from(pData.assignedTeams ?? []);

            updatedTeams.removeWhere((t) => t.stageId == stageId && t.teamId == team.id);

            transaction.update(ref, {
              'assigned_teams': updatedTeams.map((e) => e.toMap()).toList(),
            });
          }
        }

        final teamRef = dbRefs.competitionTeamRef(competitionId, stageId).doc(team.id);
        transaction.delete(teamRef);
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Regu berhasil dibongkar.');
      }
    } catch (e) {
      debugPrint('Error deleting team: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      isLoading.value = false;
    }
  }

  String _generateRandomTeamName() {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const numbers = '0123456789';
    final rnd = Random();

    final strLetters = String.fromCharCodes(Iterable.generate(3, (_) => letters.codeUnitAt(rnd.nextInt(letters.length))));
    final strNumbers = String.fromCharCodes(Iterable.generate(3, (_) => numbers.codeUnitAt(rnd.nextInt(numbers.length))));

    return '$strLetters$strNumbers';
  }

  String _generateTeamCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(Random().nextInt(chars.length))),
    );
  }

  Future<void> batchGenerateTeams(BuildContext context, int teamCount, int capacity, bool autoAssign) async {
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

      List<CompetitionParticipantModel> availableParts = [];
      if (autoAssign) {
        availableParts = unassignedParticipants;
        availableParts.shuffle();
      }

      int partIndex = 0;

      for (int i = 0; i < teamCount; i++) {
        final teamCode = _generateTeamCode();
        final teamName = _generateRandomTeamName();
        final teamRef = dbRefs.competitionTeamRef(competitionId, stageId).doc();

        List<String> assignedIds = [];
        String? leaderId;

        if (autoAssign) {
          while (assignedIds.length < capacity && partIndex < availableParts.length) {
            final p = availableParts[partIndex];
            assignedIds.add(p.id!);
            if (leaderId == null) leaderId = p.id;

            final pRef = dbRefs.competitionParticipantRef(competitionId).doc(p.id!);
            List<ParticipantTeamModel> pTeams = List.from(p.assignedTeams ?? []);

            pTeams.add(
              ParticipantTeamModel(
                stageId: stageId,
                teamId: teamRef.id,
                teamName: teamName,
                teamRegistrationCode: teamCode,
              ),
            );

            batch.update(pRef, {
              'assigned_teams': pTeams.map((e) => e.toMap()).toList(),
            });
            operationCount++;
            if (operationCount >= 490) await commitBatch();

            partIndex++;
          }
        }

        final isFull = assignedIds.length >= capacity;

        final newTeam = CompetitionTeamModel(
          id: teamRef.id,
          stageId: stageId,
          name: teamName,
          joinCode: teamCode,
          leaderId: leaderId,
          memberIds: assignedIds,
          maxMembers: capacity,
          accumulativeScore: 0.0,
          registrationStatus: isFull ? TeamRegistrationStatus.locked : TeamRegistrationStatus.open,
          createdAt: Timestamp.now(),
        );

        batch.set(teamRef, newTeam.toFirestore());
        operationCount++;
        if (operationCount >= 490) await commitBatch();
      }

      await commitBatch();

      if (context.mounted) {
        if (teamCount == 1) {
          AppSnackbar.success(context, '1 Regu berhasil dibentuk.');
        } else {
          AppSnackbar.success(context, '$teamCount regu berhasil di-generate.');
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal memproses regu: $e');
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> removeTeamMember(BuildContext context, String teamId, String memberId) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final teamRef = dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId);
        final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(memberId);

        final partSnap = await transaction.get(participantRef);
        final teamSnap = await transaction.get(teamRef);

        if (!teamSnap.exists) throw Exception('Regu tidak ditemukan');
        final currentTeamData = CompetitionTeamModel.fromFirestore(teamSnap);

        List<String> currentMembers = List.from(currentTeamData.memberIds ?? []);
        currentMembers.remove(memberId);

        String? newLeaderId = currentTeamData.leaderId;
        if (currentTeamData.leaderId == memberId) {
          newLeaderId = currentMembers.isNotEmpty ? currentMembers.first : null;
        }

        transaction.update(teamRef, {
          'member_ids': currentMembers,
          'leader_id': newLeaderId,
          'registration_status': currentTeamData.registrationStatus == TeamRegistrationStatus.locked ? CompetitionTeamModel.teamRegistrationStatusString(TeamRegistrationStatus.open) : CompetitionTeamModel.teamRegistrationStatusString(currentTeamData.registrationStatus),
        });

        if (partSnap.exists) {
          final pData = CompetitionParticipantModel.fromFirestore(partSnap);
          List<ParticipantTeamModel> updatedTeams = List.from(pData.assignedTeams ?? []);

          updatedTeams.removeWhere((t) => t.stageId == stageId && t.teamId == teamId);

          transaction.update(participantRef, {
            'assigned_teams': updatedTeams.map((e) => e.toMap()).toList(),
          });
        }
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Peserta dikeluarkan dari regu.');
      }
    } catch (e) {
      debugPrint('Error removing member: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_to_remove_participant"));
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> changeTeamLeader(BuildContext context, String teamId, String newLeaderId) async {
    isLoading.value = true;
    try {
      await dbRefs.competitionTeamRef(competitionId, stageId).doc(teamId).update({
        'leader_id': newLeaderId,
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Ketua regu diubah.');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_to_change_leader"));
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> addOrMoveParticipantToTeam(BuildContext context, String targetTeamId, String participantId) async {
    isLoading.value = true;
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final targetTeamRef = dbRefs.competitionTeamRef(competitionId, stageId).doc(targetTeamId);
        final targetTeamSnap = await transaction.get(targetTeamRef);

        if (!targetTeamSnap.exists) throw Exception('Regu tujuan tidak ditemukan.');
        final targetTeam = CompetitionTeamModel.fromFirestore(targetTeamSnap);

        final currentCount = targetTeam.memberIds?.length ?? 0;
        final maxCapacity = targetTeam.maxMembers ?? 5;
        if (currentCount >= maxCapacity) {
          throw Exception('Regu penuh.');
        }

        final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(participantId);
        final partSnap = await transaction.get(participantRef);
        if (!partSnap.exists) throw Exception('Peserta tidak ditemukan.');

        final pData = CompetitionParticipantModel.fromFirestore(partSnap);
        List<ParticipantTeamModel> pTeams = List.from(pData.assignedTeams ?? []);

        final existingTeamRef = pTeams.firstWhereOrNull((t) => t.stageId == stageId);

        if (existingTeamRef != null) {
          throw Exception('Akses ditolak. Peserta ini sudah bergabung di regu lain.');
        }

        List<String> newMembers = List.from(targetTeam.memberIds ?? []);
        newMembers.add(participantId);

        String? newLeaderId = targetTeam.leaderId;
        if (newLeaderId == null || newLeaderId.isEmpty) {
          newLeaderId = participantId;
        }

        final isNowFull = newMembers.length >= maxCapacity;
        final newRegStatus = isNowFull && targetTeam.registrationStatus == TeamRegistrationStatus.open ? TeamRegistrationStatus.locked : targetTeam.registrationStatus;

        transaction.update(targetTeamRef, {
          'member_ids': newMembers,
          'leader_id': newLeaderId,
          'registration_status': CompetitionTeamModel.teamRegistrationStatusString(newRegStatus),
        });

        pTeams.add(
          ParticipantTeamModel(
            stageId: stageId,
            teamId: targetTeamId,
            teamName: targetTeam.name,
            teamRegistrationCode: targetTeam.joinCode,
          ),
        );

        transaction.update(participantRef, {
          'assigned_teams': pTeams.map((e) => e.toMap()).toList(),
        });
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Peserta ditugaskan.');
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

  Future<void> bulkApproveTeams(BuildContext context) async {
    isLoading.value = true;
    try {
      // 1. Ambil query awal untuk mendapatkan referensi dokumen semua regu di stage ini
      final querySnapshot = await dbRefs.competitionTeamRef(competitionId, stageId).get();
      final teamDocs = querySnapshot.docs;

      if (teamDocs.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(context, 'Tidak ada regu untuk diproses.');
        }
        isLoading.value = false;
        return;
      }

      // Siapkan string status untuk perbandingan
      final targetStatusStr = CompetitionTeamModel.teamRegistrationStatusString(TeamRegistrationStatus.approved);
      final openStatusStr = CompetitionTeamModel.teamRegistrationStatusString(TeamRegistrationStatus.open);
      final lockedStatusStr = CompetitionTeamModel.teamRegistrationStatusString(TeamRegistrationStatus.locked);

      // 2. Jalankan Firebase Transaction dengan pemisahan fase secara ketat
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        List<DocumentSnapshot> snapshots = [];

        // --- FASE 1: GET (BACA DATA) ---
        // Wajib membaca seluruh referensi yang bersinggungan sebelum ada operasi tulis
        for (var doc in teamDocs) {
          final snap = await transaction.get(doc.reference);
          snapshots.add(snap);
        }

        // --- FASE 2: WRITE (UBAH DATA) ---
        // Eksekusi update dilakukan setelah semua proses baca selesai
        for (var snap in snapshots) {
          if (snap.exists) {
            final data = snap.data() as Map<String, dynamic>;
            final currentStatus = data['registration_status'] as String?;

            // Validasi ketat: HANYA update jika status saat ini OPEN atau LOCKED
            if (currentStatus == openStatusStr || currentStatus == lockedStatusStr) {
              transaction.update(snap.reference, {
                'registration_status': targetStatusStr,
              });
            }
          }
        }
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Regu berstatus OPEN dan LOCKED berhasil di-approve.');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  List<CompetitionParticipantModel> getAllAvailableParticipants() {
    // 🔹 Filter diletakkan di sini: Hanya Operative yang masih berstatus ALIVE
    // yang akan muncul di daftar menu "Assign Personnel".
    return participantsMap.values.where((p) => p.survivalStatus == SurvivalStatus.alive).toList();
  }
}
