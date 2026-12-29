import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../common/nav_bar_tab.dart';
import '../common/overlays/picker_sheet.dart';

enum AssistantAttachmentSource { camera, photos, closet, outfits }

/// The message field's "+" menu; null if dismissed. [photos] offers Camera
/// and Photos.
Future<AssistantAttachmentSource?> showAssistantAttachmentSheet(
  BuildContext context, {
  required bool photos,
}) {
  final l10n = AppLocalizations.of(context);
  return showActionListSheet<AssistantAttachmentSource>(
    context,
    title: l10n.assistantAddToMessage,
    compact: true,
    actions: [
      if (photos) ...[
        SheetAction(
          value: AssistantAttachmentSource.camera,
          icon: LucideIcons400.camera,
          label: l10n.takePhotoLabel,
        ),
        SheetAction(
          value: AssistantAttachmentSource.photos,
          icon: LucideIcons400.image,
          label: l10n.assistantAttachPhotos,
        ),
      ],
      SheetAction(
        value: AssistantAttachmentSource.closet,
        iconAsset: NavBarIcon.closet.inactiveAsset,
        label: l10n.navCloset,
      ),
      SheetAction(
        value: AssistantAttachmentSource.outfits,
        iconAsset: NavBarIcon.outfits.inactiveAsset,
        label: l10n.navOutfits,
      ),
    ],
  );
}

enum AssistantCardAction { addToMessage, viewDetails }

/// A result card's long-press menu, titled with the item's name; null if
/// dismissed.
Future<AssistantCardAction?> showAssistantCardSheet(
  BuildContext context, {
  required String title,
}) {
  final l10n = AppLocalizations.of(context);
  return showActionListSheet<AssistantCardAction>(
    context,
    title: title,
    compact: true,
    actions: [
      SheetAction(
        value: AssistantCardAction.addToMessage,
        icon: LucideIcons400.plus,
        label: l10n.assistantAddToMessage,
      ),
      SheetAction(
        value: AssistantCardAction.viewDetails,
        icon: LucideIcons400.eye,
        label: l10n.assistantViewDetails,
      ),
    ],
  );
}
