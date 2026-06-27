import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';
import 'frame_request.dart';
import 'kiosk_isolate_worker.dart'; // Import worker baru Anda

class IsolateHelper {
  SendPort? _sendPort;
  Isolate? _isolate;
  final Completer<void> _initCompleter = Completer<void>();
  ReceivePort? _receivePort;

  Future<void> init({
    required Uint8List interpreterBytes,
    required RootIsolateToken rootIsolateToken,
  }) async {
    _receivePort = ReceivePort();

    // Arahkan ke fungsi Worker buatan kita
    _isolate = await Isolate.spawn(
      kioskMatchWorkerEntry,
      _receivePort!.sendPort,
    );

    _receivePort!.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        _sendPort?.send([interpreterBytes, rootIsolateToken]);

        if (!_initCompleter.isCompleted) {
          _initCompleter.complete();
        }
      }
    });

    await _initCompleter.future;
  }

  Future<FrameResponse> sendAndWait(FrameRequest request) async {
    final responsePort = ReceivePort();
    _sendPort?.send([request, responsePort.sendPort]);

    try {
      final result = await responsePort.first as FrameResponse;
      return result;
    } finally {
      responsePort.close();
    }
  }

  void dispose() {
    try {
      _receivePort?.close();
      _isolate?.kill(priority: Isolate.immediate);
      _sendPort = null;
      _isolate = null;
    } catch (_) {}
  }
}
