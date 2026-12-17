import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/unstyled_garments_provider.dart';
import '../../../core/providers/wardrobe_insights_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/garment_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/route_observer.dart';
import '../../../data/garment.dart';
import '../../../data/wardrobe_insights.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/adaptive_side_layout.dart';
import '../../widgets/common/app_divider.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/fields/chip_tab_row.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/swatch_dot.dart';
import '../../widgets/garment/garment_image.dart';
import '../../widgets/garment/garment_list_card.dart';
import 'garment_details_page.dart';

/// Wardrobe Insights (opened from My Closet's toolbar): read-only counts of
/// the whole wardrobe. Shares data with My Closet, never its UI state — the
/// category picked here is this page's own.
class WardrobeInsightsPage extends ConsumerStatefulWidget {
  const WardrobeInsightsPage({super.key});

  /// Color Palette's and Unstyled's categories, in My Closet's order; All
  /// (null) first. Socks and accessories are left out of the whole page (the
  /// backend doesn't count them either).
  static const paletteCategories = [
    GarmentCategory.top,
    GarmentCategory.bottom,
    GarmentCategory.outer,
    GarmentCategory.onePiece,
    GarmentCategory.shoes,
  ];

  /// The [paletteCategories] that hold a garment: a category tab is shown
  /// only when it has something to show.
  static List<GarmentCategory> categoriesIn(WardrobeInsights insights) => [
    for (final c in paletteCategories)
      if (insights.colorsIn(c).garmentCount > 0) c,
  ];

  /// Colours listed before Show All Colors.
  static const int collapsedColorCount = 6;

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const WardrobeInsightsPage()),
  );

  @override
  ConsumerState<WardrobeInsightsPage> createState() =>
      _WardrobeInsightsPageState();
}

