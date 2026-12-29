import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_durations.dart';
import '../../../app/theme/app_glass.dart';

/// A nav bar tab's glyph pair: Icons8 SF Symbols-style Regular (inactive) /
/// Regular Filled (active) SVGs in `assets/icons/nav/`,
/// single-path black glyphs tinted at paint time by [NavBarTab]. Glyphs:
/// home, wardrobe (closet), jacket (outfits), airplane-take-off (trips), search
/// (both states: the set has no filled one), shopping-bag, like (saved),
/// inbox. Each viewBox is cropped to 57.8 of the 64 grid so the glyphs fill
/// the slot like the Forma set did. Source: https://icons8.com, paid
/// licence (no attribution needed).
enum NavBarIcon {
  home,
  closet,
  outfits,
  trips,
  search,
  bag,
  saved,
  inbox;

  String get activeAsset => 'assets/icons/nav/${name}_active.svg';
  String get inactiveAsset => 'assets/icons/nav/${name}_inactive.svg';
}

/// One tab of the frosted bottom nav bars ([WardrobeNavBar], [ExploreNavBar]).
/// The selected tab's highlight is painted by [NavBarTabRow], which slides it
/// between tabs.
class NavBarTab extends StatelessWidget {
  final NavBarIcon icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  /// How far the highlight reaches past this tab's content toward the bar's
  /// round end, so an outer tab's highlight follows the bar's outline at
  /// [highlightInset]. Set by [NavBarTabRow].
  final double _leadingReach;
  final double _trailingReach;

  const NavBarTab({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  }) : _leadingReach = 0,
       _trailingReach = 0;

  const NavBarTab._reaching({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    required double leadingReach,
    required double trailingReach,
  }) : _leadingReach = leadingReach,
       _trailingReach = trailingReach;

  NavBarTab _reachingTo({double leading = 0, double trailing = 0}) =>
      NavBarTab._reaching(
        icon: icon,
        label: label,
        isActive: isActive,
        onTap: onTap,
        leadingReach: leading,
        trailingReach: trailing,
      );

  /// From the tab's top edge to its icon's top.
  static const double _iconTop = 12;

  /// The gap between the tap highlight and the bar's top edge — and, via
  /// [NavBarTabRow], its bottom edge too, so the highlight is centered.
  static const double highlightInset = 6;
  static const double _horizontalPadding = 4;
  static const double _iconSize = 32;

  /// Under the icon.
  static const double _bottomPadding = 6;

  /// The pill highlight's end radius: concentric with the bar's round ends.
  static double highlightRadiusFor(BuildContext context) =>
      (heightFor(context) - highlightInset) / 2;

  /// This tab's height. Icons don't follow the text scale, so neither does it.
  static double heightFor(BuildContext context) =>
      _iconTop + _iconSize + _bottomPadding;

  /// The width this tab takes when nothing constrains it.
  static double naturalWidthFor(BuildContext context) =>
      _iconSize + 2 * _horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final color = isActive
        ? AppColors.icon
        : MediaQuery.highContrastOf(context)
        ? AppColors.textSecondary
        : AppColors.navBarInactive;
    final radius = BorderRadius.circular(highlightRadiusFor(context));
    return Semantics(
      selected: isActive,
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.only(top: highlightInset),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                _horizontalPadding + _leadingReach,
                _iconTop - highlightInset,
                _horizontalPadding + _trailingReach,
                _bottomPadding,
              ),
              child: Center(
                heightFactor: 1,
                child: _NavBarTabIcon(
                  icon: icon,
                  isActive: isActive,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tab's glyph: cross-fades between the outline and filled SVG, and gives a
/// short bounce when its tab becomes the selected one.
class _NavBarTabIcon extends StatefulWidget {
  final NavBarIcon icon;
  final bool isActive;
  final Color color;

  const _NavBarTabIcon({
    required this.icon,
    required this.isActive,
    required this.color,
  });

  @override
  State<_NavBarTabIcon> createState() => _NavBarTabIconState();
}

class _NavBarTabIconState extends State<_NavBarTabIcon>
    with SingleTickerProviderStateMixin {
  static const Duration _bounceDuration = Duration(milliseconds: 360);

  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: _bounceDuration,
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.18,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.18,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 60,
    ),
  ]).animate(_bounce);

