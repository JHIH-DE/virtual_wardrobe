import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/data/profile_data.dart';
import 'package:uwearis/data/user_profile.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

Map<String, dynamic> _profile({String? bodyRefUrl, String? faceRefUrl}) => {
  'name': 'Test User',
  'body_reference_object_url': bodyRefUrl,
  'face_reference_object_url': faceRefUrl,
};

/// Runs [body] with profileProvider seeded from one `GET /users/me`
/// response (`build()`'s only request).
Future<void> withProfile(
  Map<String, dynamic> profileJson,
  Future<void> Function(ProviderContainer container) body,
) {
  final client = MockClient((_) async => jsonResponse(envelope(profileJson)));
  return http.runWithClient(() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(profileProvider.future);
    await body(container);
  }, () => client);
}

void main() {
  setUp(setUpFakeAuth);

  test('build() issues exactly one GET /users/me request, not one per '
      'field (profile / body ref / face ref used to be 3 separate '
      'Future.wait calls to this same endpoint)', () async {
    var requestCount = 0;
    final client = MockClient((_) async {
      requestCount++;
      return jsonResponse(envelope(_profile()));
    });

    await http.runWithClient(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(profileProvider.future);
      expect(requestCount, 1);
    }, () => client);
  });

  group('base model inputs version', () {
    Map<String, dynamic> versioned() => {
      ..._profile(),
      'height': 178,
      'weight': 70,
      'unit_system': 'metric',
      'base_model_inputs_version': 'v1',
    };
    String? version(ProviderContainer c) =>
        c.read(profileProvider).value!.baseModelInputsVersion;

    test('a new photo makes it unknown until the next read', () {
      return withProfile(versioned(), (c) async {
        expect(version(c), 'v1');
        c
            .read(profileProvider.notifier)
            .setFaceRefUrl('https://example.com/face-new.jpg', 'k');
        expect(version(c), isNull);
      });
    });

    test('a re-signed URL keeps it', () {
      return withProfile(
        {
          ...versioned(),
          'body_reference_object_url': 'https://example.com/body.jpg',
        },
        (c) async {
          c
              .read(profileProvider.notifier)
              .setBodyRefUrlIfCurrent(
                'https://example.com/body.jpg',
                'https://example.com/body.jpg?sig=2',
              );
          expect(version(c), 'v1');
        },
      );
    });

    test(
      'changed measurements make it unknown; an unrelated edit keeps it',
      () {
        return withProfile(versioned(), (c) async {
          final notifier = c.read(profileProvider.notifier);
          UserProfile edited({String name = 'Renamed', double height = 178}) =>
              UserProfile(
                name: name,
                height: height,
                weight: 70,
                unitSystem: 'metric',
              );
          notifier.setProfile(edited());
          expect(version(c), 'v1');
          notifier.setProfile(edited(height: 180));
          expect(version(c), isNull);
        });
      },
    );
  });

  group('optimistic mutations', () {
    // A re-fetch right after upload can race the backend's async processing
    // and read back a null URL, so the upload's own URL is applied instead.
    test('setBodyRefUrl reflects the upload result in place, without a '
        're-fetch', () {
      return withProfile(_profile(), (c) async {
        expect(c.read(profileProvider).value!.bodyRefUrl, isNull);
        c
            .read(profileProvider.notifier)
            .setBodyRefUrl('https://example.com/body-new.jpg', null);
        expect(
          c.read(profileProvider).value!.bodyRefUrl,
          'https://example.com/body-new.jpg',
        );
      });
    });

    test('setFaceRefUrl reflects the upload result in place, without a '
        're-fetch', () {
      return withProfile(_profile(), (c) async {
        expect(c.read(profileProvider).value!.faceRefUrl, isNull);
        c
            .read(profileProvider.notifier)
            .setFaceRefUrl('https://example.com/face-new.jpg', null);
        expect(
          c.read(profileProvider).value!.faceRefUrl,
          'https://example.com/face-new.jpg',
        );
      });
    });

    test('setGeneratedBaseModel puts a just-generated model and its new '
        'free-generation state into state without a re-fetch', () {
      return withProfile(_profile(), (c) async {
        expect(c.read(profileProvider).value!.baseModelUrl, isNull);
        c
            .read(profileProvider.notifier)
            .setGeneratedBaseModel(
              GeneratedBaseModel(
                image: const UploadedImage(
                  url: 'https://example.com/base-model.jpg',
                ),
                freeAvailable: false,
              ),
            );
        final data = c.read(profileProvider).value!;
        expect(data.baseModelUrl, 'https://example.com/base-model.jpg');
        expect(data.baseModelFreeAvailable, false);
      });
    });

    test('setBodyRefUrl leaves the profile and faceRefUrl untouched', () {
      return withProfile(
        _profile(faceRefUrl: 'https://example.com/face-old.jpg'),
        (c) async {
          c
              .read(profileProvider.notifier)
              .setBodyRefUrl('https://example.com/body-new.jpg', null);
          final data = c.read(profileProvider).value!;
          expect(data.faceRefUrl, 'https://example.com/face-old.jpg');
          expect(data.profile.name, 'Test User');
        },
      );
    });
  });

  group('compare-and-set (signed-URL self-heal race guard)', () {
    // A signed-URL refresh can resolve after a newer upload committed its
    // own URL; it must only apply if the committed URL hasn't moved on.
    test('setBodyRefUrlIfCurrent applies the fresh URL when the committed URL '
        'still matches what the refresh started from', () {
      return withProfile(
        _profile(bodyRefUrl: 'https://example.com/body-a.jpg'),
        (c) async {
          c
              .read(profileProvider.notifier)
              .setBodyRefUrlIfCurrent(
                'https://example.com/body-a.jpg',
                'https://example.com/body-a-refreshed.jpg',
              );
          expect(
            c.read(profileProvider).value!.bodyRefUrl,
            'https://example.com/body-a-refreshed.jpg',
          );
        },
      );
    });

    test('setBodyRefUrlIfCurrent is a no-op when the committed URL has already '
        'moved on (a newer upload committed in the meantime) — the stale '
        'refresh result is discarded, not applied', () {
      return withProfile(
        _profile(bodyRefUrl: 'https://example.com/body-a.jpg'),
        (c) async {
          // A separate, newer flow already committed a different URL.
          c
              .read(profileProvider.notifier)
              .setBodyRefUrl(
                'https://example.com/body-b-newly-uploaded.jpg',
                null,
              );

          // A stale refresh, started against the *original* URL, resolves
          // only now.
          c
              .read(profileProvider.notifier)
              .setBodyRefUrlIfCurrent(
                'https://example.com/body-a.jpg',
                'https://example.com/body-a-STALE-refresh.jpg',
              );

          expect(
            c.read(profileProvider).value!.bodyRefUrl,
            'https://example.com/body-b-newly-uploaded.jpg',
          );
        },
      );
    });

    test('setFaceRefUrlIfCurrent applies/ignores the same way, independently '
        'of bodyRefUrl', () {
      return withProfile(
        _profile(faceRefUrl: 'https://example.com/face-a.jpg'),
        (c) async {
          c
              .read(profileProvider.notifier)
              .setFaceRefUrlIfCurrent(
                'https://example.com/face-a.jpg',
                'https://example.com/face-a-refreshed.jpg',
              );
          expect(
            c.read(profileProvider).value!.faceRefUrl,
            'https://example.com/face-a-refreshed.jpg',
          );

          // Now a newer commit lands, then a second stale refresh resolves.
          c
              .read(profileProvider.notifier)
              .setFaceRefUrl(
                'https://example.com/face-b-newly-uploaded.jpg',
                null,
              );
          c
              .read(profileProvider.notifier)
              .setFaceRefUrlIfCurrent(
                'https://example.com/face-a-refreshed.jpg',
                'https://example.com/face-a-STALE-refresh.jpg',
              );
          expect(
            c.read(profileProvider).value!.faceRefUrl,
            'https://example.com/face-b-newly-uploaded.jpg',
          );
        },
      );
    });
  });
}
