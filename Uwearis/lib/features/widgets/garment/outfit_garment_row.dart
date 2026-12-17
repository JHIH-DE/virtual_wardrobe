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
import '../common/cards/card_title_line.dart';
import '../common/cards/category_tag.dart';
import '../common/cards/swipe_action_card.dart';
import 'garment_image.dart';
import 'garment_list_card.dart';

enum OutfitGarmentRowVariant {
  /// Its own card.
  card,

  /// A row inside one shared card ([OutfitGarmentList]).
  listItem,
}

/// A garment in an outfit being built (Create Outfit, Outfit Edit): photo,
/// name (one line until [GarmentListCard.twoLineNameScale], like the
/// closet's rows), category line ("Top · T-shirt", the sub-category by its
/// display label) and optional [details] tags, plus optional [trailing]
/// actions. The category line matches the Add Garment `AppListCard`'s
/// subtitle size.
///
/// When the widest word of the name, subtitle or a tag no longer fits
/// beside the photo at the current text size, the photo moves above the
/// text.
class OutfitGarmentRow extends ConsumerWidget {
  static const double minHeight = 84;
  static const double thumbnailWidth = 78;
  static const EdgeInsets _textPadding = EdgeInsets.fromLTRB(10, 8, 14, 8);

  static const TextStyle _nameStyle = AppTextStyle.bold14;

  /// [CategoryTag]'s label style and horizontal padding.
  static const TextStyle _tagStyle = AppTextStyle.bold12;
  static const double _tagPadding = 20;

  static final TextStyle _subtitleStyle = AppTextStyle.regular14.copyWith(
    color: AppColors.textSecondary,
  );

  final Garment garment;

  /// The outfit slot's category (can differ from [garment]'s own).
  final GarmentCategory category;

  /// Tags under the category line (Create Outfit: the try-on adjustments).
  final List<String> details;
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
    this.details = const [],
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
    ].join(' · ');
  }

  bool _photoStacks(BuildContext context, double width, String subtitle) {
    final scaler = MediaQuery.textScalerOf(context);
    final textWidth = width - thumbnailWidth - 1 - _textPadding.horizontal;
    final widest = [
      longestLatinWordWidth(garment.name, _nameStyle, scaler),
      longestLatinWordWidth(subtitle, _subtitleStyle, scaler),
      for (final d in details)
        longestLatinWordWidth(d, _tagStyle, scaler) + _tagPadding,
    ].reduce((a, b) => a > b ? a : b);
    return widest > textWidth;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = _subtitle(context, ref);
    final nameLines =
        MediaQuery.textScalerOf(context).scale(1) >=
            GarmentListCard.twoLineNameScale
        ? 2
        : 1;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          garment.name,
          style: _nameStyle,
          maxLines: nameLines,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: _subtitleStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (details.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in details) CategoryTag(label: d, wrapsLabel: true),
            ],
          ),
        ],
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
/// in one card under [title], split by hairlines (hidden beside a slid
/// row, whose own fill marks it off). [trailing] sits
/// beside the title (e.g. an Add action); [top] sits above the title,
/// followed by a hairline.
class OutfitGarmentList extends StatefulWidget {
  /// The header's and each list-item row's side inset.
  static const double inset = 16;

  final String title;
  final Widget? trailing;
  final List<Widget> rows;
  final Widget? top;

  const OutfitGarmentList({
    super.key,
    required this.title,
    required this.rows,
    this.trailing,
    this.top,
  });

  @override
  State<OutfitGarmentList> createState() => _OutfitGarmentListState();
}

class _OutfitGarmentListState extends State<OutfitGarmentList> {
  static const double inset = OutfitGarmentList.inset;

  // By row key, since a keyed row (and its slid state) moves when a row is
  // added or removed above it; an unkeyed row's state stays at its index.
  final Set<Key> _slidRows = {};

  Key _rowKey(int index) => widget.rows[index].key ?? ValueKey(index);

  @override
  void didUpdateWidget(OutfitGarmentList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = {for (var i = 0; i < widget.rows.length; i++) _rowKey(i)};
    _slidRows.removeWhere((k) => !keys.contains(k));
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    const divider = Divider(
      height: 1,
      thickness: 1,
      indent: inset,
      endIndent: inset,
      color: AppColors.borderSubtle,
    );
    const hiddenDivider = Divider(
      height: 1,
      thickness: 1,
      color: Colors.transparent,
    );
    final top = widget.top;
    return AppCardShell(
      top: top == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [top, divider],
            ),
      title: widget.title,
      trailing: widget.trailing,
      padding: EdgeInsets.fromLTRB(
        inset,
        4,
        widget.trailing == null ? inset : CardTitleLine.inset,
        0,
      ),
      headerGap: 0,
      childFullWidth: true,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              _slidRows.contains(_rowKey(i - 1)) ||
                      _slidRows.contains(_rowKey(i))
                  ? hiddenDivider
                  : divider,
            NotificationListener<SwipeActionSlideNotification>(
              onNotification: (n) {
                final key = _rowKey(i);
                setState(() {
                  n.isSlid ? _slidRows.add(key) : _slidRows.remove(key);
                });
                return true;
              },
              child: rows[i],
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
