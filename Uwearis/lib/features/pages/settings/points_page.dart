import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/utils/analytics.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../data/points.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/points_localization.dart';
import '../../widgets/common/app_svg_icon.dart';
import '../../widgets/common/app_divider.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/action_disc_button.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/overlays/app_dialog.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/points_amount.dart';
import '../../widgets/common/section_header.dart';
import 'points_activity_page.dart';

class _Plan {
  final String Function(AppLocalizations l10n) name;
  final int points;
  final int priceNtd;
  final bool isSubscription;
  final String Function(AppLocalizations l10n)? badge;

  const _Plan({
    required this.name,
    required this.points,
    required this.priceNtd,
    this.isSubscription = false,
    this.badge,
  });
}

/// Balance, daily grant and per-feature costs from `GET /points`. The plans
/// are still illustrative: there is no purchase flow yet.
class PointsPage extends ConsumerStatefulWidget {
  const PointsPage({super.key});

  @override
  ConsumerState<PointsPage> createState() => _PointsPageState();
}

class _PointsPageState extends ConsumerState<PointsPage> {
  // Plus grants [points] per day, not once.
  static final _plus = _Plan(
    name: (l) => l.pointsPlusTitle,
    points: 60,
    priceNtd: 199,
    isSubscription: true,
  );
  static final _packs = [
    _Plan(name: (l) => l.pointsPackSmall, points: 750, priceNtd: 99),
    _Plan(
      name: (l) => l.pointsPackStandard,
      points: 2500,
      priceNtd: 299,
      badge: (l) => l.pointsBadgePopular,
    ),
    _Plan(
      name: (l) => l.pointsPackLarge,
      points: 9000,
      priceNtd: 999,
      badge: (l) => l.pointsBadgeBestValue,
    ),
  ];
  static final _plans = [_plus, ..._packs];

  int _selectedIndex = _plans.indexOf(_packs[1]);

  AppLocalizations get _l10n => AppLocalizations.of(context);

  /// Extra points per NT$ compared with the smallest pack.
  int _bonusPercent(_Plan pack) {
    final base = _packs.first;
    final ratio = (pack.points * base.priceNtd) / (base.points * pack.priceNtd);
    return ((ratio - 1) * 100).round();
  }

  @override
  void initState() {
    super.initState();
    Analytics.paywallView();
    // The shell's copy may be from hours ago; show the balance as of now.
    unawaited(ref.read(pointsProvider.notifier).reloadPoints());
  }

