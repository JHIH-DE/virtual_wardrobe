import '../core/services/api_exception.dart';
import '../core/utils/api_error_text.dart';
import '../data/assistant.dart';
import 'generated/app_localizations.dart';

/// Copy for an assistant `error_code`, from a send's refusal or a stored
/// message. The backend's own `message` is never shown.
String? assistantErrorCodeMessage(AppLocalizations l10n, String? errorCode) {
  return switch (errorCode) {
    'ASSISTANT_REPLY_FAILED' => l10n.assistantReplyFailed,
    'ASSISTANT_REPLY_TIMED_OUT' => l10n.assistantReplyTimedOut,
    attachmentUnavailableErrorCode => l10n.assistantAttachmentUnavailable,
    photoInvalidErrorCode => l10n.assistantPhotoInvalid,
    'ASSISTANT_ACTION_COST_CHANGED' => l10n.assistantActionCostChanged,
    'ASSISTANT_RATE_LIMITED' => l10n.assistantRateLimited,
    'ASSISTANT_BUSY' => l10n.assistantBusy,
    'ASSISTANT_REPLY_IN_PROGRESS' => l10n.assistantReplyInProgress,
    featureDisabledErrorCode => l10n.assistantPaused,
    _ => sharedErrorCodeMessage(l10n, errorCode),
  };
}

/// [apiErrorMessage] plus the assistant's own codes; [fallback] defaults to
/// a send's failure.
String assistantErrorMessage(
  AppLocalizations l10n,
  Object error, {
  String? fallback,
}) {
  if (error is ApiException) {
    final mapped = switch (error.errorCode) {
      insufficientPointsErrorCode => sharedErrorCodeMessage(
        l10n,
        error.errorCode,
        params: error.params,
      ),
      _ => assistantErrorCodeMessage(l10n, error.errorCode),
    };
    if (mapped != null) return mapped;
  }
  return apiErrorMessage(
    l10n,
    error,
    fallback: fallback ?? l10n.assistantSendFailed,
  );
}
