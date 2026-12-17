import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/garment.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'adaptive_side_layout.dart';
import 'app_divider.dart';
import 'buttons/action_button.dart';
import 'cards/app_card_shell.dart';

/// Home's setup checklist for a user who hasn't finished onboarding (see
/// `WardrobeHomePage._isGettingStarted`). Rendered inside Home's scroll body, so it
/// owns no scroll container, page padding or nav-bar clearance.
class HomeGettingStartedView extends StatelessWidget {
  /// Name, gender, birthday and home location are all filled in.
  final bool hasAboutYou;

  /// A base model has been generated — try-on needs one.
  final bool hasVirtualModel;

  /// At least one active garment in each category.
  final bool hasTop;
  final bool hasBottom;
  final bool hasShoes;

  /// An established user can land here (incomplete closet) with outfits.
  final bool hasCreatedOutfit;

  /// Opens Personal Details in onboarding mode; its Done returns to this
  /// checklist.
  final VoidCallback onGetStarted;

  /// Opens Add Virtual Model directly once About You is already done.
  final VoidCallback onSetUpVirtualModel;

  final VoidCallback onAddClothing;
  final VoidCallback onCreateOutfit;

  const HomeGettingStartedView({
    super.key,
    required this.hasAboutYou,
    required this.hasVirtualModel,
    required this.hasTop,
    required this.hasBottom,
    required this.hasShoes,
    required this.hasCreatedOutfit,
    required this.onGetStarted,
    required this.onSetUpVirtualModel,
    required this.onAddClothing,
    required this.onCreateOutfit,
  });

  static const double _cardPadding = 20;
  static const double _rowGap = 16;

  bool get _closetReady => hasTop && hasBottom && hasShoes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.gettingStartedWelcomeTitle,
          style: AppTextStyle.bold24.copyWith(
            fontSize: 30,
            height: 1.15,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.gettingStartedWelcomeSubtitle,
          style: AppTextStyle.regular16.copyWith(
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppDimens.titleGap),
        _buildChecklistCard(context, l10n),
      ],
    );
  }

  Widget _buildChecklistCard(BuildContext context, AppLocalizations l10n) {
    return AppCardShell(
      padding: const EdgeInsets.all(_cardPadding),
      child: Column(
        children: [
          _ChecklistRow(
            label: l10n.gettingStartedAboutYouLabel,
            done: hasAboutYou,
          ),
          const AppDivider(spacing: _rowGap),
          _ChecklistRow(
            label: l10n.addVirtualModelTitle,
            done: hasVirtualModel,
          ),
          const AppDivider(spacing: _rowGap),
          _GarmentsChecklistSection(
            hasTop: hasTop,
            hasBottom: hasBottom,
            hasShoes: hasShoes,
            onAddClothing: onAddClothing,
          ),
          const AppDivider(spacing: _rowGap),
          _ChecklistRow(label: l10n.createOutfit, done: hasCreatedOutfit),
          const AppDivider(spacing: _rowGap),
          _buildCtaButton(l10n),
        ],
      ),
    );
  }

  /// One CTA that targets whichever step is next, named above it.
  Widget _buildCtaButton(AppLocalizations l10n) {
    final VoidCallback onPressed;
    final String nextStep;
    if (!hasAboutYou) {
      onPressed = onGetStarted;
      nextStep = l10n.gettingStartedAboutYouLabel;
    } else if (!hasVirtualModel) {
      onPressed = onSetUpVirtualModel;
      nextStep = l10n.addVirtualModelTitle;
    } else if (!_closetReady) {
      onPressed = onAddClothing;
      nextStep = l10n.gettingStartedAddGarmentsLabel;
    } else {
      onPressed = onCreateOutfit;
      nextStep = l10n.createOutfit;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.gettingStartedUpNext(nextStep),
          textAlign: TextAlign.center,
          style: AppTextStyle.regular14.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        _buildActionButton(l10n, onPressed),
      ],
    );
  }

  Widget _buildActionButton(AppLocalizations l10n, VoidCallback onPressed) {
    return ActionButton(
      label: hasAboutYou
          ? l10n.gettingStartedNextButton
          : l10n.gettingStartedGetStartedButton,
      onPressed: onPressed,
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  static const double iconGap = 10;

  final String label;
  final bool done;

  const _ChecklistRow({required this.label, required this.done});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ChecklistIcon(done: done),
        const SizedBox(width: iconGap),
        Expanded(child: Text(label, style: AppTextStyle.medium16)),
      ],
    );
  }
}