class _WardrobeInsightsPageState extends ConsumerState<WardrobeInsightsPage>
    with RouteAware {
  AppLocalizations get _l10n => AppLocalizations.of(context);

  // Unstyled's own category (Color Palette keeps its own), held here so a
  // pull to refresh reaches the list on screen.
  GarmentCategory? _unstyledCategory;
  bool _openingGarment = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.listenManual(wardrobeInsightsProvider, (_, next) {
        if (isSettledAuthExpiry(next) && mounted) {
          AuthExpiredHandler.handle(context);
        }
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) routeObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // Back from a page opened over this one: changes made there were already
  // re-read; only a re-read that failed meanwhile needs another go.
  @override
  void didPopNext() {
    ref.read(wardrobeInsightsProvider.notifier).refreshIfStale();
    _liveUnstyled?.refreshIfStale();
  }

  /// The Unstyled list on screen, or null when its card isn't (an empty
  /// wardrobe): reading an unwatched auto-disposed list would only fetch it
  /// and drop it again.
  UnstyledGarmentsNotifier? get _liveUnstyled {
    final provider = unstyledGarmentsProvider(_unstyledCategory);
    return ref.exists(provider) ? ref.read(provider.notifier) : null;
  }

  Future<void> _refresh() async {
    try {
      await Future.wait([
        ref.read(wardrobeInsightsProvider.notifier).refresh(),
        ?_liveUnstyled?.refresh(),
      ]);
    } catch (e) {
      debugLog('WardrobeInsightsPage refresh failed: $e');
      if (!mounted) return;
      showAppSnackBar(
        context,
        apiErrorMessage(
          _l10n,
          e,
          fallback: _l10n.wardrobeInsightsRefreshFailed,
        ),
      );
    }
  }

  /// Garment Details needs the whole garment: the loaded closet's copy, or
  /// one read by id. Only the tap reads it.
  Future<void> _openGarment(UnstyledGarment item) async {
    if (_openingGarment) return;
    _openingGarment = true;
    try {
      final closet = ref.exists(garmentsProvider)
          ? ref.read(garmentsProvider).value
          : null;
      final cached = closet
          ?.where((g) => g.id == item.id && !g.isDeleted)
          .firstOrNull;
      final garment = cached ?? await GarmentService().getGarment(item.id);
      if (!mounted) return;
      if (garment.isDeleted) {
        _garmentUnavailable();
        return;
      }
      await GarmentDetailsPage.open(
        context,
        ref,
        garment,
        announceDelete: true,
      );
    } on AuthExpiredException {
      if (mounted) await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      return;
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        _garmentUnavailable();
      } else {
        showAppSnackBar(
          context,
          apiErrorMessage(_l10n, e, fallback: _l10n.failedToLoadGarments),
        );
      }
    } catch (e) {
      debugLog('WardrobeInsightsPage: failed to load garment ${item.id}: $e');
      if (!mounted) return;
      showAppSnackBar(
        context,
        apiErrorMessage(_l10n, e, fallback: _l10n.failedToLoadGarments),
      );
    } finally {
      _openingGarment = false;
    }
  }

  // Deleted or gone elsewhere: say so and re-read the list it was on.
  void _garmentUnavailable() {
    showAppSnackBar(context, _l10n.wardrobeGarmentUnavailable);
    _liveUnstyled?.refresh().catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final insights = ref.watch(wardrobeInsightsProvider);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(title: _l10n.wardrobeInsights),
      body: _buildBody(insights),
    );
  }

  Widget _buildBody(AsyncValue<WardrobeInsights> insights) {
    // Only a rebuild (a sign-in's invalidate, Retry) is ever loading — the
    // provider's own reloads keep the data — and the value it still carries
    // may be the previous account's.
    final value = insights.isLoading ? null : insights.value;
    if (value == null) {
      if (insights.hasError && !insights.isLoading) {
        return ErrorStateWidget(
          error: insights.error!,
          onRetry: () => ref.invalidate(wardrobeInsightsProvider),
        );
      }
      return const Center(child: AppSpinner());
    }
    // Unstyled's picked category that has emptied (its tab is gone) is dropped
    // for All, and stays dropped if it fills again.
    final unstyledCategory = _unstyledCategory;
    if (unstyledCategory != null &&
        !WardrobeInsightsPage.categoriesIn(value).contains(unstyledCategory)) {
      _unstyledCategory = null;
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: value.summary.totalGarments == 0
          ? EmptyStatePlaceholder(
              title: _l10n.wardrobeInsightsEmptyTitle,
              message: _l10n.wardrobeInsightsEmptyMessage,
              padding: const EdgeInsets.symmetric(horizontal: 32),
              fillAvailableSpace: true,
            )
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppDimens.pageGridPadding.copyWith(
                bottom:
                    AppDimens.pageGridPadding.bottom +
                    MediaQuery.paddingOf(context).bottom,
              ),
              // Not a lazy list: a card scrolled off would be disposed, and
              // with it the palette's category and the Unstyled pages read.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WardrobeOverviewCard(summary: value.summary),
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _ColorPaletteCard(insights: value),
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _UnstyledGarmentsCard(
                    insights: value,
                    category: _unstyledCategory,
                    onCategoryChanged: (c) =>
                        setState(() => _unstyledCategory = c),
                    onOpen: _openGarment,
                  ),
                ],
              ),
            ),
    );
  }
}

/// Never rounds a share to 0% or 100% that isn't, so it can't contradict
/// the counts beside it.
String _formatPercent(BuildContext context, double fraction) {
  if (fraction > 0 && fraction < 0.01) {
    return AppLocalizations.of(context).percentBelowOne;
  }
  final shown = fraction > 0.99 && fraction < 1 ? 0.99 : fraction;
  return NumberFormat.percentPattern(
    Localizations.localeOf(context).toString(),
  ).format(shown);
}

String _formatCount(BuildContext context, int count) =>
    NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    ).format(count);

/// Totals, outfit combinations and how much of the wardrobe is styled.
class _WardrobeOverviewCard extends StatelessWidget {
  final WardrobeSummary summary;

  const _WardrobeOverviewCard({required this.summary});

