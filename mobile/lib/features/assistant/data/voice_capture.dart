/// A short recording the chat uploads and then deletes.
class VoiceClip {
  const VoiceClip(this.path, this.seconds);

  final String path;
  final int seconds;
}

/// The microphone. Widget tests supply a fake; the screen uses [RecordVoiceCapture].
abstract class VoiceCapture {
  Future<bool> ensurePermission();

  Future<void> start();

  Future<VoiceClip?> stop();

  Future<void> cancel();
}
