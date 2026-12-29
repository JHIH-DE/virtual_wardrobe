import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/buttons/text_action_bar.dart';
import '../common/images/app_spinner.dart';
import 'assistant_reply_layout.dart';

/// One message of an assistant conversation: the user's in a bubble on the
/// right, the assistant's as plain text across the width, each with the
/// state line it needs (progress, interrupted, failed with Retry).
class AssistantMessageBubble extends StatelessWidget {
  final AssistantMessage message;

  /// The reply streaming in right now; a `streaming` reply that isn't is
  /// one the backend never finished.
  final bool isActiveReply;

  /// The active reply's progress line ("checking your closet…").
  final String? toolStatus;

  /// Shown under a failed message.
  final String? errorText;

  /// Offered under a failed message; null offers none.
  final VoidCallback? onRetry;

  /// Puts a failed message back in the field, where a resend can't succeed.
  final VoidCallback? onEdit;

  /// What the user attached, above their text.
  final Widget? attachments;

  /// Shows some of a reply's cards, under the text they belong to.
  final Widget Function(List<AssistantCard> cards)? cardsBuilder;

  const AssistantMessageBubble({
    super.key,
    required this.message,
    this.isActiveReply = false,
    this.toolStatus,
    this.errorText,
    this.onRetry,
    this.onEdit,
    this.attachments,
    this.cardsBuilder,
  });

  static const double _bubbleRadius = 18;
  static const double _maxUserWidthFactor = 0.8;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return message.role == AssistantRole.user
        ? _buildUser(context, l10n)
        : _buildReply(l10n);
  }

  Widget _buildUser(BuildContext context, AppLocalizations l10n) {
    final maxWidth = MediaQuery.sizeOf(context).width * _maxUserWidthFactor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (attachments != null) ...[
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: attachments,
          ),
          const SizedBox(height: 8),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.accentTint,
              borderRadius: BorderRadius.circular(_bubbleRadius),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(message.text, style: AppTextStyle.medium16),
            ),
          ),
        ),
        if (message.status == AssistantMessageStatus.failed)
          ..._buildFailure(l10n)
        else if (message.pointsCharged > 0) ...[
          const SizedBox(height: 4),
          _caption(l10n.assistantPointsUsed(message.pointsCharged)),
        ],
      ],
    );
  }

  Widget _buildReply(AppLocalizations l10n) {
    final streaming = message.status == AssistantMessageStatus.streaming;
    final showsProgress =
        isActiveReply && (toolStatus != null || message.text.isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, section) in assistantReplySections(message).indexed) ...[
          if (section.text.isNotEmpty) ...[
            if (i > 0) const SizedBox(height: 12),
            Text.rich(assistantReplySpan(section.text)),
          ],
          if (section.cards.isNotEmpty && cardsBuilder != null) ...[
            if (section.text.isNotEmpty) const SizedBox(height: 8),
            cardsBuilder!(section.cards),
          ],
        ],
        if (showsProgress) ...[
          if (message.text.isNotEmpty || message.cards.isNotEmpty)
            const SizedBox(height: 8),
          _buildProgress(l10n),
        ],
        if (message.status == AssistantMessageStatus.failed)
          ..._buildFailure(l10n)
        else if (message.status == AssistantMessageStatus.interrupted) ...[
          const SizedBox(height: 4),
          _caption(l10n.assistantReplyIncomplete),
        ] else if (streaming && !isActiveReply) ...[
          const SizedBox(height: 4),
          _caption(l10n.assistantReplyInterrupted),
        ],
      ],
    );
  }

  Widget _buildProgress(AppLocalizations l10n) {
    return Semantics(
      liveRegion: true,
      label: toolStatus ?? l10n.assistantReplying,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSpinner(size: 14, strokeWidth: 2),
            if (toolStatus != null) ...[
              const SizedBox(width: 8),
              Flexible(child: _caption(toolStatus!)),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFailure(AppLocalizations l10n) {
    return [
      const SizedBox(height: 6),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons400.circleAlert,
            size: 16,
            color: AppColors.error,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              errorText ?? l10n.assistantSendFailed,
              style: AppTextStyle.regular13.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
      if (onRetry != null)
        TextActionButton(
          TextAction(
            icon: LucideIcons400.rotateCw,
            label: l10n.retry,
            onPressed: onRetry,
          ),
        ),
      if (onEdit != null)
        TextActionButton(
          TextAction(
            icon: LucideIcons400.pencil,
            label: l10n.assistantEditMessage,
            onPressed: onEdit,
          ),
        ),
    ];
  }

  Widget _caption(String text) => Text(
    text,
    style: AppTextStyle.regular13.copyWith(color: AppColors.textSecondary),
  );
}
