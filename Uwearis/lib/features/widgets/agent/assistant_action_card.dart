import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/buttons/pill_button.dart';
import '../common/buttons/text_action_bar.dart';
import '../common/cards/app_card_shell.dart';
import '../common/images/app_spinner.dart';

/// An operation the assistant proposed: its summary, price and state, with
/// Confirm / Cancel while it can still run. What it produced shows under
/// the card ([AssistantCardList]).
class AssistantActionCard extends StatelessWidget {
  final AssistantAction action;

  /// A confirm or cancel of this action is in flight.
  final bool busy;

  /// The last confirm / cancel failure, or the stored run's.
  final String? errorText;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const AssistantActionCard({
    super.key,
    required this.action,
    required this.busy,
    this.errorText,
    required this.onConfirm,
    required this.onCancel,
  });

  static const confirmKey = ValueKey('assistantActionConfirm');
  static const cancelKey = ValueKey('assistantActionCancel');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = action.status;
    final running = busy || status == AssistantActionStatus.processing;
    final closed =
        status == AssistantActionStatus.cancelled ||
        status == AssistantActionStatus.expired;
    final canConfirm = !running && status.canConfirm;
    final canCancel = !running && status.canCancel;
    return AppCardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            action.summary,
            style: AppTextStyle.medium14.copyWith(
              color: closed ? AppColors.textSecondary : AppColors.textPrimary,
            ),
          ),
          if (status.canConfirm) ...[
            const SizedBox(height: 4),
            _caption(
              action.points > 0
                  ? l10n.assistantActionCost(action.points)
                  : l10n.pointsCostFree,
            ),
          ],
          if (running)
            _buildStatus(
              const AppSpinner(size: 14, strokeWidth: 2),
              l10n.assistantActionRunning,
              liveRegion: true,
            )
          else if (status == AssistantActionStatus.succeeded)
            _buildStatus(
              const Icon(
                LucideIcons400.circleCheck,
                size: 16,
                color: AppColors.success,
              ),
              l10n.assistantActionSucceeded,
            )
          else if (status == AssistantActionStatus.cancelled)
            _buildStatus(null, l10n.assistantActionCancelled)
          else if (status == AssistantActionStatus.expired)
            _buildStatus(null, l10n.assistantActionExpired),
          if (!running && errorText != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    LucideIcons400.circleAlert,
                    size: 16,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    errorText!,
                    style: AppTextStyle.regular13.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (canConfirm || canCancel) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (canConfirm)
                  PillButton(
                    key: confirmKey,
                    icon: status == AssistantActionStatus.failed
                        ? LucideIcons400.rotateCw
                        : LucideIcons400.check,
                    label: status == AssistantActionStatus.failed
                        ? l10n.retry
                        : l10n.confirm,
                    onPressed: onConfirm,
                  ),
                if (canCancel)
                  TextActionButton(
                    key: cancelKey,
                    TextAction(
                      icon: LucideIcons400.x,
                      label: l10n.cancel,
                      onPressed: onCancel,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatus(Widget? icon, String text, {bool liveRegion = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: liveRegion,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon, const SizedBox(width: 8)],
            Flexible(child: _caption(text)),
          ],
        ),
      ),
    );
  }

  Widget _caption(String text) => Text(
    text,
    style: AppTextStyle.regular13.copyWith(color: AppColors.textSecondary),
  );
}
