import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/services/auth_handler.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../buttons/pill_button.dart';

/// Renders nothing for [AuthExpiredException] — the page's auth-expiry
/// listener handles that.
class ErrorStateWidget extends StatelessWidget {
  final Object error;

  /// Null hides Retry (when retrying now can't help).
  final VoidCallback? onRetry;
  final String? retryLabel;

  /// Replaces the generic "Failed to Load" when the caller knows better.
  final String? message;

  const ErrorStateWidget({
    super.key,
    required this.error,
    this.onRetry,
    this.retryLabel,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    if (error is AuthExpiredException) return const SizedBox.shrink();
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: AppColors.icon),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.sectionSpacing,
            ),
            child: Text(
              // Never the raw exception text.
              message ?? AppLocalizations.of(context).failedToLoad,
              textAlign: TextAlign.center,
              style: AppTextStyle.regular16.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            PillButton(
              icon: Icons.refresh,
              label: retryLabel ?? AppLocalizations.of(context).retry,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
