import 'dart:io';

import 'package:http/http.dart' as http;

import '../../l10n/generated/app_localizations.dart';
import '../services/api_exception.dart';
import '../services/points_service.dart';

/// A user-safe message for a caught error: a shared string for a known
/// cross-cutting `error_code`, a rate limit, or being offline — the cases
/// where retrying right away can't help — otherwise the caller's
/// action-specific [fallback] (5xx and timeouts included: it already says
/// what failed and to try again). The backend `message` is never shown.
String apiErrorMessage(
  AppLocalizations l10n,
  Object error, {
  required String fallback,
}) {
  if (error is ApiException) {
    final mapped = sharedErrorCodeMessage(
      l10n,
      error.errorCode,
      params: error.params,
    );
    if (mapped != null) return mapped;
    if (error.statusCode == 429) return l10n.errorTooManyRequests;
    return fallback;
  }
  if (error is SocketException || error is http.ClientException) {
    return l10n.errorNoConnection;
  }
  return fallback;
}

/// 402: not enough points for an AI feature; nothing was charged.
const insufficientPointsErrorCode = 'INSUFFICIENT_POINTS';

/// 503: the AI feature is paused by the operators; nothing was charged and
/// retrying right away won't help.
const featureDisabledErrorCode = 'FEATURE_DISABLED';

/// 404 from generate: the background was deleted after the list loaded;
/// nothing was charged.
const backgroundNotFoundErrorCode = 'BACKGROUND_NOT_FOUND';

/// 409 from base-model generate: the one free generation was already used;
/// nothing was charged.
const baseModelFreeUsedErrorCode = 'BASE_MODEL_FREE_USED';

/// 400 from an outfit move: the target group already has
/// [OutfitGroup.maxVersions]; nothing moved.
const outfitGroupVersionLimitErrorCode = 'OUTFIT_GROUP_VERSION_LIMIT';

bool isInsufficientPoints(Object error) =>
    error is ApiException && error.errorCode == insufficientPointsErrorCode;

/// Not enough points, or the feature paused: a Retry can't succeed until
/// something changes outside the app, so none is offered.
bool isRetryHopeless(Object error) =>
    isInsufficientPoints(error) ||
    (error is ApiException && error.errorCode == featureDisabledErrorCode);

/// Only cross-cutting codes confirmed against the backend's `ErrorCode`.
/// Feature-scoped codes belong in that feature's own exception path, which
/// falls back to this for the cross-cutting ones (e.g. a Match a Look 402).
/// `OBJECT_NAME_REQUIRED` is unmapped on purpose — a client bug, not user-facing.
///
/// [params] is the error's `params`: a 402 names the price it charged
/// (`required`), which can differ from the one on screen after a CMS change.
String? sharedErrorCodeMessage(
  AppLocalizations l10n,
  String? errorCode, {
  Map<String, dynamic>? params,
}) {
  switch (errorCode) {
    case 'FACE_REFERENCE_NOT_FOUND':
      return l10n.facePhotoNotFound;
    case 'BODY_REFERENCE_NOT_FOUND':
      return l10n.fullBodyPhotoNotFound;
    case 'FILE_NOT_FOUND':
      return l10n.fileNotFound;
    case 'TRY_ON_GENERATION_EXPIRED':
    case 'TRY_ON_GENERATION_TIMED_OUT':
      return l10n.tryOnNotCounted;
    case 'INVALID_GARMENT_ADJUSTMENT':
      return l10n.errorInvalidGarmentAdjustment;
    case backgroundNotFoundErrorCode:
      return l10n.errorBackgroundNotFound;
    case 'BASE_MODEL_REQUIRED':
      return l10n.virtualModelRequiredForTryOn;
    case baseModelFreeUsedErrorCode:
      return l10n.virtualModelFreeUsedError;
    case featureDisabledErrorCode:
      return l10n.featureTemporarilyDisabled;
    case insufficientPointsErrorCode:
      // Only promise a grant the backend says is coming; unknown (no
      // balance read yet) counts as none.
      final points = PointsService.lastSummary;
      final grantAt = points != null && points.nextGrant > 0
          ? clockLabel(points.nextClaimAt)
          : null;
      final required = (params?['required'] as num?)?.toInt();
      if (required != null) {
        return grantAt != null
            ? l10n.insufficientPointsNeeded(required, grantAt)
            : l10n.insufficientPointsNeededNoGrant(required);
      }
      return grantAt != null
          ? l10n.insufficientPoints(grantAt)
          : l10n.insufficientPointsNoGrant;
    default:
      return null;
  }
}

/// `HH:mm` in the device's time zone.
String clockLabel(DateTime time) {
  final hh = time.hour.toString().padLeft(2, '0');
  final mm = time.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