class _ChecklistIcon extends StatelessWidget {
  final bool done;
  final double size;

  const _ChecklistIcon({required this.done, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Icon(
      done ? Icons.check_circle : Icons.radio_button_unchecked,
      size: size,
      color: done ? AppColors.success : AppColors.iconSubtle,
    );
  }
}

class _GarmentsChecklistSection extends StatelessWidget {
  final bool hasTop;
  final bool hasBottom;
  final bool hasShoes;
  final VoidCallback onAddClothing;

  const _GarmentsChecklistSection({
    required this.hasTop,
    required this.hasBottom,
    required this.hasShoes,
    required this.onAddClothing,
  });

  bool get _allDone => hasTop && hasBottom && hasShoes;

  int get _doneCount => [hasTop, hasBottom, hasShoes].where((d) => d).length;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _ChecklistIcon(done: _allDone),
            const SizedBox(width: _ChecklistRow.iconGap),
            Expanded(
              child: AdaptiveSideLayout(
                sideEdge: AdaptiveSide.trailing,
                gap: 8,
                stackedGap: 4,
                content: Text(
                  l10n.gettingStartedAddGarmentsLabel,
                  style: AppTextStyle.medium16,
                ),
                side: Text(
                  l10n.gettingStartedGarmentsProgress(_doneCount, 3),
                  style: AppTextStyle.regular14.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildTiles(context),
      ],
    );
  }

  static const double _tileGap = 8;

  Widget _buildTiles(BuildContext context) {
    final tiles = [
      _GarmentTile(
        svg: _GarmentTile.topSvg,
        label: GarmentCategory.top.localizedLabel(context),
        done: hasTop,
        onTap: onAddClothing,
      ),
      _GarmentTile(
        svg: _GarmentTile.bottomSvg,
        label: GarmentCategory.bottom.localizedLabel(context),
        done: hasBottom,
        onTap: onAddClothing,
      ),
      _GarmentTile(
        svg: _GarmentTile.shoesSvg,
        label: GarmentCategory.shoes.localizedLabel(context),
        done: hasShoes,
        onTap: onAddClothing,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - _tileGap * 2) / 3;
        final widestLabel = tiles
            .map((t) => _GarmentTile.labelWidthFor(context, t.label))
            .reduce((a, b) => a > b ? a : b);
        if (widestLabel <= tileWidth - _GarmentTile.horizontalPadding * 2) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: _tileGap),
                Expanded(child: tiles[i]),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(height: _tileGap),
              tiles[i],
            ],
          ],
        );
      },
    );
  }
}

class _GarmentTile extends StatelessWidget {
  final String svg;
  final String label;
  final bool done;
  final VoidCallback onTap;

  const _GarmentTile({
    required this.svg,
    required this.label,
    required this.done,
    required this.onTap,
  });

  static const _svgHead =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="#000" stroke-width="1.5" stroke-linecap="round" '
      'stroke-linejoin="round">';

  // Lucide "shirt" (ISC).
  static const topSvg =
      '$_svgHead<path d="M20.38 3.46 16 2a4 4 0 0 1-8 0L3.62 3.46a2 2 0 0 0-1.34 '
      '2.23l.58 3.47a1 1 0 0 0 .99.84H6v10c0 1.1.9 2 2 2h8a2 2 0 0 0 2-2V10h2.15'
      'a1 1 0 0 0 .99-.84l.58-3.47a2 2 0 0 0-1.34-2.23z"/></svg>';

  static const bottomSvg =
      '$_svgHead<path d="M6.5 2.5h11l1.5 19h-5L12 9.5l-2 12H5z"/>'
      '<path d="M6.3 5.5h11.4"/><path d="M12 5.5v4"/></svg>';

  static const shoesSvg =
      '$_svgHead<path d="M2.5 18.5V8h3.5l1.5 2.5h3L15 13.5l3.5.8c2 .5 3.5 1.7 '
      '3.5 3.2v1z"/><path d="M2.5 16h19.5"/>'
      '<path d="M10 12l-1 1.5"/><path d="M12.5 12.8l-.8 1.2"/></svg>';

  static const double horizontalPadding = 6;
  static const TextStyle _labelStyle = AppTextStyle.medium14;

  static double labelWidthFor(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _labelStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pageBackground,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: done ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: horizontalPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.string(
                svg,
                width: 30,
                height: 30,
                colorFilter: const ColorFilter.mode(
                  AppColors.icon,
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(height: 6),
              Text(label, style: _labelStyle, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              _ChecklistIcon(done: done, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
