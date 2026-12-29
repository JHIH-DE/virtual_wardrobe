import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// The phone's speech recognition, driven by [say], [status] and [error].
class FakeSpeech implements SpeechToText {
  bool ready = true;
  bool allowed = true;
  Object? initializeError;
  int listens = 0;
  int stops = 0;
  int cancels = 0;
  SpeechListenOptions? options;
  SpeechResultListener? _onResult;

  @override
  SpeechErrorListener? errorListener;
  @override
  SpeechStatusListener? statusListener;

  void say(String words, {bool isFinal = false}) => _onResult?.call(
    SpeechRecognitionResult([
      SpeechRecognitionWords(words, null, 1),
    ], (isFinal ? ResultType.finalResult : ResultType.partial).value),
  );

  void status(String value) => statusListener?.call(value);

  void error(String code) =>
      errorListener?.call(SpeechRecognitionError(code, true));

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    dynamic debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async {
    if (initializeError != null) throw initializeError!;
    return ready;
  }

  @override
  Future<bool> get hasPermission async => allowed;

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> cancel() async => cancels++;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #listen) {
      return super.noSuchMethod(invocation);
    }
    listens++;
    _onResult = invocation.namedArguments[#onResult] as SpeechResultListener?;
    options = invocation.namedArguments[#listenOptions] as SpeechListenOptions?;
    return Future<dynamic>.value();
  }
}
