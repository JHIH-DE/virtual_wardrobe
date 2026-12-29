import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'debug_log.dart';

enum VoiceDictationProblem {
  permissionDenied,
  unavailable,
  noConnection,
  notHeard,
  failed,
}

/// Types what the user says into [controller] at the cursor, through the
/// phone's own speech recognition. Any other change to the text (typing,
/// sending) ends it, so late words never land in the next message.
class VoiceDictation extends ChangeNotifier {
  VoiceDictation({
    required this.controller,
    required this.maxLength,
    required this.onProblem,
  }) {
    controller.addListener(_onTextChanged);
  }

  final TextEditingController controller;
  final int maxLength;
  final ValueChanged<VoiceDictationProblem> onProblem;

  @visibleForTesting
  static SpeechToText Function() speech = SpeechToText.new;

  /// Silence that ends it.
  static const pauseLimit = Duration(seconds: 4);

  /// iOS stops recognizing after a minute.
  static const lengthLimit = Duration(seconds: 55);

  bool _active = false;

  // Bumped to drop the words and callbacks of an earlier session.
  int _session = 0;
  bool _acceptsWords = false;
  bool _heard = false;

  // The recognizer reported this session: a `done` before that is the end of
  // the one before.
  bool _started = false;
  bool _disposed = false;
  String _before = '';
  String _after = '';
  String _shown = '';
  Timer? _pauseTimer;
  Timer? _lengthTimer;

  /// Starting or listening.
  bool get active => _active;

  /// Starts, or stops while active. [locale] is the language to expect.
  Future<void> toggle(Locale locale) => _active ? stop() : _start(locale);

  Future<void> _start(Locale locale) async {
    final session = ++_session;
    _heard = false;
    _started = false;
    _setActive(true);
    final engine = speech();
    try {
      final ready = await engine.initialize(
        options: [SpeechToText.androidNoBluetooth],
      );
      // iOS reports ready with the microphone refused.
      final allowed = await engine.hasPermission;
      if (session != _session) return;
      if (!ready || !allowed) {
        _fail(
          allowed
              ? VoiceDictationProblem.unavailable
              : VoiceDictationProblem.permissionDenied,
        );
        return;
      }
      _markCursor();
      engine
        ..errorListener = ((e) => _onError(session, e))
        ..statusListener = ((s) => _onStatus(session, s));
      await engine.listen(
        onResult: (result) =>
            _onWords(session, result.recognizedWords, result.finalResult),
        listenOptions: SpeechListenOptions(
          localeId: speechLocaleId(locale),
          listenMode: ListenMode.dictation,
          autoPunctuation: true,
          cancelOnError: true,
          pauseFor: pauseLimit,
        ),
      );
      if (session != _session) {
        if (!_active) unawaited(engine.cancel());
        return;
      }
      _restartPauseTimer();
      _lengthTimer = Timer(lengthLimit, stop);
    } catch (e) {
      debugLog('voice: start failed (${e.runtimeType})');
      if (session != _session) return;
      _fail(
        e is PlatformException
            ? VoiceDictationProblem.unavailable
            : VoiceDictationProblem.failed,
      );
    }
  }

  /// Ends it; the last words may still be corrected a moment later.
  Future<void> stop() async {
    if (!_active) return;
    // Still starting: nothing to wait for.
    if (_pauseTimer == null) return cancel();
    _setActive(false);
    await _quietly(speech().stop);
  }

  /// Ends it at once, keeping the text as it is.
  Future<void> cancel() async {
    final wasActive = _active;
    _session++;
    _acceptsWords = false;
    _setActive(false);
    if (wasActive) await _quietly(speech().cancel);
  }

  Future<void> _quietly(Future<void> Function() call) async {
    try {
      await call();
    } catch (e) {
      debugLog('voice: stop failed (${e.runtimeType})');
    }
  }

  void _markCursor() {
    final text = controller.text;
    final selection = controller.selection;
    final valid = selection.isValid && selection.end <= text.length;
    _before = valid ? selection.textBefore(text) : text;
    _after = valid ? selection.textAfter(text) : '';
    _shown = text;
    _acceptsWords = true;
  }