  String get _actionLabel {
    final plan = _plans[_selectedIndex];
    final price = _l10n.pointsPrice(plan.priceNtd);
    return plan.isSubscription
        ? _l10n.pointsSubscribe('$price${_l10n.pointsPerMonth}')
        : _l10n.pointsContinue(price);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pointsProvider, (_, next) {
      if (isSettledAuthExpiry(next)) {
        AuthExpiredHandler.handle(context);
      }
    });
    final points = ref.watch(pointsProvider);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      extendBody: true,
      appBar: AppToolBar(
        title: _l10n.uwearisPoints,
        actions: [
          if (points.value case final summary? when summary.costs.isNotEmpty)
            ActionDiscButton(
              tooltip: _l10n.pointsCostsTitle,
              icon: const Icon(
                Icons.info_outline,
                size: ActionDisc.iconSize,
                color: AppColors.icon,
              ),
              onPressed: () => _showCosts(summary),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionButton(
        label: _actionLabel,
        onPressed: () {
          final plan = _plans[_selectedIndex];
          Analytics.purchaseTap(
            plan.isSubscription ? 'plus' : 'pack_${plan.points}',
          );
        },
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            BottomActionButton.scrollClearance(bodyContext),
          ),
          children: [
            _buildBalanceCard(points),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _openActivity,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _l10n.pointsViewActivity,
                      style: AppTextStyle.semibold16.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const AppSvgIcon(
                      SettingsIcons.arrowRight,
                      size: AppDimens.iconSmallSize,
                    ),
                  ],
                ),
              ),
            ),
            RadioGroup<int>(
              groupValue: _selectedIndex,
              onChanged: (i) {
                if (i != null) setState(() => _selectedIndex = i);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _buildPlanCard(
                    title: _l10n.pointsPlusSectionTitle,
                    subtitle: _l10n.pointsPlusSectionSubtitle,
                    plans: [_plus],
                  ),
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _buildPlanCard(
                    title: _l10n.pointsAddTitle,
                    subtitle: _l10n.pointsAddSubtitle,
                    plans: _packs,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimens.sectionSpacing),
            Text(
              _l10n.pointsOneTimeNote,
              style: AppTextStyle.regular14.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppDimens.sectionSpacing),
            AppListCard(
              onTap: _showHowPointsWork,
              showArrow: true,
              child: Text(_l10n.pointsHowItWorks, style: AppTextStyle.bold16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceCard(AsyncValue<PointsSummary> points) {
    final summary = points.value;
    final secondary = AppTextStyle.regular14.copyWith(
      color: AppColors.textSecondary,
    );
    final Widget amount;
    if (summary != null) {
      amount = _buildPointsAmount(summary.balance, fontSize: 40);
    } else if (points.hasError) {
      amount = ErrorStateWidget(
        error: points.error!,
        onRetry: () => ref.read(pointsProvider.notifier).refresh(),
      );
    } else {
      amount = const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: AppSpinner(),
      );
    }
    final expiresAt = summary?.subscriptionExpiresAt;
    return AppCardShell(
      padding: const EdgeInsets.all(20),
      title: _l10n.pointsAvailable,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          amount,
          if (summary != null) ...[
            if (summary.nextGrant > 0) ...[
              const SizedBox(height: 8),
              Text(
                _l10n.pointsNextGrantHint(
                  summary.nextGrant,
                  clockLabel(summary.nextClaimAt),
                ),
                style: secondary,
              ),
            ] else if (summary.dailyGrant > 0) ...[
              const SizedBox(height: 8),
              Text(_l10n.pointsLastGrantToday, style: secondary),
            ],
            if (summary.subscriptionActive && expiresAt != null) ...[
              const SizedBox(height: 4),
              Text(
                _l10n.pointsPlusActiveUntil(
                  DateFormat.yMMMd(_l10n.localeName).format(expiresAt),
                ),
                style: AppTextStyle.bold14.copyWith(color: AppColors.emphasis),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// One row per feature as the user sees it, most expensive first; a row
  /// of several actions (Match a Look's reference analysis + matching run in
  /// one flow) shows their sum. Ties keep this order.
  static final _costRows = <_CostRow>[
    _CostRow.single(PointsAction.tryOn),
    _CostRow.single(PointsAction.baseModel),
    _CostRow.single(PointsAction.flatLay),
    _CostRow.single(PointsAction.tripOutfits),
    _CostRow.single(PointsAction.outfitAdvice),
    _CostRow((l) => l.pointsCostsMatchLook, const [
      PointsAction.matchLookReference,
      PointsAction.matchLookMatch,
    ]),
    _CostRow.single(PointsAction.closetAnalysis),
    _CostRow.single(PointsAction.tripPacking),
    _CostRow.single(PointsAction.garmentAnalysis),
  ];

  void _showCosts(PointsSummary summary) {
    final priced = [
      for (final (i, row) in _costRows.indexed)
        if (row.costIn(summary) case final cost?)
          (i, row.label(_l10n), cost, row.freePerDayIn(summary)),
    ]..sort((a, b) => a.$3 != b.$3 ? b.$3.compareTo(a.$3) : a.$1 - b.$1);
    showDialog<void>(
      context: context,
      builder: (_) => AppDialog(
        title: _l10n.pointsCostsTitle,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _l10n.pointsCostsSubtitle,
              textAlign: TextAlign.center,
              style: AppTextStyle.medium16,
            ),
            const SizedBox(height: AppDimens.sectionSpacing - 12),
            for (final (_, label, cost, free) in priced)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: AppTextStyle.regular16),
                          if (free > 0)
                            Text(
                              _l10n.pointsCostsFreePerDay(free),
                              style: AppTextStyle.regular13.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    PointsAmount(cost, style: AppTextStyle.bold16),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsAmount(
    int points, {
    required double fontSize,
    String? unit,
  }) {
    return Text.rich(
      TextSpan(
        style: AppTextStyle.bold24.copyWith(fontSize: fontSize, height: 1.2),
        children: [
          PointsAmount.span(context, points, fontSize: fontSize),
          if (unit != null)
            TextSpan(
              text: ' $unit',
              style: AppTextStyle.regular14.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.tagBackground,
        borderRadius: BorderRadius.circular(AppDimens.pillRadius),
      ),
      child: Text(
        label,
        style: AppTextStyle.bold12.copyWith(color: AppColors.tagText),
      ),
    );
  }

  /// One white card: header, then [plans] as divided rows.
  Widget _buildPlanCard({
    required String title,
    required String subtitle,
    required List<_Plan> plans,
  }) {
    const inset = EdgeInsets.symmetric(horizontal: 16);
    // Not AppCardShell's title: the option rows need the card's zero padding
    // so their tap ink spans its full width, while the header is inset.
    return AppCardShell(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: SectionHeader(title: title, subtitle: subtitle),
          ),
          const Padding(
            padding: inset,
            child: AppDivider(topSpacing: 16, bottomSpacing: 0),
          ),
          for (final (i, plan) in plans.indexed) ...[
            if (i > 0)
              const Padding(padding: inset, child: AppDivider(spacing: 0)),
            _buildPlanOption(_plans.indexOf(plan)),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanOption(int index) {
    final plan = _plans[index];
    final secondary = AppTextStyle.regular14.copyWith(
      color: AppColors.textSecondary,
    );
    final badge = plan.badge?.call(_l10n);
    final bonus = plan.isSubscription ? 0 : _bonusPercent(plan);

    final details = plan.isSubscription
        ? [
            Text(plan.name(_l10n), style: AppTextStyle.bold18),
            const SizedBox(height: 4),
            _buildPointsAmount(
              plan.points,
              fontSize: 26,
              unit: _l10n.pointsPerDay,
            ),
            const SizedBox(height: 4),
            Text(_l10n.pointsPlusDetail, style: secondary),
          ]
        : [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(plan.name(_l10n), style: secondary),
                if (badge != null) _buildBadge(badge),
              ],
            ),
            const SizedBox(height: 2),
            _buildPointsAmount(plan.points, fontSize: 26),
            if (bonus > 0) ...[
              const SizedBox(height: 2),
              Text(
                _l10n.pointsBonus(bonus),
                style: AppTextStyle.bold12.copyWith(color: AppColors.emphasis),
              ),
            ],
          ];

    // Material, not the card's decoration, so the ink splash stays visible.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _selectedIndex = index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 20, 16),
          child: Row(
            children: [
              Radio<int>(value: index, activeColor: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: details,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _l10n.pointsPrice(plan.priceNtd),
                    style: AppTextStyle.semibold16,
                  ),
                  if (plan.isSubscription)
                    Text(_l10n.pointsPerMonth, style: secondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openActivity() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PointsActivityPage()),
    );
  }

  void _showHowPointsWork() {
    showDialog<void>(
      context: context,
      builder: (_) => AppDialog(
        title: _l10n.pointsHowItWorks,
        body: _l10n.pointsHowItWorksBody,
      ),
    );
  }
}

class _CostRow {
  final String Function(AppLocalizations) label;
  final List<PointsAction> actions;

  const _CostRow(this.label, this.actions);

  _CostRow.single(PointsAction action)
    : label = action.localizedLabel,
      actions = [action];

  int freePerDayIn(PointsSummary summary) =>
      actions.length == 1 ? summary.freePerDayOf(actions.single) : 0;

  /// Null unless the backend prices every action of the row.
  int? costIn(PointsSummary summary) {
    var total = 0;
    for (final action in actions) {
      final cost = summary.costOf(action);
      if (cost == null) return null;
      total += cost;
    }
    return total;
  }
}