  static const double _barHeight = 6;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rate = summary.utilizationRate;
    final rateText = rate == null
        ? l10n.valueUnavailable
        : _formatPercent(context, rate);
    return AppCardShell(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      blurRadius: 16,
      title: l10n.wardrobeOverview,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatPair(
            first: (
              value: _formatCount(context, summary.totalGarments),
              label: l10n.wardrobeTotalGarments,
            ),
            second: (
              value: _formatCount(context, summary.outfitCombinations),
              label: l10n.wardrobeOutfitCombinations,
            ),
          ),
          const AppDivider(spacing: 16),
          Semantics(
            label: '${l10n.wardrobeUtilization}, $rateText',
            excludeSemantics: true,
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(l10n.wardrobeUtilization, style: AppTextStyle.medium14),
                  Text(rateText, style: AppTextStyle.bold22),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildBar(rate ?? 0),
          const SizedBox(height: 8),
          Text(
            l10n.wardrobeStyledUnstyled(
              summary.styledGarments,
              summary.unstyledGarments,
            ),
            style: AppTextStyle.regular13.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.wardrobeUtilizationHint,
            style: AppTextStyle.regular12.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(double fraction) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(_barHeight / 2),
      child: SizedBox(
        height: _barHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.borderSubtle),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction.clamp(0.0, 1.0),
              child: const ColoredBox(color: AppColors.emphasis),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Stat = ({String value, String label});

/// Two figures side by side; stacked once a label's longest word or a value
/// no longer fits half the row.
class _StatPair extends StatelessWidget {
  final _Stat first;
  final _Stat second;

  const _StatPair({required this.first, required this.second});

  static const double _gap = 16;
  static const TextStyle _valueStyle = AppTextStyle.bold22;
  static const TextStyle _labelStyle = AppTextStyle.regular13;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final half = (constraints.maxWidth - _gap) / 2;
        final fits = [first, second].every(
          (s) =>
              longestLatinWordWidth(s.label, _labelStyle, scaler) <= half &&
              longestLatinWordWidth(s.value, _valueStyle, scaler) <= half,
        );
        if (!fits) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStat(first),
              const SizedBox(height: 12),
              _buildStat(second),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildStat(first)),
            const SizedBox(width: _gap),
            Expanded(child: _buildStat(second)),
          ],
        );
      },
    );
  }

  Widget _buildStat(_Stat stat) {
    return Semantics(
      label: '${stat.label}, ${stat.value}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(stat.value, style: _valueStyle),
          const SizedBox(height: 2),
          Text(
            stat.label,
            style: _labelStyle.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// The colours of the whole wardrobe (All) or of one category: a band in
/// proportion, the list of colours, and the share of neutrals. Its category
/// is its own; it doesn't touch My Closet's.
class _ColorPaletteCard extends StatefulWidget {
  final WardrobeInsights insights;

  const _ColorPaletteCard({required this.insights});

  @override
  State<_ColorPaletteCard> createState() => _ColorPaletteCardState();
}

class _ColorPaletteCardState extends State<_ColorPaletteCard> {
  static const double _inset = 20;

  GarmentCategory? _category;
  bool _showAllColors = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  Widget build(BuildContext context) {
    final categories = WardrobeInsightsPage.categoriesIn(widget.insights);
    // A picked category that has emptied (its tab is gone) is dropped for All,
    // and stays dropped if it fills again.
    if (_category != null && !categories.contains(_category)) {
      _category = null;
      _showAllColors = false;
    }
    final category = _category;
    final distribution = category == null
        ? widget.insights.colors
        : widget.insights.colorsIn(category);
    return AppCardShell(
      padding: const EdgeInsets.fromLTRB(_inset, 16, _inset, 16),
      blurRadius: 16,
      title: _l10n.wardrobeColorPalette,
      childFullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _InsightCategoryTabs(
            categories: categories,
            selected: category,
            inset: _inset,
            onSelected: (c) => setState(() {
              _category = c;
              _showAllColors = false;
            }),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            child: distribution.garmentCount == 0
                ? EmptyStatePlaceholder(
                    message: _l10n.wardrobeEmptyCategory,
                    padding: const EdgeInsets.symmetric(vertical: 24),
                  )
                : _buildDistribution(distribution),
          ),
        ],
      ),
    );
  }

  Widget _buildDistribution(ColorDistribution distribution) {
    final colors = distribution.colors;
    final percents = wholePercentages([for (final c in colors) c.count]);
    final collapsible =
        colors.length > WardrobeInsightsPage.collapsedColorCount;
    final shown = collapsible && !_showAllColors
        ? WardrobeInsightsPage.collapsedColorCount
        : colors.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColorBand(colors: colors),
        const SizedBox(height: 8),
        for (var i = 0; i < shown; i++)
          _ColorRow(color: colors[i], percent: percents[i]),
        if (collapsible)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Center(
              child: TextActionButton(
                TextAction(
                  icon: _showAllColors ? Icons.expand_less : Icons.expand_more,
                  label: _showAllColors
                      ? _l10n.wardrobeShowFewerColors
                      : _l10n.wardrobeShowAllColors(colors.length),
                  onPressed: () =>
                      setState(() => _showAllColors = !_showAllColors),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A section's own category tabs (All first), in My Closet's order.
class _InsightCategoryTabs extends StatelessWidget {
  final List<GarmentCategory> categories;
  final GarmentCategory? selected;
  final ValueChanged<GarmentCategory?> onSelected;
  final double inset;

  const _InsightCategoryTabs({
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.inset,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The pill's label plus its vertical padding and border, never below a
    // touch target.
    final height = math.max(
      AppDimens.minTouchTarget,
      _lineHeight(context, AppTextStyle.semibold14) + 12,
    );
    return SizedBox(
      height: height,
      child: ChipTabRow<GarmentCategory?>(
        variant: ChipTabRowVariant.sheet,
        tabs: [null, ...categories],
        selected: selected,
        labelOf: (c) => c?.localizedLabel(context) ?? l10n.filterAll,
        onSelected: onSelected,
        padding: EdgeInsets.symmetric(horizontal: inset),
      ),
    );
  }
}

/// One line of [style] at the current text scale, merged with the ambient
/// text style as [Text] does.
double _lineHeight(BuildContext context, TextStyle style, {int lines = 1}) {
  final painter = TextPainter(
    text: TextSpan(
      text: List.filled(lines, 'Ag').join('\n'),
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}

String _colorName(
  AppLocalizations l10n,
  BuildContext context,
  GarmentColor? c,
) => c?.localizedLabel(context) ?? l10n.wardrobeColorUnknown;

class _ColorRow extends StatelessWidget {
  final ColorCount color;
  final int percent;

  const _ColorRow({required this.color, required this.percent});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = _colorName(l10n, context, color.color);
    final percentText = percent == 0 && color.count > 0
        ? l10n.percentBelowOne
        : _formatPercent(context, percent / 100);
    final count = _formatCount(context, color.count);
    return Semantics(
      label: '$name, $count, $percentText',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ColorSwatchDot(color: color.color),
            const SizedBox(width: 12),
            Expanded(child: Text(name, style: AppTextStyle.medium14)),
            const SizedBox(width: 8),
            Text(
              count,
              style: AppTextStyle.regular14.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 16),
            Text(percentText, style: AppTextStyle.bold14),
          ],
        ),
      ),
    );
  }
}

/// A garment colour's dot; null is an unidentified colour (striped, so it
/// can't be read as grey).
@visibleForTesting
class ColorSwatchDot extends StatelessWidget {
  final GarmentColor? color;
  final double size;

  const ColorSwatchDot({
    super.key,
    required this.color,
    this.size = defaultSize,
  });

  static const double defaultSize = 18;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    if (color == null) {
      return CustomPaint(
        size: Size.square(size),
        painter: const _UnidentifiedDotPainter(),
      );
    }
    return SwatchDot(
      color: color.color,
      gradient: color.gradient,
      size: size,
      borderColor: AppColors.borderStrong,
    );
  }
}

class _UnidentifiedDotPainter extends CustomPainter {
  const _UnidentifiedDotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final circle = Path()..addOval(rect);
    canvas.save();
    canvas.clipPath(circle);
    _paintColor(canvas, rect, null, sweep: true);
    canvas.restore();
    canvas.drawPath(
      circle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.borderStrong,
    );
  }

  @override
  bool shouldRepaint(_UnidentifiedDotPainter old) => false;
}

/// Every colour's share as one bar, in [colors]' order and in exact
/// proportion to its count.
@visibleForTesting
class ColorBand extends StatelessWidget {
  final List<ColorCount> colors;

  const ColorBand({super.key, required this.colors});

  static const double height = 14;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(double.infinity, height),
        painter: _ColorBandPainter(colors),
      ),
    );
  }
}