  @override
  void didUpdateWidget(_NavBarTabIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _bounce.value = 0;
      } else {
        _bounce.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.isActive
        ? widget.icon.activeAsset
        : widget.icon.inactiveAsset;
    return ScaleTransition(
      scale: _scale,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppDurations.standard,
        // The SVGs keep Material's ~2/24 inner padding, so they fill the
        // whole slot like the Icon they replaced.
        child: SvgPicture.asset(
          asset,
          key: ValueKey(widget.isActive),
          width: NavBarTab._iconSize,
          height: NavBarTab._iconSize,
          colorFilter: ColorFilter.mode(widget.color, BlendMode.srcIn),
        ),
      ),
    );
  }
}

/// The content of a round-ended nav bar: its [NavBarTab]s (plus any
/// fixed-width [SizedBox] gap).
///
/// Normally the tabs split the bar evenly, [NavBarTab.highlightInset] in from
/// each end, so every highlight is the same pill. When that would push an
/// outer icon into the round end (narrow screen), tabs get [tabWidth] or
/// their own widths, each end inset just enough to clear the curve, and only
/// if even those don't fit do they shrink in proportion.
class NavBarTabRow extends StatefulWidget {
  static const double tabWidth = 60;

  /// How long the highlight takes to slide to a newly selected tab.
  static const Duration slideDuration = Duration(milliseconds: 320);

  final List<Widget> children;

  const NavBarTabRow({super.key, required this.children});

  /// The bar's height, and so twice its end radius, at [context]'s text
  /// scale.
  static double barHeightFor(BuildContext context) =>
      NavBarTab.heightFor(context) + NavBarTab.highlightInset;

  /// The sliding highlight behind the selected tab.
  static const Key highlightKey = ValueKey('NavBarTabRow.highlight');

  @override
  State<NavBarTabRow> createState() => _NavBarTabRowState();
}

class _NavBarTabRowState extends State<NavBarTabRow> {
  final _stackKey = GlobalKey();
  List<GlobalKey> _tabKeys = [];

  /// The selected tab's highlight, in the row's coordinates; null until the
  /// first layout has been measured.
  Rect? _highlight;
  int? _highlightedTab;

  /// Only a change of tab slides; a resize moves the highlight at once.
  bool _slide = false;

  List<Widget> get children => widget.children;

