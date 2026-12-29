import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'assistant_attachment_strip.dart';

/// The assistant's message field: Send once there is text, Stop while a
/// reply is streaming, and nothing to send while [enabled] is false. Given a
/// maximum height, the text scrolls in less space instead of overflowing.
class AssistantInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;

  /// Shown as thumbnails above the text.
  final List<AssistantAttachment> attachments;
  final ValueChanged<AssistantAttachment>? onRemoveAttachment;

  /// Null hides the "+".
  final VoidCallback? onAddAttachment;

  /// Null hides the mic.
  final VoidCallback? onVoice;

  /// Voice input is on: the mic stops it.
  final bool listening;
  final VoidCallback onStop;

  /// A reply is streaming: Stop replaces Send.
  final bool replying;

  /// False (the assistant is paused): the field can't be used.
  final bool enabled;

  /// A line above the field (today's free messages, the price, a pause).
  final String? caption;

  /// The longest message the backend takes.
  final int maxLength;

  const AssistantInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    this.attachments = const [],
    this.onRemoveAttachment,
    this.onAddAttachment,
    this.onVoice,
    this.listening = false,
    required this.onStop,
    this.replying = false,
    this.enabled = true,
    this.caption,
    required this.maxLength,
  });

  static const double _sendSize = 40;
  static const double _discSize = 36;
  static const Duration _sendAnimation = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hintColor = MediaQuery.highContrastOf(context)
        ? AppColors.textSecondary
        : AppColors.hintText;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (caption != null) ...[
              Text(
                caption!,
                textAlign: TextAlign.center,
                style: AppTextStyle.regular13.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Flexible(
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  onAddAttachment == null ? 20 : 6,
                  4,
                  6,
                  4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(
                    attachments.isEmpty
                        ? AppDimens.pillRadius
                        : AppDimens.dialogRadius,
                  ),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (attachments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                        child: AssistantAttachmentStrip(
                          attachments: attachments,
                          onRemove: (a) => onRemoveAttachment?.call(a),
                        ),
                      ),
                    Flexible(
                      child: Row(
                        children: [
                          if (onAddAttachment != null) ...[
                            _buildDiscButton(
                              tooltip: l10n.assistantAddToMessage,
                              icon: LucideIcons400.plus,
                              onPressed: onAddAttachment,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: TextField(
                              controller: controller,
                              enabled: enabled,
                              minLines: 1,
                              maxLines: 4,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(maxLength),
                              ],
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) {
                                if (!replying) onSend();
                              },
                              // The app-wide tap-to-dismiss misses drags and taps on
                              // buttons and cards, most of what a chat shows.
                              onTapOutside: (_) =>
                                  FocusManager.instance.primaryFocus?.unfocus(),
                              style: AppTextStyle.medium16,
                              decoration: InputDecoration(
                                hintText: listening
                                    ? l10n.assistantVoiceListening
                                    : l10n.assistantInputHint,
                                hintMaxLines: 1,
                                hintStyle: AppTextStyle.medium16.copyWith(
                                  color: hintColor,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          if (onVoice != null) ...[
                            const SizedBox(width: 6),
                            _buildDiscButton(
                              tooltip: listening
                                  ? l10n.assistantVoiceStop
                                  : l10n.assistantVoiceInput,
                              active: listening,
                              icon: LucideIcons400.mic,
                              onPressed: onVoice,
                            ),
                          ],
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: controller,
                            builder: (context, value, _) {
                              final duration =
                                  MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : _sendAnimation;
                              final Widget trailing;
                              if (replying) {
                                trailing = _buildRoundButton(
                                  key: const ValueKey('stop'),
                                  tooltip: l10n.assistantStop,
                                  icon: LucideIcons400.square,
                                  onPressed: onStop,
                                );
                              } else if (enabled &&
                                  value.text.trim().isNotEmpty) {
                                trailing = _buildRoundButton(
                                  key: const ValueKey('send'),
                                  tooltip: l10n.assistantSend,
                                  icon: LucideIcons400.arrowUp,
                                  onPressed: onSend,
                                );
                              } else {
                                trailing = const SizedBox.shrink(
                                  key: ValueKey('none'),
                                );
                              }
                              return AnimatedSize(
                                duration: duration,
                                curve: Curves.easeOutCubic,
                                alignment: Alignment.centerLeft,
                                child: AnimatedSwitcher(
                                  duration: duration,
                                  switchInCurve: Curves.easeOutBack,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, animation) =>
                                      FadeTransition(
                                        opacity: animation,
                                        child: ScaleTransition(
                                          scale: Tween(
                                            begin: 0.6,
                                            end: 1.0,
                                          ).animate(animation),
                                          child: child,
                                        ),
                                      ),
                                  child: trailing,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    bool active = false,
  }) {
    return SizedBox.square(
      dimension: AppDimens.minTouchTarget,
      child: IconButton(
        tooltip: tooltip,
        onPressed: enabled ? onPressed : null,
        padding: EdgeInsets.zero,
        icon: Container(
          width: _discSize,
          height: _discSize,
          decoration: BoxDecoration(
            color: active ? AppColors.accent : AppColors.placeholderSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: AppDimens.iconSmallSize,
            color: active
                ? AppColors.textOnPrimary
                : enabled
                ? AppColors.icon
                : AppColors.hintText,
          ),
        ),
      ),
    );
  }

  Widget _buildRoundButton({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox.square(
      key: key,
      dimension: AppDimens.minTouchTarget,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        icon: Container(
          width: _sendSize,
          height: _sendSize,
          decoration: const BoxDecoration(
            color: AppColors.accent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: AppDimens.iconSmallSize,
            color: AppColors.textOnPrimary,
          ),
        ),
      ),
    );
  }
}