  void _onWords(int session, String words, bool isFinal) {
    if (session != _session || !_acceptsWords) return;
    if (words.isNotEmpty) {
      _heard = true;
      final lead = _needsSpace(_before, words) ? ' ' : '';
      final trail = _needsSpace(words, _after) ? ' ' : '';
      final room =
          maxLength -
          _before.length -
          _after.length -
          lead.length -
          trail.length;
      final fitted = _clip(words, room);
      if (fitted.isNotEmpty) {
        final head = '$_before$lead$fitted';
        _shown = '$head$trail$_after';
        controller.value = TextEditingValue(
          text: _shown,
          selection: TextSelection.collapsed(offset: head.length),
        );
      }
      if (_active && _pauseTimer != null) _restartPauseTimer();
    }
    if (isFinal) {
      _acceptsWords = false;
      _setActive(false);
    }
  }

  void _onStatus(int session, String status) {
    if (session != _session) return;
    if (status == SpeechToText.listeningStatus) _started = true;
    if (_started && status == SpeechToText.doneStatus) _setActive(false);
  }

  void _onError(int session, SpeechRecognitionError error) {
    if (session != _session || !_active) return;
    debugLog('voice: ${error.errorMsg}');
    // What was heard is already in the field.
    if (_heard) {
      _setActive(false);
      return;
    }
    _fail(switch (error.errorMsg) {
      'error_no_match' ||
      'error_speech_timeout' ||
      'error_retry' => VoiceDictationProblem.notHeard,
      'error_network' ||
      'error_network_timeout' => VoiceDictationProblem.noConnection,
      'error_permission' || 'error_speech_recognizer_request_not_authorized' =>
        VoiceDictationProblem.permissionDenied,
      'error_language_not_supported' ||
      'error_language_unavailable' ||
      'error_assets_not_installed' ||
      'error_speech_recognizer_disabled' => VoiceDictationProblem.unavailable,
      _ => VoiceDictationProblem.failed,
    });
  }

  void _onTextChanged() {
    if (_acceptsWords && controller.text != _shown) unawaited(cancel());
  }

  void _restartPauseTimer() {
    _pauseTimer?.cancel();
    _pauseTimer = Timer(pauseLimit, () {
      final heard = _heard;
      unawaited(stop());
      if (!heard) onProblem(VoiceDictationProblem.notHeard);
    });
  }

  void _fail(VoiceDictationProblem problem) {
    _session++;
    _acceptsWords = false;
    _setActive(false);
    onProblem(problem);
  }

  void _setActive(bool value) {
    if (!value) {
      _pauseTimer?.cancel();
      _pauseTimer = null;
      _lengthTimer?.cancel();
      _lengthTimer = null;
    }
    if (_active == value) return;
    _active = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_onTextChanged);
    unawaited(cancel());
    super.dispose();
  }

  static final _latin = RegExp(r'[A-Za-z0-9]');

  /// Latin words need a space between them, Chinese doesn't.
  static bool _needsSpace(String left, String right) =>
      left.isNotEmpty &&
      right.isNotEmpty &&
      RegExp(r'[A-Za-z0-9.,!?]$').hasMatch(left) &&
      right.startsWith(_latin);

  /// [text] cut to [max] code units, never inside a character.
  static String _clip(String text, int max) {
    if (text.length <= max) return text;
    final out = StringBuffer();
    for (final c in text.characters) {
      if (out.length + c.length > max) break;
      out.write(c);
    }
    return '$out';
  }
}

/// The recognizer's language for the app's [locale]. The app's Chinese is
/// Traditional, so it hears Simplified only on a phone set to it; English
/// keeps the phone's regional accent when the phone is in English too.
@visibleForTesting
String speechLocaleId(Locale locale, {Locale? device}) {
  final phone = device ?? WidgetsBinding.instance.platformDispatcher.locale;
  if (locale.languageCode == 'zh') {
    final simplified =
        locale.countryCode != 'TW' &&
        phone.languageCode == 'zh' &&
        (phone.scriptCode == 'Hans' ||
            phone.countryCode == 'CN' ||
            phone.countryCode == 'SG');
    return simplified ? 'zh-CN' : 'zh-TW';
  }
  final country = phone.languageCode == 'en' ? phone.countryCode : null;
  return 'en-${country ?? 'US'}';
}
