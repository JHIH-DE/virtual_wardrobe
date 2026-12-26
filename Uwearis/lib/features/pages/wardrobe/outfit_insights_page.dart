import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/providers/style_profile_provider.dart';
import '../../../core/providers/style_taste_provider.dart';
import '../../../core/providers/temperature_coverage_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/utils/api_error_text.dart' show featureDisabledErrorCode;
import '../../../data/style_taste.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/style_taste_dimension_localization.dart';
import '../../../l10n/style_type_localization.dart';
import '../../widgets/common/app_divider.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/cards/style_profile_pie_chart.dart';
import '../../widgets/common/cards/style_taste_radar_chart.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/outfit/temperature_coverage_card.dart';

/// 503: a recent analysis failed and the backend won't retry it for a while.
const _retryLaterErrorCode = 'STYLE_TASTE_RETRY_LATER';

/// Answers where retrying right away can't help (no Retry button), or null.
String? _notNowMessage(AppLocalizations l10n, Object error) {
  if (error is! ApiException) return null;
  return switch (error.errorCode) {
    _retryLaterErrorCode => l10n.outfitInsightsRetryLater,
    featureDisabledErrorCode => l10n.featureTemporarilyDisabled,
    _ => null,
  };
}

class OutfitInsightsPage extends ConsumerStatefulWidget {
  const OutfitInsightsPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const OutfitInsightsPage()),
  );

  @override
  ConsumerState<OutfitInsightsPage> createState() => _OutfitInsightsPageState();
}

class _OutfitInsightsPageState extends ConsumerState<OutfitInsightsPage> {
  bool _showStyleInsights = false;

