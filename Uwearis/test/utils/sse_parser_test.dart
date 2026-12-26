import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/utils/sse_parser.dart';

Stream<List<int>> _chunks(List<String> parts) =>
    Stream.fromIterable(parts.map(utf8.encode));

Future<List<(String, String)>> _parse(List<String> parts) =>
    parseSse(_chunks(parts)).map((e) => (e.name, e.data)).toList();

void main() {
  test('dispatches each event at its blank line', () async {
    expect(
      await _parse([
        'event: message_start\ndata: {"a":1}\n\n',
        'event: text_delta\ndata: {"text":"hi"}\n\n',
      ]),
      [('message_start', '{"a":1}'), ('text_delta', '{"text":"hi"}')],
    );
  });

  test('joins an event split across chunks, even inside a line and a '
      'multi-byte character', () async {
    final bytes = utf8.encode('event: text_delta\ndata: {"text":"衣櫃"}\n\n');
    final parts = [
      bytes.sublist(0, 9),
      bytes.sublist(9, 28),
      bytes.sublist(28),
    ];
    final events = await parseSse(Stream.fromIterable(parts)).toList();
    expect(events.single.name, 'text_delta');
    expect(events.single.data, '{"text":"衣櫃"}');
  });

  test('skips ping comments and unknown fields', () async {
    expect(await _parse([': ping\n\n', 'id: 3\nevent: card\ndata: {}\n\n']), [
      ('card', '{}'),
    ]);
  });

  test('joins several data lines with a newline and reads CRLF', () async {
    expect(await _parse(['event: x\r\ndata: a\r\ndata: b\r\n\r\n']), [
      ('x', 'a\nb'),
    ]);
  });

  test('an event without a name is "message"; one cut off by the end of '
      'the body is dropped', () async {
    expect(await _parse(['data: 1\n\n', 'event: text_delta\ndata: 2']), [
      ('message', '1'),
    ]);
  });
}
