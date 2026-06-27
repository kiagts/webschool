import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

enum LivenessStep { lookStraight, smile, blink, done }

class LivenessStatus {
  final String message;
  final double progress;
  final bool isDone;

  LivenessStatus({required this.message, required this.progress, required this.isDone});
}

class ActiveLivenessService {
  LivenessStep currentStep = LivenessStep.lookStraight;
  bool _eyesWereOpen = false;

  void reset() {
    currentStep = LivenessStep.lookStraight;
    _eyesWereOpen = false;
  }

  LivenessStatus checkLiveness(Face face) {
    switch (currentStep) {
      // TAHAP 1: Tatap Lurus
      case LivenessStep.lookStraight:
        if (face.headEulerAngleY! > -10 && face.headEulerAngleY! < 10) {
          currentStep = LivenessStep.smile;
          return LivenessStatus(message: "Bagus! Sekarang tersenyum tipis 🙂", progress: 0.33, isDone: false);
        }
        return LivenessStatus(message: "Posisikan wajah lurus menatap layar", progress: 0.0, isDone: false);

      // TAHAP 2: Tersenyum (Lebih sensitif)
      case LivenessStep.smile:
        if (face.headEulerAngleY! < -15 || face.headEulerAngleY! > 15) {
          return LivenessStatus(message: "Tatap lurus ke depan ya", progress: 0.33, isDone: false);
        }
        // Threshold diturunkan menjadi 0.25 agar senyum tipis/sedikit saja sudah lolos
        if (face.smilingProbability != null && face.smilingProbability! > 0.25) {
          currentStep = LivenessStep.blink;
          return LivenessStatus(message: "Terakhir, silakan berkedip 😉", progress: 0.66, isDone: false);
        }
        return LivenessStatus(message: "Berikan sedikit senyuman tipis", progress: 0.33, isDone: false);

      // TAHAP 3: Berkedip
      case LivenessStep.blink:
        if (face.leftEyeOpenProbability != null && face.rightEyeOpenProbability != null) {
          double leftEye = face.leftEyeOpenProbability!;
          double rightEye = face.rightEyeOpenProbability!;

          if (leftEye > 0.6 && rightEye > 0.6) {
            _eyesWereOpen = true;
          }
          if (_eyesWereOpen && leftEye < 0.2 && rightEye < 0.2) {
            currentStep = LivenessStep.done;
            return LivenessStatus(message: "Selesai! Memproses data...", progress: 1.0, isDone: true);
          }
        }
        return LivenessStatus(message: "Silakan berkedip", progress: 0.66, isDone: false);

      case LivenessStep.done:
        return LivenessStatus(message: "Selesai!", progress: 1.0, isDone: true);
    }
  }
}
