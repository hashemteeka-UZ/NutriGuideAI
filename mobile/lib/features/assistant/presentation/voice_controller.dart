import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/voice_capture.dart';

/// Tap to start, tap to stop. Sixty seconds is the longest recording.
class VoiceController extends ChangeNotifier {
  VoiceController({
    required this.capture,
    required this.transcribe,
    this.rationaleSeen = false,
    this.autoStart = false,
    this.onRationaleAccepted,
  });

  final VoiceCapture capture;
  final Future<String> Function(VoiceClip clip) transcribe;
  final VoidCallback? onRationaleAccepted;

  bool rationaleSeen;
  final bool autoStart;
  var showingRationale = false;
  var denied = false;
  var recording = false;
  var elapsed = Duration.zero;
  String? transcript;
  Timer? _timer;

  Future<void> tap() async {
    if (recording) {
      await _finish();
      return;
    }
    if (!rationaleSeen) {
      showingRationale = true;
      notifyListeners();
      return;
    }
    final allowed = await capture.ensurePermission();
    if (!allowed) {
      denied = true;
      recording = false;
      notifyListeners();
      return;
    }
    denied = false;
    await capture.start();
    recording = true;
    elapsed = Duration.zero;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsed += const Duration(seconds: 1);
      if (elapsed.inSeconds >= 60) {
        unawaited(_finish());
        return;
      }
      notifyListeners();
    });
    notifyListeners();
  }

  Future<void> acceptRationale() async {
    rationaleSeen = true;
    showingRationale = false;
    notifyListeners();
    onRationaleAccepted?.call();
    await tap();
  }

  void dismissRationale() {
    showingRationale = false;
    notifyListeners();
  }

  Future<void> cancel() async {
    _timer?.cancel();
    recording = false;
    elapsed = Duration.zero;
    await capture.cancel();
    notifyListeners();
  }

  Future<void> _finish() async {
    _timer?.cancel();
    recording = false;
    final clip = await capture.stop();
    notifyListeners();
    if (clip == null) return;
    try {
      final text = await transcribe(clip);
      if (text.isNotEmpty) transcript = text;
    } finally {
      final file = File(clip.path);
      if (file.existsSync()) file.deleteSync();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