class _ColorBandPainter extends CustomPainter {
  final List<ColorCount> colors;

  const _ColorBandPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final total = colors.fold<int>(0, (sum, c) => sum + c.count);
    final outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    if (total > 0) {
      canvas.save();
      canvas.clipRRect(outline);
      final edges = <double>[];
      var left = 0.0;
      for (final c in colors) {
        final width = size.width * c.count / total;
        _paintColor(
          canvas,
          Rect.fromLTWH(left, 0, width, size.height),
          c.color,
          sweep: false,
        );
        left += width;
        edges.add(left);
      }
      final divider = Paint()
        ..color = AppColors.surface
        ..strokeWidth = 1;
      for (final x in edges.take(edges.length - 1)) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), divider);
      }
      canvas.restore();
    }
    canvas.drawRRect(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.borderStrong,
    );
  }

  @override
  bool shouldRepaint(_ColorBandPainter old) => old.colors != colors;
}

/// Fills [rect] with [color]: solid, multicolour as a gradient ([sweep]
/// for a dot, left to right for a band segment), unidentified as stripes.
void _paintColor(
  Canvas canvas,
  Rect rect,
  GarmentColor? color, {
  required bool sweep,
}) {
  if (color == null) {
    canvas.drawRect(rect, Paint()..color = AppColors.surface);
    final stripe = Paint()
      ..color = AppColors.hintText
      ..strokeWidth = 1.5;
    const step = 5.0;
    canvas.save();
    canvas.clipRect(rect);
    for (var x = rect.left - rect.height; x < rect.right; x += step) {
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset(x + rect.height, rect.top),
        stripe,
      );
    }
    canvas.restore();
    return;
  }
  final gradient = color.gradient;
  if (gradient == null) {
    canvas.drawRect(rect, Paint()..color = color.color);
    return;
  }
  final shader = sweep
      ? gradient.createShader(rect)
      : LinearGradient(colors: gradient.colors).createShader(rect);
  canvas.drawRect(rect, Paint()..shader = shader);
}

