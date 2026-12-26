import 'dart:async';
import 'dart:convert';

/// One Server-Sent Event: its `event:` name (`message` when the event names
/// none) and its `data:` lines joined with `\n`.
class SseEvent {
  final String name;
  final String data;
  const SseEvent(this.name, this.data);
}

/// Parses a `text/event-stream` body. Comment lines (`: ping`) and fields
/// other than `event` / `data` are skipped; an event is dispatched at the
/// blank line that ends it, and one cut off by the end of the body is
/// dropped, as the SSE spec says.
Stream<SseEvent> parseSse(Stream<List<int>> body) async* {
  String? name;
  final data = <String>[];
  await for (final line
      in body.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (data.isNotEmpty) yield SseEvent(name ?? 'message', data.join('\n'));
      name = null;
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'event':
        name = value;
      case 'data':
        data.add(value);
    }
  }
}
