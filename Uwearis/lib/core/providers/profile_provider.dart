import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/profile_data.dart';
import '../../data/user_profile.dart';
import '../services/auth_handler.dart';
import '../services/base_service.dart';
import '../services/profile_service.dart';
import 'retry_policy.dart';

/// Profile + reference photos, shared by Account, Settings, Home and My
/// Virtual Model so each doesn't fetch `GET /users/me` on open.
final profileProvider = AsyncNotifierProvider<ProfileNotifier, ProfileData>(
  ProfileNotifier.new,
  retry: appRetryPolicy,
);

class ProfileNotifier extends AsyncNotifier<ProfileData> {
  // Riverpod keeps this notifier across invalidate (a sign-in), so a refresh
  // from an earlier build — maybe the previous account's — is told apart by
  // this, bumped when a build is disposed.
  int _generation = 0;

  @override
  Future<ProfileData> build() {
    ref.onDispose(() => _generation++);
    return _fetch();
  }

  Future<ProfileData> _fetch() => ProfileService().getMyProfileData();

  Future<void> refresh() async {
    final generation = _generation;
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (generation == _generation) state = next;
  }

  /// A re-read that keeps the screen as it is: no loading state, and a
  /// failure leaves the current value (null is returned). An expired or
  /// ended session still propagates.
  Future<ProfileData?> reloadQuietly() async {
    final generation = _generation;
    try {
      final next = await _fetch();
      if (generation != _generation) return null;
      state = AsyncData(next);
      return next;
    } on AuthExpiredException {
      rethrow;
    } on SessionChangedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Applies an [ProfileService.updateMyProfile] result; photo URLs are
  /// unaffected by that call. Changed measurements leave the base model
  /// inputs version unknown until the next read.
  void setProfile(UserProfile profile) {
    final current = state.value;
    if (current == null) return;
    final old = current.profile;
    final measurementsChanged =
        old.height != profile.height ||
        old.weight != profile.weight ||
        old.unitSystem != profile.unitSystem;
    state = AsyncData(
      current.copyWith(
        profile: profile,
        clearBaseModelInputsVersion: measurementsChanged,
      ),
    );
  }

  /// Uses the URL from the upload's `/complete` response rather than a
  /// [refresh], which could race the backend still committing it.
  void setBodyRefUrl(String url, String? cacheKey) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        bodyRefUrl: url,
        bodyRefCacheKey: cacheKey,
        clearBodyRefCacheKey: cacheKey == null,
        clearBaseModelInputsVersion: true,
      ),
    );
  }

  void setFaceRefUrl(String url, String? cacheKey) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        faceRefUrl: url,
        faceRefCacheKey: cacheKey,
        clearFaceRefCacheKey: cacheKey == null,
        clearBaseModelInputsVersion: true,
      ),
    );
  }

  /// Compare-and-set: a re-signed URL can arrive after a newer upload, and
  /// must not revert it.
  void setBodyRefUrlIfCurrent(String expectedCurrent, String freshUrl) {
    final current = state.value;
    if (current == null || current.bodyRefUrl != expectedCurrent) return;
    state = AsyncData(current.copyWith(bodyRefUrl: freshUrl));
  }

  /// See [setBodyRefUrlIfCurrent].
  void setFaceRefUrlIfCurrent(String expectedCurrent, String freshUrl) {
    final current = state.value;
    if (current == null || current.faceRefUrl != expectedCurrent) return;
    state = AsyncData(current.copyWith(faceRefUrl: freshUrl));
  }

  /// Not a [refresh], for the same reason as [setBodyRefUrl].
  void setGeneratedBaseModel(GeneratedBaseModel generated) {
    final current = state.value;
    if (current == null) return;
    final cacheKey = generated.image.cacheKey;
    state = AsyncData(
      current.copyWith(
        baseModelUrl: generated.image.url,
        baseModelCacheKey: cacheKey,
        clearBaseModelCacheKey: cacheKey == null,
        baseModelFreeAvailable: generated.freeAvailable,
      ),
    );
  }

  /// See [setBodyRefUrlIfCurrent].
  void setBaseModelUrlIfCurrent(String expectedCurrent, String freshUrl) {
    final current = state.value;
    if (current == null || current.baseModelUrl != expectedCurrent) return;
    state = AsyncData(current.copyWith(baseModelUrl: freshUrl));
  }
}