  @override
  Widget build(BuildContext context) {
    final tabCount = children.whereType<NavBarTab>().length;
    if (_tabKeys.length != tabCount) {
      _tabKeys = [for (var i = 0; i < tabCount; i++) GlobalKey()];
    }
    final radius = NavBarTab.highlightRadiusFor(context);
    final highlight = _highlight;
    return Stack(
      key: _stackKey,
      children: [
        if (highlight != null)
          AnimatedPositioned.fromRect(
            rect: highlight,
            duration: _slide && !MediaQuery.disableAnimationsOf(context)
                ? NavBarTabRow.slideDuration
                : Duration.zero,
            curve: Curves.easeOutCubic,
            child: IgnorePointer(
              child: DecoratedBox(
                key: NavBarTabRow.highlightKey,
                decoration: BoxDecoration(
                  color: Theme.of(context).highlightColor,
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
            ),
          ),
        _buildRow(context),
      ],
    );
  }

  /// Reads where the selected tab ended up and moves the highlight there.
  void _measureHighlight() {
    if (!mounted) return;
    final active = children.whereType<NavBarTab>().toList().indexWhere(
      (t) => t.isActive,
    );
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final tabBox = active < 0
        ? null
        : _tabKeys[active].currentContext?.findRenderObject() as RenderBox?;
    Rect? rect;
    if (stackBox != null && tabBox != null && tabBox.hasSize) {
      final origin = tabBox.localToGlobal(Offset.zero, ancestor: stackBox);
      rect = Rect.fromLTWH(
        origin.dx,
        origin.dy + NavBarTab.highlightInset,
        tabBox.size.width,
        tabBox.size.height - NavBarTab.highlightInset,
      );
    }
    if (rect == _highlight && active == _highlightedTab) return;
    setState(() {
      _slide =
          _highlight != null &&
          rect != null &&
          _highlightedTab != null &&
          active != _highlightedTab;
      _highlight = rect;
      _highlightedTab = active < 0 ? null : active;
    });
  }

  Widget _keyed(int tab, Widget child) =>
      KeyedSubtree(key: _tabKeys[tab], child: child);

  Widget _buildRow(BuildContext context) {
    final radius = NavBarTabRow.barHeightFor(context) / 2;
    // How far in from the bar's end the outline is at [fromCenter] above or
    // below its middle.
    double curveAt(double fromCenter) =>
        radius -
        math.sqrt(math.max(0, radius * radius - fromCenter * fromCenter));
    final iconTopCurve = curveAt(radius - NavBarTab._iconTop);
    final iconBottomCurve = curveAt(
      radius - NavBarTab.highlightInset - NavBarTab._bottomPadding,
    );

    // The inset an outer tab [w] wide needs so its centered icon clears the
    // curve.
    double endInset(double w, double natural) => [
      0.0,
      iconTopCurve - (w - NavBarTab._iconSize) / 2,
      iconBottomCurve - (w - NavBarTab._iconSize) / 2,
    ].reduce(math.max);

    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _measureHighlight(),
        );
        final natural = <double?>[];
        var fixed = 0.0;
        for (final child in children) {
          switch (child) {
            case NavBarTab():
              natural.add(NavBarTab.naturalWidthFor(context));
            case SizedBox(:final width?):
              natural.add(null);
              fixed += width;
            default:
              natural.add(null);
          }
        }
        final tabs = natural.whereType<double>().toList();
        final widest = tabs.fold(0.0, math.max);
        final available = constraints.maxWidth - fixed;

        double insets(List<double> widths) =>
            endInset(widths.first, tabs.first) +
            endInset(widths.last, tabs.last);
        bool fits(List<double> widths) =>
            widths.fold(0.0, (a, b) => a + b) + insets(widths) <= available;

        const inset = NavBarTab.highlightInset;
        final segment = (available - 2 * inset) / tabs.length;
        if (segment >= widest &&
            endInset(segment, tabs.first) <= inset &&
            endInset(segment, tabs.last) <= inset) {
          var t = 0;
          return Padding(
            padding: const EdgeInsets.fromLTRB(inset, 0, inset, inset),
            child: Row(
              children: [
                for (var i = 0; i < children.length; i++)
                  natural[i] == null
                      ? children[i]
                      : Expanded(child: _keyed(t++, children[i])),
              ],
            ),
          );
        }

        final equal = math.max(NavBarTabRow.tabWidth, widest);
        final List<double> widths;
        final bool shrink;
        if (fits([for (final _ in tabs) equal])) {
          widths = [for (final _ in tabs) equal];
          shrink = false;
        } else if (fits(tabs)) {
          widths = tabs;
          shrink = false;
        } else {
          // Scale the natural widths down until they and their end insets
          // fit; the insets grow as the outer tabs narrow, so iterate.
          var scaled = tabs;
          for (var i = 0; i < 4; i++) {
            final room = available - insets(scaled);
            final factor = room / tabs.fold(0.0, (a, b) => a + b);
            scaled = [for (final w in tabs) w * factor];
          }
          widths = scaled;
          shrink = true;
        }

        // The outer tabs' highlight reaches to [inset] from the bar's ends.
        final n = tabs.length;
        final startReach = math.max(
          0.0,
          endInset(widths.first, tabs.first) - inset,
        );
        final endReach = math.max(
          0.0,
          endInset(widths.last, tabs.last) - inset,
        );
        final least = [
          for (var i = 0; i < n; i++)
            widths[i] + (i == 0 ? startReach : 0) + (i == n - 1 ? endReach : 0),
        ];
        // Spare room widens the narrowest highlights first, so they come as
        // close to one width as the tabs allow.
        var highlights = least;
        if (!shrink) {
          final room = available - 2 * inset;
          var low = 0.0, high = room;
          for (var i = 0; i < 40; i++) {
            final mid = (low + high) / 2;
            final used = least.fold(0.0, (a, m) => a + math.max(m, mid));
            if (used <= room) {
              low = mid;
            } else {
              high = mid;
            }
          }
          highlights = [for (final m in least) math.max(m, low)];
        }

        // An outer tab's content stays centered in its highlight unless the
        // round end pushes it inward.
        ({double leading, double trailing}) reach(int t) {
          final spare = highlights[t] - widths[t];
          if (n == 1 || (t != 0 && t != n - 1)) {
            return (leading: 0, trailing: 0);
          }
          final outer = math.max(t == 0 ? startReach : endReach, spare / 2);
          final inner = math.max(0.0, spare - outer);
          return t == 0
              ? (leading: outer, trailing: inner)
              : (leading: inner, trailing: outer);
        }

        var t = 0;
        final row = <Widget>[
          for (var i = 0; i < children.length; i++)
            if (natural[i] == null)
              children[i]
            else
              _sized(
                child: _keyed(
                  t,
                  (children[i] as NavBarTab)._reachingTo(
                    leading: reach(t).leading,
                    trailing: reach(t).trailing,
                  ),
                ),
                width: highlights[t++],
                shrink: shrink,
              ),
        ];
        return Padding(
          padding: const EdgeInsets.fromLTRB(inset, 0, inset, inset),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: row,
          ),
        );
      },
    );
  }
}