  @override
  void initState() {
    super.initState();
    // Not autoDispose, so refresh on every visit. Post-frame: invalidating
    // inside initState touches ProviderScope before this element is mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Skipped while a fetch is still running: restarting it would make the
      // backend run the AI analysis again.
      if (!ref.read(styleTasteProfileProvider).isLoading) {
        ref.invalidate(styleTasteProfileProvider);
      }
      ref.invalidate(styleProfileProvider);
      _watchAuthExpiry(styleTasteProfileProvider);
      _watchAuthExpiry(styleProfileProvider);
      _watchAuthExpiry(temperatureCoverageProvider);
    });
  }

  /// `ErrorStateWidget` renders nothing for auth expiry, so without this the
  /// page would go blank instead of prompting to log in again.
  void _watchAuthExpiry<T>(ProviderListenable<AsyncValue<T>> provider) {
    ref.listenManual<AsyncValue<T>>(provider, (_, next) {
      if (isSettledAuthExpiry(next) && mounted) {
        AuthExpiredHandler.handle(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(title: l10n.outfitInsights),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ..._buildStyleSection(l10n),
          const SizedBox(height: AppDimens.sectionSpacing),
          _buildTemperatureCoverageCard(),
        ],
      ),
    );
  }

  List<Widget> _buildStyleSection(AppLocalizations l10n) {
    final profileAsync = ref.watch(styleTasteProfileProvider);
    return profileAsync.when(
      loading: () => [
        SizedBox(
          height: 240,
          child: LoadingOverlay(label: l10n.loadingOutfitInsightsEllipsis),
        ),
      ],
      error: (e, _) => [
        ErrorStateWidget(
          error: e,
          message: _notNowMessage(l10n, e),
          onRetry: _notNowMessage(l10n, e) != null
              ? null
              : () => ref.read(styleTasteProfileProvider.notifier).refresh(),
        ),
      ],
      data: (profile) => [
        _buildRadarCard(profile.preferences),
        const SizedBox(height: AppDimens.sectionSpacing),
        _buildStyleProfileCard(),
      ],
    );
  }

  /// Own fetch, like the style distribution card.
  Widget _buildTemperatureCoverageCard() {
    final coverageAsync = ref.watch(temperatureCoverageProvider);
    return TemperatureCoverageCard(
      coverage: coverageAsync.value,
      child: coverageAsync.hasError && !coverageAsync.isLoading
          ? ErrorStateWidget(
              error: coverageAsync.error!,
              onRetry: () => ref.invalidate(temperatureCoverageProvider),
            )
          : const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Center(child: AppSpinner()),
            ),
    );
  }

  Widget _buildRadarCard(List<StyleTastePreference> preferences) {
    final l10n = AppLocalizations.of(context);
    return AppCardShell(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      blurRadius: 16,
      title: l10n.styleTasteRadarCardTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) => Center(
              child: StyleTasteRadarChart(
                size: constraints.maxWidth,
                axes: [
                  for (final preference in preferences)
                    StyleTasteRadarAxis(
                      icon: preference.dimension.icon,
                      title: preference.dimension.title(context),
                      valueLabel: preference.dimension.poleLabel(
                        context,
                        preference.score,
                      ),
                      score: preference.score,
                    ),
                ],
              ),
            ),
          ),
          if (preferences.isNotEmpty) ...[
            if (_showStyleInsights)
              for (var i = 0; i < preferences.length; i++) ...[
                AppDivider(topSpacing: i == 0 ? 16 : 12, bottomSpacing: 12),
                _buildInsightRow(preferences[i]),
              ],
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Center(
                child: TextActionButton(
                  TextAction(
                    icon: _showStyleInsights
                        ? Icons.expand_less
                        : Icons.expand_more,
                    label: _showStyleInsights
                        ? l10n.hideStyleInsights
                        : l10n.showStyleInsights,
                    onPressed: () => setState(
                      () => _showStyleInsights = !_showStyleInsights,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Separate fetch, so a slow/failed request doesn't block the page.
  Widget _buildStyleProfileCard() {
    final l10n = AppLocalizations.of(context);
    final styleProfileAsync = ref.watch(styleProfileProvider);
    // An outfit can have several style tags, so the per-tag sum
    // over-counts; the center shows the real outfit total instead.
    final generalOutfitCount =
        ref
            .watch(outfitsProvider)
            .value
            ?.fold<int>(0, (sum, g) => sum + g.versionCount) ??
        0;

    return styleProfileAsync.when(
      loading: () =>
          _buildStyleProfileCardShell(const Center(child: AppSpinner())),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        final total = items.fold<int>(0, (sum, i) => sum + i.count);
        if (total == 0) {
          return _buildStyleProfileCardShell(
            Center(
              child: Text(
                l10n.noOutfitsYet,
                style: AppTextStyle.regular14.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          );
        }

        // Past ~6 slices a donut stops reading at a glance; fold the rest
        // into "Other".
        const maxDirectSlices = 5;
        final top = items.take(maxDirectSlices).toList();
        final otherCount = items
            .skip(maxDirectSlices)
            .fold<int>(0, (sum, i) => sum + i.count);
        final palette = AppColors.chartCategorical;

        final slices = [
          for (var i = 0; i < top.length; i++)
            StyleProfileSlice(
              label: top[i].style?.localizedName(context) ?? top[i].rawStyle,
              count: top[i].count,
              color: palette[i % palette.length],
            ),
          if (otherCount > 0)
            StyleProfileSlice(
              label: l10n.styleProfileOther,
              count: otherCount,
              color: AppColors.chartOther,
            ),
        ];

        final pie = StyleProfilePieChart(
          size: _pieSize,
          slices: slices,
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$generalOutfitCount', style: AppTextStyle.bold20),
              Text(
                l10n.navOutfits,
                style: AppTextStyle.regular12.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
        final legend = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final slice in slices)
              _buildStyleProfileLegendRow(slice, total),
          ],
        );
        return _buildStyleProfileCardShell(
          LayoutBuilder(
            builder: (context, constraints) {
              final besidePie = constraints.maxWidth - _pieSize - _pieLegendGap;
              if (besidePie >= _legendWidthNeeded(context, slices)) {
                return Row(
                  children: [
                    pie,
                    const SizedBox(width: _pieLegendGap),
                    Expanded(child: legend),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: pie),
                  const SizedBox(height: AppDimens.cardSpacing),
                  legend,
                ],
              );
            },
          ),
        );
      },
    );
  }

  static const double _pieSize = 120;
  static const double _pieLegendGap = 20;

  /// The widest legend row on one line: dot, gaps, name and "100%".
  double _legendWidthNeeded(
    BuildContext context,
    List<StyleProfileSlice> slices,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final widestName = slices.fold<double>(
      0,
      (w, s) => math.max(w, measure(s.label, AppTextStyle.regular14)),
    );
    return 10 + 8 + widestName + 8 + measure('100%', AppTextStyle.bold14);
  }

  Widget _buildStyleProfileLegendRow(StyleProfileSlice slice, int total) {
    final percent = (slice.count / total * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: slice.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              slice.label,
              style: AppTextStyle.regular14,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$percent%',
            style: AppTextStyle.bold14.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildStyleProfileCardShell(Widget child) {
    final l10n = AppLocalizations.of(context);
    return AppCardShell(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      blurRadius: 16,
      title: l10n.styleProfileCardTitle,
      child: child,
    );
  }

  Widget _buildInsightRow(StyleTastePreference preference) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(preference.dimension.icon, size: 20, color: AppColors.textPrimary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                preference.dimension.title(context),
                style: AppTextStyle.bold14,
              ),
              const SizedBox(height: 4),
              Text(
                preference.description ?? '',
                style: AppTextStyle.regular14.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
