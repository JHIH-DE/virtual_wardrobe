import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/locale_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/data/assistant.dart';

import '../helpers/assistant_fakes.dart';
import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

class _SeededWeather extends WeatherNotifier {
  final WeatherData? weather;
  _SeededWeather(this.weather);

  @override
  Future<WeatherData> build() async => weather ?? (throw Exception('failed'));
}

WeatherData _weather(DateTime takenAt, {String? place = 'Taipei'}) =>
    WeatherData(
      location: place ?? 'Current Location',
      backendPlace: place,
      temp: 18,
      high: 22,
      low: 14,
      condition: 'Clear',
      weeklyCodes: const [0],
      weeklyHighs: const [21.6],
      weeklyLows: const [14.2],
      timestamp: takenAt.millisecondsSinceEpoch,
    );

/// Reads the suggestions with the profile's locale push answered by
/// [onPush].
Future<void> _read(
  ProviderContainer container, {
  List<AssistantAttachment> attachments = const [],
  http.Response Function(http.Request request)? onPush,
}) => http.runWithClient(
  () => container
      .read(assistantChatProvider.notifier)
      .getSuggestions(attachments, apiLocale: 'zh-TW'),
  () => MockClient(
    (request) async => onPush?.call(request) ?? jsonResponse(envelope({})),
  ),
);

void main() {
  late FakeAssistantService fake;
  final now = DateTime(2026, 12, 31, 9);

  setUp(() {
    setUpFakeAuth();
    LocaleNotifier.forgetBackendLocale();
    addTearDown(LocaleNotifier.forgetBackendLocale);
    fake = FakeAssistantService();
    AssistantChatNotifier.service = () => fake;
    AssistantChatNotifier.readDeviceContext = () async =>
        (timezone: null, latitude: null, longitude: null);
    AssistantChatNotifier.now = () => now;
    addTearDown(() => AssistantChatNotifier.now = DateTime.now);
  });

  /// What the suggestions request carries once Home has read [weather].
  Future<AssistantSuggestionWeather?> sentWith(
    WeatherData? weather, {
    List<AssistantAttachment> attachments = const [],
  }) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [weatherProvider.overrideWith(() => _SeededWeather(weather))],
    );
    addTearDown(container.dispose);
    container.listen(weatherProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    await _read(container, attachments: attachments);
    return fake.suggestionWeather.single;
  }

  test("carries today's reading", () async {
    expect(await sentWith(_weather(DateTime(2026, 12, 31, 0, 5))), (
      place: 'Taipei',
      minC: 14.2,
      maxC: 21.6,
    ));
  });

  test("a stand-in place name isn't sent", () async {
    final sent = await sentWith(_weather(now, place: null));
    expect(sent, (place: null, minC: 14.2, maxC: 21.6));
  });

  test("yesterday's reading isn't sent", () async {
    expect(await sentWith(_weather(DateTime(2026, 12, 30, 23, 55))), isNull);
  });

  test('nor is a failed one', () async {
    expect(await sentWith(null), isNull);
  });

  test('nor any with attachments', () async {
    final sent = await sentWith(
      _weather(now),
      attachments: const [AssistantPhotoAttachment('/a.jpg')],
    );
    expect(sent, isNull);
  });

  test("weather nobody has read yet isn't fetched for it", () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await _read(container);
    expect(fake.suggestionWeather, [null]);
    expect(container.exists(weatherProvider), isFalse);
  });

  test("pushes the app's language before asking, once", () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final readsAtPush = <int>[];
    final pushed = <String>[];
    http.Response onPush(http.Request request) {
      readsAtPush.add(fake.suggestionReads.length);
      pushed.add(request.body);
      return jsonResponse(envelope({}));
    }

    await _read(container, onPush: onPush);
    await _read(container, onPush: onPush);
    expect(pushed.single, contains('zh-TW'));
    expect(readsAtPush, [0]);
    expect(fake.suggestionReads, hasLength(2));
  });

  test('still asks when the push fails', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await _read(
      container,
      onPush: (_) => jsonResponse({'error_code': 'X'}, status: 500),
    );
    expect(fake.suggestionReads, hasLength(1));
  });
}
