/// One server-sent event from the assistant stream.
class SseEvent {
  const SseEvent(this.name, this.data);

  final String name;
  final String data;
}

/// Parses a complete SSE payload. Events are separated by a blank line.
List<SseEvent> parseSse(String payload) {
  final events = <SseEvent>[];
  for (final block in payload.split('\n\n')) {
    var name = 'message';
    final data = StringBuffer();
    for (final line in block.split('\n')) {
      if (line.startsWith('event:')) {
        name = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        if (data.isNotEmpty) data.write('\n');
        data.write(line.substring(5).trim());
      }
    }
    if (block.trim().isNotEmpty) events.add(SseEvent(name, data.toString()));
  }
  return events;
}
