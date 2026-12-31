import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/data/assistant.dart';

import '../helpers/assistant_fakes.dart';
import '../helpers/fake_auth.dart';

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

void main() {
  late FakeAssistantService fake;
  final now = DateTime(2026, 12, 31, 9);

  setUp(() {
    setUpFakeAuth();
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
    await container
        .read(assistantChatProvider.notifier)
        .getSuggestions(attachments);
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
    await container.read(assistantChatProvider.notifier).getSuggestions([]);
    expect(fake.suggestionWeather, [null]);
    expect(container.exists(weatherProvider), isFalse);
  });
}