/// Garments in no saved outfit, oldest first, in a carousel read a page at
/// a time. Its category is its own; the count beside the title is the
/// backend's total for it.
class _UnstyledGarmentsCard extends ConsumerWidget {
  final WardrobeInsights insights;
  final GarmentCategory? category;
  final ValueChanged<GarmentCategory?> onCategoryChanged;
  final ValueChanged<UnstyledGarment> onOpen;

  const _UnstyledGarmentsCard({
    required this.insights,
    required this.category,
    required this.onCategoryChanged,
    required this.onOpen,
  });

  static const double _inset = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = unstyledGarmentsProvider(category);
    ref.listen(provider, (_, next) {
      if (isSettledAuthExpiry(next) && context.mounted) {
        AuthExpiredHandler.handle(context);
      }
    });
    final list = ref.watch(provider);
    // Loading again only after a sign-in's invalidate or Retry; what it
    // carries may be another account's or another category's.
    final value = list.isLoading ? null : list.value;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = UnstyledCarousel.cardWidthFor(
          constraints.maxWidth - _inset,
        );
        final height = UnstyledCarousel.heightFor(context, cardWidth);
        return AppCardShell(
          padding: const EdgeInsets.fromLTRB(_inset, 16, _inset, 16),
          blurRadius: 16,
          title: l10n.wardrobeUnstyledTitle,
          trailing: value == null
              ? null
              : Text(
                  l10n.wardrobeUnstyledCount(value.total),
                  style: AppTextStyle.medium14.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
          childFullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _InsightCategoryTabs(
                categories: WardrobeInsightsPage.categoriesIn(insights),
                selected: category,
                inset: _inset,
                onSelected: onCategoryChanged,
              ),
              const SizedBox(height: 12),
              _buildBody(context, ref, list, value, cardWidth, height),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<UnstyledGarments> list,
    UnstyledGarments? value,
    double cardWidth,
    double height,
  ) {
    final l10n = AppLocalizations.of(context);
    final provider = unstyledGarmentsProvider(category);
    void retry() => ref.invalidate(provider);
    if (value == null) {
      if (list.hasError && !list.isLoading) {
        if (list.error is AuthExpiredException) return SizedBox(height: height);
        return _buildLoadFailed(l10n, list.error!, retry);
      }
      return SizedBox(
        height: height,
        child: const Center(child: AppSpinner()),
      );
    }
    // With rows still to read the carousel's tail tile reads them, even when
    // every row so far was unreadable.
    final pending =
        value.hasMore || value.loadingMore || value.loadMoreError != null;
    if (value.items.isEmpty && !pending) {
      if (value.total > 0) {
        // Every row the backend listed was unreadable.
        return _buildLoadFailed(
          l10n,
          const FormatException('unreadable unstyled rows'),
          retry,
        );
      }
      final category = this.category;
      final hasGarments = category == null
          ? insights.summary.totalGarments > 0
          : insights.colorsIn(category).garmentCount > 0;
      return EmptyStatePlaceholder(
        message: hasGarments
            ? l10n.wardrobeUnstyledAllStyled
            : l10n.wardrobeEmptyCategory,
        padding: const EdgeInsets.symmetric(horizontal: _inset, vertical: 24),
      );
    }
    return UnstyledCarousel(
      // A category's list is its own: switching starts at its first card.
      key: ValueKey(category),
      garments: value,
      cardWidth: cardWidth,
      height: height,
      inset: _inset,
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
      onRetryMore: () => ref.read(provider.notifier).loadMore(retry: true),
      onOpen: onOpen,
    );
  }

  Widget _buildLoadFailed(
    AppLocalizations l10n,
    Object error,
    VoidCallback onRetry,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: ErrorStateWidget(
        error: error,
        message: l10n.wardrobeUnstyledLoadFailed,
        onRetry: onRetry,
      ),
    );
  }
}

