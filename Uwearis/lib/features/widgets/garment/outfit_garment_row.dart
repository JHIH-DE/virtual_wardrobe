import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/sub_category_provider.dart';
import '../../../data/garment.dart';
import '../../../l10n/garment_localization.dart';
import '../common/adaptive_side_layout.dart';
import '../common/cards/app_card_shell.dart';
import '../common/cards/swipe_action_card.dart';
import 'garment_image.dart';

enum OutfitGarmentRowVariant {
  /// Its own card.
  card,

  /// A row inside one shared card ([OutfitGarmentList]).
  listItem,
}

/// A garment in an outfit being built (Create Outfit, Outfit Edit): photo,
/// name and category line ("Top · T-shirt", the sub-category by its
/// display label, then [subtitleSuffix]), plus optional [trailing] actions.
/// The category line matches the Add Garment `AppListCard`'s subtitle size.
///
/// When the name's or subtitle's widest word no longer fits beside the
/// photo at the current text size, the photo moves above the text.
class OutfitGarmentRow extends ConsumerWidget {
  static const double minHeight = 84;
  static const double thumbnailWidth = 78;
  static const EdgeInsets _textPadding = EdgeInsets.fromLTRB(10, 8, 14, 8);

  static const TextStyle _nameStyle = AppTextStyle.bold14;
  static final TextStyle _subtitleStyle = AppTextStyle.regular14.copyWith(
    color: AppColors.textSecondary,
  );

  final Garment garment;

  /// The outfit slot's category (can differ from [garment]'s own).
  final GarmentCategory category;
  final String? subtitleSuffix;
  final VoidCallback? onTap;

  /// Marks the photo with an error badge (the garment can't be used).
  final bool isInvalid;

  /// Beside the text, or below it once the text needs the width.
  final Widget? trailing;

  final OutfitGarmentRowVariant variant;

  const OutfitGarmentRow({
    super.key,
    required this.garment,
    required this.category,
    this.subtitleSuffix,
    this.onTap,
    this.isInvalid = false,
    this.trailing,
    this.variant = OutfitGarmentRowVariant.card,
  });

  String _subtitle(BuildContext context, WidgetRef ref) {
    final type = garment.style ?? garment.subCategory;
    return [
      category.localizedLabel(context),
      // Only a garment with a sub-category needs the lists.
      if (type.isNotEmpty) watchSubCategoryLabel(ref, context)(type),
      ?subtitleSuffix,
    ].join(' · ');
  }

  bool _photoStacks(BuildContext context, double width, String subtitle) {
    final scaler = MediaQuery.textScalerOf(context);
    final textWidth = width - thumbnailWidth - 1 - _textPadding.horizontal;
    final widest = [
      longestLatinWordWidth(garment.name, _nameStyle, scaler),
      longestLatinWordWidth(subtitle, _subtitleStyle, scaler),
    ].reduce((a, b) => a > b ? a : b);
    return widest > textWidth;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = _subtitle(context, ref);
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          garment.name,
          style: _nameStyle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: _subtitleStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    final textArea = Padding(
      padding: _textPadding,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: trailing == null
            ? text
            : AdaptiveSideLayout(
                sideEdge: AdaptiveSide.trailing,
                gap: 8,
                stackedGap: 4,
                side: trailing!,
                content: text,
              ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: minHeight),
        decoration: switch (variant) {
          OutfitGarmentRowVariant.card => BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowResting,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          OutfitGarmentRowVariant.listItem => null,
        },
        padding: variant == OutfitGarmentRowVariant.listItem
            ? const EdgeInsets.symmetric(horizontal: OutfitGarmentList.inset)
            : null,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (_photoStacks(context, constraints.maxWidth, subtitle)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: thumbnailWidth,
                    child: _photo(const EdgeInsets.all(8)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Container(height: 1, color: AppColors.borderSubtle),
                  ),
                  textArea,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: thumbnailWidth,
                    child: _photo(
                      variant == OutfitGarmentRowVariant.listItem
                          ? const EdgeInsets.fromLTRB(0, 8, 8, 8)
                          : const EdgeInsets.all(8),
                    ),
                  ),
                  if (variant == OutfitGarmentRowVariant.card)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(width: 1, color: AppColors.borderSubtle),
                    ),
                  Expanded(child: textArea),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _photo(EdgeInsets padding) => Padding(
    padding: padding,
    child: Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        // Positioned, so a tall photo doesn't stretch the row's height.
        Positioned.fill(
          child: GarmentImage(
            url: garment.imageUrl,
            garmentId: garment.id,
            cacheKey: garment.imageCacheKey,
            fit: BoxFit.contain,
          ),
        ),
        if (isInvalid)
          Positioned(
            top: -4,
            right: -4,
            child: Icon(
              Icons.error,
              size: 16,
              color: AppColors.error,
              shadows: [Shadow(color: AppColors.surface, blurRadius: 3)],
            ),
          ),
      ],
    ),
  );
}

/// [rows] (usually [OutfitGarmentRow]s with
/// [OutfitGarmentRowVariant.listItem], each possibly in a `SwipeActionCard`)
/// in one card under [title], each preceded by a hairline. [trailing] sits
/// beside the title (e.g. an Add action). A row slid open hides the
/// hairlines above and below it.
class OutfitGarmentList extends StatefulWidget {
  /// The header's and each list-item row's side inset.
  static const double inset = 16;

  final String title;
  final Widget? trailing;
  final List<Widget> rows;

  const OutfitGarmentList({
    super.key,
    required this.title,
    required this.rows,
    this.trailing,
  });

  @override
  State<OutfitGarmentList> createState() => _OutfitGarmentListState();
}

class _OutfitGarmentListState extends State<OutfitGarmentList> {
  final Set<int> _sliding = {};

  @override
  void didUpdateWidget(OutfitGarmentList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Rows are matched by position: one replaced by another key is disposed
    // without reporting it stopped sliding.
    final previous = oldWidget.rows;
    final rows = widget.rows;
    _sliding.removeWhere(
      (i) =>
          i >= rows.length ||
          i >= previous.length ||
          !Widget.canUpdate(previous[i], rows[i]),
    );
  }

  @override
  Widget build(BuildContext context) {
    const inset = OutfitGarmentList.inset;
    final trailing = widget.trailing;
    final rows = widget.rows;
    return AppCardShell(
      title: widget.title,
      trailing: trailing,
      padding: const EdgeInsets.fromLTRB(inset, 4, inset, 0),
      headerGap: 0,
      childFullWidth: true,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            Divider(
              height: 1,
              thickness: 1,
              indent: inset,
              endIndent: inset,
              color: _sliding.contains(i) || _sliding.contains(i - 1)
                  ? Colors.transparent
                  : AppColors.borderSubtle,
            ),
            NotificationListener<SwipeSlidingNotification>(
              onNotification: (n) {
                setState(() {
                  n.sliding ? _sliding.add(i) : _sliding.remove(i);
                });
                return true;
              },
              child: rows[i],
            ),
          ],
        ],
      ),
    );
  }
}
