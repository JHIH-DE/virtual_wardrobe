import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/providers/agent_status_provider.dart';

enum AgentAvatarStyle {
  /// On the page (the assistant's header).
  flat,

  /// Floating over content (the nav bar's center button): a light rim and
  /// a drop shadow.
  floating,
}

/// The assistant's mark — an asterisk on an accent disc — with [status]
/// drawn around it: a dot for a new suggestion, a turning arc while
/// working, a check when a task is ready.
class AgentAvatar extends StatefulWidget {
  final double size;
  final AgentStatus status;
  final AgentAvatarStyle style;

  const AgentAvatar({
    super.key,
    required this.size,
    this.status = AgentStatus.idle,
    this.style = AgentAvatarStyle.flat,
  });

  /// The asterisk's size relative to the disc, the same at every size.
  static const double glyphRatio = 0.62;

  static const Key suggestionDotKey = ValueKey('agentSuggestionDot');
  static const Key workingArcKey = ValueKey('agentWorkingArc');
  static const Key readyBadgeKey = ValueKey('agentReadyBadge');

  @override
  State<AgentAvatar> createState() => _AgentAvatarState();
}

class _AgentAvatarState extends State<AgentAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSpin();
  }

  @override
  void didUpdateWidget(AgentAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    final spin =
        widget.status == AgentStatus.working &&
        !MediaQuery.disableAnimationsOf(context);
    if (spin && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!spin && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final radius = size / 2;
    // A badge centred on the disc's edge, 45° off the vertical.
    final diagonal = radius * math.sqrt1_2;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: _buildDisc()),
          if (widget.status == AgentStatus.working)
            Positioned.fill(
              child: RotationTransition(
                key: AgentAvatar.workingArcKey,
                turns: _spin,
                child: CustomPaint(
                  painter: _WorkingArcPainter(strokeWidth: size * 0.045),
                ),
              ),
            ),
          if (widget.status == AgentStatus.newSuggestion)
            _badgeAt(
              key: AgentAvatar.suggestionDotKey,
              center: Offset(radius + diagonal, radius - diagonal),
              diameter: size * 0.26,
              color: AppColors.emphasis,
            ),
          if (widget.status == AgentStatus.ready)
            _badgeAt(
              key: AgentAvatar.readyBadgeKey,
              center: Offset(radius + diagonal, radius + diagonal),
              diameter: size * 0.38,
              color: AppColors.accent,
              child: Icon(
                Icons.check_rounded,
                size: size * 0.24,
                color: AppColors.textOnPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDisc() {
    final floating = widget.style == AgentAvatarStyle.floating;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
        border: floating
            // Outside the disc, so the accent area (and the glyph's share of
            // it) matches the flat style's.
            ? Border.all(
                color: AppColors.borderOnDark,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignOutside,
              )
            : null,
        boxShadow: floating
            ? const [
                BoxShadow(
                  color: AppColors.overlaySubtle,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Center(
        child: Icon(
          LucideIcons600.asterisk,
          size: widget.size * AgentAvatar.glyphRatio,
          color: AppColors.textOnPrimary,
        ),
      ),
    );
  }

  Widget _badgeAt({
    required Key key,
    required Offset center,
    required double diameter,
    required Color color,
    Widget? child,
  }) {
    return Positioned(
      key: key,
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.surface, width: 2),
        ),
        child: child == null ? null : Center(child: child),
      ),
    );
  }
}

/// A short arc hugging the disc from outside.
class _WorkingArcPainter extends CustomPainter {
  final double strokeWidth;

  const _WorkingArcPainter({required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final gap = strokeWidth * 1.2;
    final rect = (Offset.zero & size).inflate(gap + strokeWidth / 2);
    final paint = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi * 0.05, math.pi * 0.55, false, paint);
  }

  @override
  bool shouldRepaint(_WorkingArcPainter oldDelegate) =>
      oldDelegate.strokeWidth != strokeWidth;
}
