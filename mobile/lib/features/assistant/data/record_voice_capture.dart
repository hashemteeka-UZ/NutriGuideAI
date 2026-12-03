import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'voice_capture.dart';

/// AAC in an M4A file, one channel, small enough for the 1 MB transcribe limit.
class RecordVoiceCapture implements VoiceCapture {
  RecordVoiceCapture({AudioRecorder? recorder})
    : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  DateTime? _started;

  @override
  Future<bool> ensurePermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    final dir = await getTemporaryDirectory();
    final path = p.join(
      dir.path,
      'ng-voice-${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    _started = DateTime.now();
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 22050,
        numChannels: 1,
      ),
      path: path,
    );
  }

  @override
  Future<VoiceClip?> stop() async {
    final path = await _recorder.stop();
    if (path == null) return null;
    final elapsed = DateTime.now().difference(_started ?? DateTime.now());
    final seconds = elapsed.inSeconds.clamp(1, 60);
    return VoiceClip(path, seconds);
  }

  @override
  Future<void> cancel() => _recorder.cancel();
}