/// One row of fixed-width cards; the next page is asked for a few cards
/// before the end. A list that changes underneath (a reload) keeps the
/// first card on screen in place, by id.
@visibleForTesting
class UnstyledCarousel extends StatefulWidget {
  final UnstyledGarments garments;
  final double cardWidth;
  final double height;
  final double inset;
  final VoidCallback onLoadMore;
  final VoidCallback onRetryMore;
  final ValueChanged<UnstyledGarment> onOpen;

  const UnstyledCarousel({
    super.key,
    required this.garments,
    required this.cardWidth,
    required this.height,
    required this.inset,
    required this.onLoadMore,
    required this.onRetryMore,
    required this.onOpen,
  });

  static const double gap = 12;
  static const double _minCardWidth = 110;
  static const double _maxCardWidth = 124;

  /// Cards left when the next page is asked for.
  static const int prefetchDistance = 5;

  /// About 2.5 cards in [visibleWidth], so the next one peeks in.
  static double cardWidthFor(double visibleWidth) =>
      (visibleWidth / 2.6 - gap).clamp(_minCardWidth, _maxCardWidth);

  static double heightFor(BuildContext context, double cardWidth) =>
      cardWidth +
      UnstyledGarmentCard.textGap +
      UnstyledGarmentCard.nameHeightFor(context) +
      UnstyledGarmentCard.lineGap +
      math.max(
        _lineHeight(context, UnstyledGarmentCard.colorStyle),
        UnstyledGarmentCard.dotSize,
      ) +
      // Room for the ink highlight's bottom edge.
      4;

  @override
  State<UnstyledCarousel> createState() => _UnstyledCarouselState();
}

class _UnstyledCarouselState extends State<UnstyledCarousel> {
  final _controller = ScrollController();
  bool _loadMoreScheduled = false;

  double get _stride => widget.cardWidth + UnstyledCarousel.gap;

