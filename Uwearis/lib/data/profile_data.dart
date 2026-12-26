import 'user_profile.dart';

/// `GET /users/me` (profile + reference/base-model signed URLs), shared via
/// `profileProvider`.
class ProfileData {
  final UserProfile profile;

  /// Null when the user hasn't set one.
  final String? bodyRefUrl;
  final String? faceRefUrl;

  /// Null until generated. A fresh generation is set in memory via
  /// `ProfileNotifier.setBaseModelUrl` without a re-fetch.
  final String? baseModelUrl;

  /// Backend-derived stable cache keys for the three URLs above; prefer
  /// them over the signed URL / local version-counter key wherever one is
  /// available. Unlike the URLs, unaffected by a plain signed-URL refresh.
  final String? bodyRefCacheKey;
  final String? faceRefCacheKey;
  final String? baseModelCacheKey;

  /// Only the account's first base model generation is free.
  final bool baseModelFreeAvailable;

  /// The backend's `base_model_inputs_version`: changes exactly when the
  /// reference photos or body measurements do, never with URL signing. Null
  /// when unknown (an older backend, or a local edit not yet re-read).
  final String? baseModelInputsVersion;

  const ProfileData({
    required this.profile,
    this.bodyRefUrl,
    this.faceRefUrl,
    this.baseModelUrl,
    this.bodyRefCacheKey,
    this.faceRefCacheKey,
    this.baseModelCacheKey,
    this.baseModelFreeAvailable = true,
    this.baseModelInputsVersion,
  });

  /// A fresh upload passes its cache key even when it's `null` (a backend
  /// that hasn't deployed the field yet), so these three follow the
  /// project's `clearX` idiom rather than `??`-merging — otherwise a stale
  /// key from the previous photo would survive and could pair with the new
  /// URL under the old photo's disk-cache entry.
  ProfileData copyWith({
    UserProfile? profile,
    String? bodyRefUrl,
    String? faceRefUrl,
    String? baseModelUrl,
    String? bodyRefCacheKey,
    String? faceRefCacheKey,
    String? baseModelCacheKey,
    bool clearBodyRefCacheKey = false,
    bool clearFaceRefCacheKey = false,
    bool clearBaseModelCacheKey = false,
    bool? baseModelFreeAvailable,
    bool clearBaseModelInputsVersion = false,
  }) => ProfileData(
    profile: profile ?? this.profile,
    bodyRefUrl: bodyRefUrl ?? this.bodyRefUrl,
    faceRefUrl: faceRefUrl ?? this.faceRefUrl,
    baseModelUrl: baseModelUrl ?? this.baseModelUrl,
    bodyRefCacheKey: clearBodyRefCacheKey
        ? null
        : (bodyRefCacheKey ?? this.bodyRefCacheKey),
    faceRefCacheKey: clearFaceRefCacheKey
        ? null
        : (faceRefCacheKey ?? this.faceRefCacheKey),
    baseModelCacheKey: clearBaseModelCacheKey
        ? null
        : (baseModelCacheKey ?? this.baseModelCacheKey),
    baseModelFreeAvailable:
        baseModelFreeAvailable ?? this.baseModelFreeAvailable,
    baseModelInputsVersion: clearBaseModelInputsVersion
        ? null
        : baseModelInputsVersion,
  );

  /// The backend's OpenAPI example value "string" sometimes leaks through as
  /// a URL; treat it as "no photo". Use this rather than re-deriving it.
  static bool isRealPhotoUrl(String? url) =>
      url != null && url.isNotEmpty && url != 'string';

  bool get hasFaceReference => isRealPhotoUrl(faceRefUrl);
  bool get hasBodyReference => isRealPhotoUrl(bodyRefUrl);

  /// Try-on renders onto the base model; the backend refuses without one.
  bool get hasBaseModel => isRealPhotoUrl(baseModelUrl);
}

/// How `POST /users/me/base-model/generate` is paid for. `free` after the
/// first generation is refused (409), never charged.
enum BaseModelGenerationMode {
  free('free'),
  points('points');

  final String apiValue;
  const BaseModelGenerationMode(this.apiValue);
}

/// A base model generation's result.
class GeneratedBaseModel {
  final UploadedImage image;

  /// Whether the free generation is still unused after this one.
  final bool freeAvailable;

  const GeneratedBaseModel({required this.image, this.freeAvailable = false});
}

/// An upload/generate `complete` response's `object_url` plus its
/// `object_cache_key` (null against a backend that hasn't deployed the
/// field yet).
class UploadedImage {
  final String url;
  final String? cacheKey;

  const UploadedImage({required this.url, this.cacheKey});
}
