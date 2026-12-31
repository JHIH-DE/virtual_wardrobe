import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/nav_bar_tab.dart';
import 'assistant_attachment_strip.dart';

/// A message's price: a short [label], and the [description] a tap on it (or
/// a screen reader) gives.
typedef AssistantMessagePrice = ({String label, String description, bool free});

/// The assistant's message field: the mic, Send in its place once there is
/// text, Stop while a reply is streaming, and nothing to send while [enabled]
/// is false. Given a maximum height, the text scrolls in less space instead
/// of overflowing. Floats over the page on glass.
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

  /// A line above the text (a pause).
  final String? caption;

  /// What a message costs, before the mic / Send.
  final AssistantMessagePrice? price;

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
    this.price,
    required this.maxLength,
  });

  static const double _discSize = 36;
  static const Duration _sendAnimation = Duration(milliseconds: 260);

  /// The height it needs for its attachments and one line of text; with less,
  /// the text shrinks away.
  static double heightWithAttachments(BuildContext context) {
    final line = TextPainter(
      text: const TextSpan(text: ' ', style: AppTextStyle.medium16),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // A dense field pads its line by 4 above and below.
    final field = math.max(AppDimens.minTouchTarget, line.height + 8);
    line.dispose();
    const margins = 8.0 + 6 + 6;
    const strip = 6 + AssistantAttachmentThumbnail.size + 4;
    return margins +
        strip +
        field +
        math.max(12, MediaQuery.paddingOf(context).bottom);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hintColor = MediaQuery.highContrastOf(context)
        ? AppColors.textSecondary
        : AppColors.hintText;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: NavBarGlass(
          variant: NavBarGlassVariant.field,
          clipper: ShapeBorderClipper(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                attachments.isEmpty && caption == null
                    ? AppDimens.pillRadius
                    : AppDimens.dialogRadius,
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              onAddAttachment == null ? 20 : 6,
              6,
              6,
              6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
                    child: Text(
                      caption!,
                      textAlign: TextAlign.center,
                      style: AppTextStyle.regular13.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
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
                      if (price case final price?) _buildPrice(price),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, _) {
                          final duration =
                              MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : _sendAnimation;
                          final hasText = value.text.trim().isNotEmpty;
                          // Send / Stop takes the mic's place, except while it
                          // listens: the mic is how to stop it.
                          final micBeside =
                              onVoice != null &&
                              listening &&
                              (replying || (enabled && hasText));
                          final Widget trailing;
                          if (replying) {
                            trailing = _buildRoundButton(
                              key: const ValueKey('stop'),
                              tooltip: l10n.assistantStop,
                              icon: LucideIcons400.square,
                              onPressed: onStop,
                            );
                          } else if (enabled && hasText) {
                            trailing = _buildRoundButton(
                              key: const ValueKey('send'),
                              tooltip: l10n.assistantSend,
                              icon: LucideIcons400.arrowUp,
                              onPressed: onSend,
                            );
                          } else if (onVoice != null) {
                            trailing = KeyedSubtree(
                              key: const ValueKey('mic'),
                              child: _buildMic(l10n),
                            );
                          } else {
                            trailing = const SizedBox.shrink(
                              key: ValueKey('none'),
                            );
                          }
                          final trailingButton = AnimatedSize(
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
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (micBeside) _buildMic(l10n),
                              _LateTapGuard(
                                action: trailing.key!,
                                child: trailingButton,
                              ),
                            ],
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
      ),
    );
  }

  Widget _buildPrice(AssistantMessagePrice price) {
    return Tooltip(
      message: price.description,
      triggerMode: TooltipTriggerMode.tap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
        child: ExcludeSemantics(
          child: Text(
            price.label,
            style: AppTextStyle.regular13.copyWith(
              color: price.free ? AppColors.success : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMic(AppLocalizations l10n) => _buildDiscButton(
    tooltip: listening ? l10n.assistantVoiceStop : l10n.assistantVoiceInput,
    active: listening,
    icon: LucideIcons400.mic,
    onPressed: onVoice,
  );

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
          width: _discSize,
          height: _discSize,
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

/// Mic, Send and Stop share one spot: right after [action] changes, a tap was
/// meant for the previous one and does nothing.
class _LateTapGuard extends StatefulWidget {
  final Key action;
  final Widget child;

  const _LateTapGuard({required this.action, required this.child});

  @override
  State<_LateTapGuard> createState() => _LateTapGuardState();
}

class _LateTapGuardState extends State<_LateTapGuard> {
  static const Duration _guardTime = Duration(milliseconds: 400);

  Timer? _guard;

  @override
  void didUpdateWidget(_LateTapGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.action == widget.action) return;
    _guard?.cancel();
    _guard = Timer(_guardTime, () => setState(() => _guard = null));
  }

  @override
  void dispose() {
    _guard?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _guard != null, child: widget.child);
}
