import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';

class MatchmakingController extends GetxController {
  final String competitionId;
  final String stageId;
  final String participantId;

  MatchmakingController({required this.competitionId, required this.stageId, required this.participantId});

  final currentRoom = Rxn<StageRoomModel>();
  final matchmakingStatus = 'Initializing secure connection...'.obs;
  final isError = false.obs;

  StreamSubscription? _roomSubscription;

  @override
  void onInit() {
    super.onInit();
    startMatchmaking();
  }

  @override
  void onClose() {
    _roomSubscription?.cancel();
    super.onClose();
  }

  Future<void> startMatchmaking() async {
    isError.value = false;
    try {
      matchmakingStatus.value = 'Searching for available arenas...';

      // Panggil Cloud Function
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable('joinMatchmakingRoom');
      final result = await callable.call({
        'competitionId': competitionId,
        'stageId': stageId,
        'participantId': participantId,
      });

      final String roomId = result.data['roomId'];
      matchmakingStatus.value = 'Arena located. Awaiting other operatives...';

      // Listen stream
      _roomSubscription = FirebaseFirestore.instance.collection('competitions').doc(competitionId).collection('stages').doc(stageId).collection('rooms').doc(roomId).snapshots().listen((snapshot) {
        if (snapshot.exists) {
          currentRoom.value = StageRoomModel.fromFirestore(snapshot);
        }
      });
    } catch (e) {
      isError.value = true;
      matchmakingStatus.value = 'Matchmaking failed: $e';
    }
  }
}
