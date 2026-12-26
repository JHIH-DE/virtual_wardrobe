import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/points_service.dart';
import 'package:uwearis/core/utils/api_error_text.dart';
import 'package:uwearis/data/points.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../helpers/points_fixture.dart';

void main() {
  final l10n = AppLocalizationsEn();

  group('apiErrorMessage', () {
    test('falls back to the caller-supplied message for a non-ApiException '
        'error (timeout, malformed-response check, ...)', () {
      final message = apiErrorMessage(
        l10n,
        Exception('some internal detail'),
        fallback: l10n.garmentSaveFailed,
      );
      expect(message, l10n.garmentSaveFailed);
    });

    test('falls back to the caller-supplied message for an ApiException '
        'with no error_code', () {
      const error = ApiException(statusCode: 400, message: 'boom');
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.garmentSaveFailed,
      );
      expect(message, l10n.garmentSaveFailed);
    });

    test('falls back to the caller-supplied message for an ApiException '
        'whose error_code has no shared mapping yet', () {
      const error = ApiException(
        statusCode: 404,
        errorCode: 'SOME_FEATURE_SPECIFIC_CODE',
        message: 'boom',
      );
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.garmentSaveFailed,
      );
      expect(message, l10n.garmentSaveFailed);
    });

    test('never returns the backend-provided message field', () {
      const error = ApiException(
        statusCode: 500,
        message: 'Internal traceback: NullPointerException at line 42',
      );
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.garmentSaveFailed,
      );
      expect(message, isNot(contains('traceback')));
      expect(message, isNot(contains('NullPointerException')));
    });

    test('maps FACE_REFERENCE_NOT_FOUND to its shared message, regardless '
        'of the caller-supplied fallback', () {
      const error = ApiException(
        statusCode: 404,
        errorCode: 'FACE_REFERENCE_NOT_FOUND',
        message: 'face reference object missing',
      );
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.failedToGenerateOutfit,
      );
      expect(message, l10n.facePhotoNotFound);
    });

    test('maps BODY_REFERENCE_NOT_FOUND to its shared message', () {
      const error = ApiException(
        statusCode: 404,
        errorCode: 'BODY_REFERENCE_NOT_FOUND',
        message: 'body reference object missing',
      );
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.failedToGenerateOutfit,
      );
      expect(message, l10n.fullBodyPhotoNotFound);
    });

    test('maps the two base model codes to their shared messages', () {
      String messageFor(String code) => apiErrorMessage(
        l10n,
        ApiException(statusCode: 400, errorCode: code, message: 'x'),
        fallback: l10n.failedToGenerateOutfit,
      );
      expect(
        messageFor('BASE_MODEL_REQUIRED'),
        l10n.virtualModelRequiredForTryOn,
      );
      expect(
        messageFor('BASE_MODEL_FREE_USED'),
        l10n.virtualModelFreeUsedError,
      );
    });

    test('maps FILE_NOT_FOUND to a generic, GCS-agnostic message', () {
      const error = ApiException(
        statusCode: 404,
        errorCode: 'FILE_NOT_FOUND',
        message: 'gs://uwearis-bucket/objects/abc123.jpg not found',
      );
      final message = apiErrorMessage(
        l10n,
        error,
        fallback: l10n.garmentSaveFailed,
      );
      expect(message, l10n.fileNotFound);
      expect(message, isNot(contains('gs://')));
      expect(message, isNot(contains('bucket')));
    });

    test(
      'OBJECT_NAME_REQUIRED is deliberately not mapped yet — falls back',
      () {
        const error = ApiException(
          statusCode: 400,
          errorCode: 'OBJECT_NAME_REQUIRED',
          message: 'object_name is required',
        );
        final message = apiErrorMessage(
          l10n,
          error,
          fallback: l10n.garmentSaveFailed,
        );
        expect(message, l10n.garmentSaveFailed);
      },
    );
  });

  group('apiErrorMessage failure classes', () {
    String msg(Object e) =>
        apiErrorMessage(l10n, e, fallback: l10n.garmentSaveFailed);

    group('insufficient points', () {
      const error = ApiException(
        statusCode: 402,
        errorCode: 'INSUFFICIENT_POINTS',
        message: 'not enough',
      );
      tearDown(() => PointsService.lastSummary = null);

      PointsSummary summary({required int nextGrant}) =>
          PointsSummary.fromJson(pointsSummaryJson(nextGrant: nextGrant));

      test('names the local time of a grant that is coming', () {
        final points = PointsService.lastSummary = summary(nextGrant: 75);
        expect(
          msg(error),
          l10n.insufficientPoints(clockLabel(points.nextClaimAt)),
        );
      });

      test('points to Plus when no grant is coming', () {
        PointsService.lastSummary = summary(nextGrant: 0);
        expect(msg(error), l10n.insufficientPointsNoGrant);
      });

      test('promises no grant before the balance was ever read', () {
        expect(msg(error), l10n.insufficientPointsNoGrant);
      });

      test('names the price the backend charged (params.required)', () {
        const priced = ApiException(
          statusCode: 402,
          errorCode: 'INSUFFICIENT_POINTS',
          message: 'not enough',
          params: {'required': 6, 'balance': 2},
        );
        final points = PointsService.lastSummary = summary(nextGrant: 75);
        expect(
          msg(priced),
          l10n.insufficientPointsNeeded(6, clockLabel(points.nextClaimAt)),
        );
        PointsService.lastSummary = summary(nextGrant: 0);
        expect(msg(priced), l10n.insufficientPointsNeededNoGrant(6));
        expect(
          sharedErrorCodeMessage(
            l10n,
            'INSUFFICIENT_POINTS',
            params: const {'required': 4.0},
          ),
          l10n.insufficientPointsNeededNoGrant(4),
        );
      });

      test('a paused feature, like a 402, offers no Retry', () {
        expect(isRetryHopeless(error), isTrue);
        expect(
          isRetryHopeless(
            const ApiException(
              statusCode: 503,
              errorCode: 'FEATURE_DISABLED',
              message: 'x',
            ),
          ),
          isTrue,
        );
        expect(
          isRetryHopeless(const ApiException(statusCode: 503, message: 'x')),
          isFalse,
        );
      });

      test('is recognised only by its error code', () {
        expect(isInsufficientPoints(error), isTrue);
        expect(
          isInsufficientPoints(
            const ApiException(statusCode: 402, message: 'x'),
          ),
          isFalse,
        );
      });
    });

    test('any other 429 is a rate limit', () {
      expect(
        msg(const ApiException(statusCode: 429, message: 'x')),
        l10n.errorTooManyRequests,
      );
    });

    test('5xx and timeouts keep the action-specific fallback', () {
      expect(
        msg(const ApiException(statusCode: 503, message: 'x')),
        l10n.garmentSaveFailed,
      );
      expect(msg(TimeoutException('slow')), l10n.garmentSaveFailed);
    });

    test('a paused AI feature (503 FEATURE_DISABLED) says so, not the '
        'failure fallback or a network error', () {
      expect(
        msg(
          const ApiException(
            statusCode: 503,
            errorCode: 'FEATURE_DISABLED',
            message: 'x',
          ),
        ),
        l10n.featureTemporarilyDisabled,
      );
    });

    test('socket and client failures read as no connection', () {
      expect(msg(const SocketException('down')), l10n.errorNoConnection);
      expect(msg(http.ClientException('reset')), l10n.errorNoConnection);
    });

    test('a 4xx without a known code keeps the action-specific fallback', () {
      expect(
        msg(const ApiException(statusCode: 422, message: 'x')),
        l10n.garmentSaveFailed,
      );
    });
  });
}
