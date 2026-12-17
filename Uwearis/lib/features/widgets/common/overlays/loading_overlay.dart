import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import 'dialog_glass_panel.dart';

/// Full-screen blocking overlay for long AI/generation waits. Brief reads
/// should use `AppSpinner`: this one makes short waits feel slower.
class LoadingOverlay extends StatefulWidget {
  final String label;

  /// An optional way out under the spinner (e.g. cancel a long render): the
  /// overlay covers the toolbar, so its back button can't be reached.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Adds a white wash over the blur, for an overlay on a busy photo where
  /// the blur alone leaves the label and action hard to read.
  final bool frosted;

  const LoadingOverlay({
    super.key,
    required this.label,
    this.actionLabel,
    this.onAction,
    this.frosted = false,
  }) : assert((actionLabel == null) == (onAction == null));

  @override
  State<LoadingOverlay> createState() => _LoadingOverlayState();
}

class _LoadingOverlayState extends State<LoadingOverlay> {
  static const _dotInterval = Duration(milliseconds: 400);

  late final Timer _timer;
  int _dotCount = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      _dotInterval,
      (_) => setState(() => _dotCount = (_dotCount + 1) % 4),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Strips the label's own "…"/"..." so the dots can be animated.
  String get _baseLabel {
    final text = widget.label.trimRight();
    if (text.endsWith('…')) return text.substring(0, text.length - 1);
    if (text.endsWith('...')) return text.substring(0, text.length - 3);
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTextStyle.bold16.copyWith(
      color: AppColors.accent,
      decoration: TextDecoration.none,
    );
    final hasAction = widget.actionLabel != null;
    final frost = MediaQuery.highContrastOf(context)
        ? AppColors.scrimFrostHighContrast
        : AppColors.scrimFrost;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Container(
        // Non-null color makes it a hit target, blocking taps underneath.
        color: widget.frosted ? frost : Colors.transparent,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Balances the action below, so the spinner stays where every
            // other overlay has it.
            if (hasAction)
              const SizedBox(height: _actionGap + AppDimens.toolbarHeight),
            const _SpokeSpinner(size: 90),
            const SizedBox(height: 4),
            // Hidden dots are painted transparent so the width never jitters.
            Text.rich(
              TextSpan(
                style: textStyle,
                children: [
                  TextSpan(text: _baseLabel),
                  TextSpan(text: '.' * _dotCount),
                  TextSpan(
                    text: '.' * (3 - _dotCount),
                    style: const TextStyle(color: Color(0x00000000)),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (hasAction) ...[
              const SizedBox(height: _actionGap),
              _buildAction(),
            ],
          ],
        ),
      ),
    );
  }

  static const double _actionGap = 24;
  static const double _actionHeight = 40;

  /// A frosted white glass pill (the dialogs' glass) in a toolbar-height tap
  /// box.
  Widget _buildAction() {
    // The outer detector keeps the toolbar-height tap target; the ink sits
    // inside the glass panel, whose fill would otherwise cover it.
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onAction,
        child: SizedBox(
          height: AppDimens.toolbarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: (AppDimens.toolbarHeight - _actionHeight) / 2,
            ),
            child: DialogGlassPanel(
              borderRadius: BorderRadius.circular(AppDimens.pillRadius),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: widget.onAction,
                  customBorder: const StadiumBorder(),
                  child: SizedBox(
                    height: _actionHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          widget.actionLabel!,
                          style: AppTextStyle.semibold14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Private to [LoadingOverlay] on purpose, so it isn't reused for brief
/// loads.
class _SpokeSpinner extends StatefulWidget {
  final double size;

  const _SpokeSpinner({required this.size});

  @override
  State<_SpokeSpinner> createState() => _SpokeSpinnerState();
}

class _SpokeSpinnerState extends State<_SpokeSpinner>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 1000);

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _SpokeSpinnerPainter(progress: _controller.value),
          ),
        ),
      ),
    );
  }
}

class _SpokeSpinnerPainter extends CustomPainter {
  const _SpokeSpinnerPainter({required this.progress});

  /// 0..1, one full revolution per cycle.
  final double progress;

  static const _color = AppColors.accent;
  static const _spokeCount = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.shortestSide;

    final innerRadius = unit * 0.2;
    final outerRadius = unit * 0.3;
    final strokeWidth = unit * 0.075;

    // The bright spoke steps (doesn't glide) one slot per 1/12 cycle.
    final active = (progress * _spokeCount).floor() % _spokeCount;

    final paint = Paint()
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < _spokeCount; i++) {
      // How many slots this spoke sits behind the bright one (0 = bright).
      final behind = (active - i) % _spokeCount;
      final opacity = 1.0 - 0.83 * (behind / (_spokeCount - 1));

      final angle = (i / _spokeCount) * 2 * math.pi - math.pi / 2;
      final dir = Offset(math.cos(angle), math.sin(angle));

      canvas.drawLine(
        center + dir * innerRadius,
        center + dir * outerRadius,
        paint..color = _color.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpokeSpinnerPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// A blocking [LoadingOverlay] pushed as its own route on the root
/// navigator. [close] removes that route and nothing else: popping
/// "whatever is on top" after an await can close Session Expired, the login
/// page or the page beneath instead.
class ModalLoadingOverlay {
  ModalLoadingOverlay._(this._navigator, this._route);

  /// With [actionLabel] / [onAction], the overlay shows that way out under
  /// the spinner, and a system back runs [onAction] instead of popping it;
  /// [onAction] is expected to [close] it.
  factory ModalLoadingOverlay.show(
    BuildContext context, {
    required String label,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final overlay = LoadingOverlay(
      label: label,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (_) => onAction == null
          ? overlay
          : PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) onAction();
              },
              child: overlay,
            ),
    );
    navigator.push(route);
    return ModalLoadingOverlay._(navigator, route);
  }

  final NavigatorState _navigator;
  final Route<void> _route;

  /// Pops the overlay when it's on top; removes it from under whatever was
  /// pushed above it meanwhile; does nothing once it's gone (a system back,
  /// or a sign-out that replaced the whole stack).
  void close() {
    if (!_route.isActive) return;
    if (_route.isCurrent) {
      _navigator.pop();
    } else {
      _navigator.removeRoute(_route);
    }
  }
}