  @override
  void didUpdateWidget(covariant UnstyledCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.garments.items;
    final after = widget.garments.items;
    if (identical(before, after) || before.isEmpty) return;
    if (!_controller.hasClients) return;
    // Pages appended: nothing before the visible card moved.
    if (after.length >= before.length &&
        before.isNotEmpty &&
        identical(after[before.length - 1], before.last)) {
      return;
    }
    final offset = _controller.offset;
    final first = ((offset - widget.inset) / _stride).floor().clamp(
      0,
      before.length - 1,
    );
    final within = offset - (widget.inset + first * _stride);
    final newIndex = {for (var i = 0; i < after.length; i++) after[i].id: i};
    // The first card on screen, or else the next one still there.
    int? anchor;
    for (var i = first; i < before.length && anchor == null; i++) {
      anchor = newIndex[before[i].id];
    }
    final target = anchor == null
        ? offset
        : math.max(0.0, widget.inset + anchor * _stride + within);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      _controller.jumpTo(
        target.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _maybeLoadMore(int index) {
    final g = widget.garments;
    if (_loadMoreScheduled || !g.hasMore || g.loadingMore) return;
    if (g.loadMoreError != null) return;
    if (index < g.items.length - UnstyledCarousel.prefetchDistance) return;
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMoreScheduled = false;
      if (mounted) widget.onLoadMore();
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.garments;
    final showTail = g.hasMore || g.loadingMore || g.loadMoreError != null;
    return SizedBox(
      height: widget.height,
      child: ListView.builder(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: widget.inset),
        itemExtent: _stride,
        itemCount: g.items.length + (showTail ? 1 : 0),
        itemBuilder: (context, i) {
          _maybeLoadMore(i);
          final Widget child = i < g.items.length
              ? UnstyledGarmentCard(
                  garment: g.items[i],
                  width: widget.cardWidth,
                  onTap: () => widget.onOpen(g.items[i]),
                )
              : _NextPageTile(
                  side: widget.cardWidth,
                  failed: g.loadMoreError != null && !g.loadingMore,
                  onRetry: widget.onRetryMore,
                );
          return Padding(
            padding: const EdgeInsetsDirectional.only(
              end: UnstyledCarousel.gap,
            ),
            child: child,
          );
        },
      ),
    );
  }
}

/// One garment of the Unstyled carousel: photo, name, colour.
@visibleForTesting
class UnstyledGarmentCard extends StatelessWidget {
  final UnstyledGarment garment;
  final double width;
  final VoidCallback onTap;

  const UnstyledGarmentCard({
    super.key,
    required this.garment,
    required this.width,
    required this.onTap,
  });

  static const TextStyle nameStyle = AppTextStyle.medium14;
  static const TextStyle colorStyle = AppTextStyle.regular12;
  static const double textGap = 8;
  static const double lineGap = 2;
  static const double dotSize = 10;
  static const double _radius = 12;

  /// One line, or two from [GarmentListCard.twoLineNameScale].
  static int nameLinesFor(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >=
          GarmentListCard.twoLineNameScale
      ? 2
      : 1;

  /// The name's slot: as tall as [nameLinesFor] lines, whatever the name, so
  /// every card's colour row sits at the same height.
  static double nameHeightFor(BuildContext context) =>
      _lineHeight(context, nameStyle, lines: nameLinesFor(context));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = garment.name.isNotEmpty
        ? garment.name
        : garment.category?.localizedLabel(context) ?? l10n.valueUnavailable;
    final color = _colorName(l10n, context, garment.color);
    return Semantics(
      button: true,
      label: '$name, $color',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: width,
              height: width,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(_radius),
              ),
              child: GarmentImage(
                url: garment.imageUrl,
                garmentId: garment.id,
                cacheKey: garment.imageCacheKey,
                memCacheWidth: 300,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: textGap),
            SizedBox(
              height: nameHeightFor(context),
              child: Text(
                name,
                maxLines: nameLinesFor(context),
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
            ),
            const SizedBox(height: lineGap),
            Row(
              children: [
                ColorSwatchDot(color: garment.color, size: dotSize),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    color,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: colorStyle.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// After the last card: a spinner while the next page loads, Retry when it
/// failed.
class _NextPageTile extends StatelessWidget {
  final double side;
  final bool failed;
  final VoidCallback onRetry;

  const _NextPageTile({
    required this.side,
    required this.failed,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox.square(
        dimension: side,
        child: failed
            ? Semantics(
                button: true,
                label: '${l10n.wardrobeUnstyledMoreFailed}, ${l10n.retry}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: onRetry,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.refresh, color: AppColors.icon),
                        const SizedBox(height: 4),
                        Flexible(
                          child: Text(
                            l10n.wardrobeUnstyledMoreFailed,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.regular12.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : const Center(child: AppSpinner(size: 28)),
      ),
    );
  }
}
