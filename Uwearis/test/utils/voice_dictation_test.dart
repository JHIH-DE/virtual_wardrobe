import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uwearis/core/utils/voice_dictation.dart';

import '../helpers/fake_speech.dart';

void main() {
  late FakeSpeech speech;
  late TextEditingController controller;
  late List<VoiceDictationProblem> problems;

  VoiceDictation dictation({String text = '', int maxLength = 2000}) {
    speech = FakeSpeech();
    VoiceDictation.speech = () => speech;
    addTearDown(() => VoiceDictation.speech = SpeechToText.new);
    controller = TextEditingController(text: text);
    problems = [];
    final voice = VoiceDictation(
      controller: controller,
      maxLength: maxLength,
      onProblem: problems.add,
    );
    addTearDown(voice.dispose);
    return voice;
  }

  const en = Locale('en');

  testWidgets('each correction replaces the words before it, at the cursor', (
    tester,
  ) async {
    final voice = dictation(text: 'Style the today');
    controller.selection = const TextSelection.collapsed(offset: 9);
    await voice.toggle(en);
    expect(voice.active, isTrue);
    speech.say('blue');
    speech.say('blue shirt');
    expect(controller.text, 'Style the blue shirt today');
    expect(controller.selection.baseOffset, 'Style the blue shirt'.length);
    speech.say('blue shirts', isFinal: true);
    expect(controller.text, 'Style the blue shirts today');
    expect(voice.active, isFalse);
  });

  testWidgets('Chinese gets no space', (tester) async {
    final voice = dictation(text: '明天');
    await voice.toggle(const Locale('zh', 'TW'));
    speech.say('穿什麼');
    expect(controller.text, '明天穿什麼');
    expect(speech.options!.localeId, 'zh-TW');
    await voice.cancel();
  });

  testWidgets('stopping still takes the last correction', (tester) async {
    final voice = dictation();
    await voice.toggle(en);
    speech.say('hello word');
    await voice.toggle(en);
    expect(voice.active, isFalse);
    expect(speech.stops, 1);
    speech.say('hello world', isFinal: true);
    expect(controller.text, 'hello world');
  });

  testWidgets('typing or clearing ends it and later words are dropped', (
    tester,
  ) async {
    final voice = dictation();
    await voice.toggle(en);
    speech.say('hello');
    controller.clear();
    expect(voice.active, isFalse);
    expect(speech.cancels, 1);
    speech.say('hello world', isFinal: true);
    expect(controller.text, isEmpty);
  });

  testWidgets('silence ends it, and says so only when nothing was heard', (
    tester,
  ) async {
    final voice = dictation();
    await voice.toggle(en);
    await tester.pump(VoiceDictation.pauseLimit);
    expect(voice.active, isFalse);
    expect(problems, [VoiceDictationProblem.notHeard]);

    problems.clear();
    await voice.toggle(en);
    await tester.pump(const Duration(seconds: 3));
    speech.say('hello');
    await tester.pump(const Duration(seconds: 3));
    expect(voice.active, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(voice.active, isFalse);
    expect(problems, isEmpty);
  });

  testWidgets('the end of the session before does not end this one', (
    tester,
  ) async {
    final voice = dictation();
    await voice.toggle(en);
    speech.status(SpeechToText.listeningStatus);
    await voice.toggle(en);
    await voice.toggle(en);
    speech.status(SpeechToText.doneStatus);
    expect(voice.active, isTrue);
    speech.status(SpeechToText.listeningStatus);
    speech.status(SpeechToText.doneStatus);
    expect(voice.active, isFalse);
  });

  testWidgets('never longer than a message, nor half a character', (
    tester,
  ) async {
    final voice = dictation(text: '1234', maxLength: 7);
    await voice.toggle(en);
    speech.say('👕👖');
    expect(controller.text, '1234👕');
    await voice.cancel();
  });

  testWidgets('why it did not start', (tester) async {
    final voice = dictation();
    // iOS: ready, though the microphone was refused.
    speech.allowed = false;
    await voice.toggle(en);
    speech
      ..allowed = true
      ..ready = false;
    await voice.toggle(en);
    speech.initializeError = PlatformException(code: 'recognizerNotAvailable');
    await voice.toggle(en);
    expect(problems, [
      VoiceDictationProblem.permissionDenied,
      VoiceDictationProblem.unavailable,
      VoiceDictationProblem.unavailable,
    ]);
    expect(speech.listens, 0);
    expect(voice.active, isFalse);
  });

  testWidgets('an error is told only when nothing was heard', (tester) async {
    final voice = dictation();
    await voice.toggle(en);
    speech.error('error_network');
    expect(problems, [VoiceDictationProblem.noConnection]);
    await voice.toggle(en);
    speech.say('hello');
    speech.error('error_network');
    expect(problems, hasLength(1));
    expect(voice.active, isFalse);
    expect(controller.text, 'hello');
  });

  test('language', () {
    const tw = Locale('zh', 'TW');
    const zh = Locale('zh');
    expect(speechLocaleId(tw, device: const Locale('zh', 'CN')), 'zh-TW');
    expect(speechLocaleId(zh, device: const Locale('zh', 'HK')), 'zh-TW');
    expect(speechLocaleId(zh, device: const Locale('zh', 'CN')), 'zh-CN');
    expect(speechLocaleId(en, device: const Locale('en', 'GB')), 'en-GB');
    expect(speechLocaleId(en, device: tw), 'en-US');
  });
}