Widget _sized({
  required Widget child,
  required double width,
  required bool shrink,
}) => shrink
    ? Flexible(flex: (width * 100).round(), child: child)
    : SizedBox(width: width, child: child);

enum NavBarGlassVariant {
  /// The nav bars' warm glass.
  bar,

  /// A text field's: evenly white, with a faint shadow.
  field,
}

/// The frosted-glass surface of the bottom nav bars and [WardrobeNavBar]'s
/// quick-action menu, in [clipper]'s outline: blurred page behind a tinted
/// fill with a top sheen, a lit top edge and shaded bottom edge for
/// thickness, a hairline rim, and a soft shadow.
class NavBarGlass extends StatelessWidget {
  final CustomClipper<Path> clipper;
  final NavBarGlassVariant variant;
  final Widget child;

  const NavBarGlass({
    super.key,
    required this.clipper,
    this.variant = NavBarGlassVariant.bar,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final isField = variant == NavBarGlassVariant.field;
    return CustomPaint(
      painter: _NavBarGlassShadowPainter(clipper, variant),
      foregroundPainter: _NavBarGlassRimPainter(
        clipper,
        highContrast: highContrast,
      ),
      child: ClipPath(
        clipper: clipper,
        child: BackdropFilter(
          filter: AppGlass.barBlur,
          child: DecoratedBox(
            decoration: isField
                ? BoxDecoration(
                    color: highContrast
                        ? AppColors.glassFieldHighContrast
                        : AppColors.glassField,
                  )
                : BoxDecoration(
                    gradient: highContrast
                        ? AppGlass.barFillHighContrast
                        : AppGlass.barFill,
                  ),
            child: DecoratedBox(
              decoration: highContrast || isField
                  ? const BoxDecoration()
                  : BoxDecoration(gradient: AppGlass.sheen),
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints only outside the outline: an elevation shadow would show through
/// the translucent glass and grey it.
class _NavBarGlassShadowPainter extends CustomPainter {
  final CustomClipper<Path> clipper;
  final NavBarGlassVariant variant;

  const _NavBarGlassShadowPainter(this.clipper, this.variant);

  @override
  void paint(Canvas canvas, Size size) {
    final outline = clipper.getClip(size);
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect((Offset.zero & size).inflate(48)),
      outline,
    );
    final isField = variant == NavBarGlassVariant.field;
    canvas
      ..save()
      ..clipPath(outside)
      ..drawPath(
        outline.shift(Offset(0, isField ? 4 : 6)),
        Paint()
          ..color = isField ? AppColors.shadowFaint : AppColors.shadowResting
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, isField ? 12 : 16),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_NavBarGlassShadowPainter oldDelegate) =>
      oldDelegate.clipper != clipper || oldDelegate.variant != variant;
}

class _NavBarGlassRimPainter extends CustomPainter {
  final CustomClipper<Path> clipper;
  final bool highContrast;

  const _NavBarGlassRimPainter(this.clipper, {required this.highContrast});

  @override
  void paint(Canvas canvas, Size size) {
    final outline = clipper.getClip(size);
    final bounds = Offset.zero & size;
    // Clipped to the outline, so only the inner half of each stroke shows.
    Paint innerEdge(List<Color> colors, List<double> stops) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      ).createShader(bounds);
    canvas
      ..save()
      ..clipPath(outline)
      ..drawPath(
        outline,
        innerEdge(
          [
            AppColors.glassEdgeHighlight,
            AppColors.glassEdgeHighlight.withValues(alpha: 0),
          ],
          const [0, 0.5],
        ),
      )
      ..drawPath(
        outline,
        innerEdge(
          [
            AppColors.glassEdgeShade.withValues(alpha: 0),
            AppColors.glassEdgeShade,
          ],
          const [0.5, 1],
        ),
      )
      ..restore()
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = highContrast
              ? AppColors.glassRimHighContrast
              : AppColors.borderSubtle,
      );
  }

  @override
  bool shouldRepaint(_NavBarGlassRimPainter oldDelegate) =>
      oldDelegate.clipper != clipper ||
      oldDelegate.highContrast != highContrast;
}
