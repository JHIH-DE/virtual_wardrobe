import 'package:flutter/material.dart';

import '../../../../app/theme/app_text_styles.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../fields/app_text_field.dart';
import '../fields/code_point_limit_formatter.dart';
import 'app_dialog.dart';

/// The one-field dialog behind every rename flow. Confirm stays disabled while
/// the text is empty or unchanged, so a non-null result (trimmed) is always
/// a real change; null means cancelled. With [requireChange] false,
/// [initialValue] is a suggested name that can be confirmed as it is.
/// [maxLength] is in code points, like the backend's limits.
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String hint,
  String initialValue = '',
  String? confirmLabel,
  bool requireChange = true,
  int? maxLength,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        // The formatter lets text still being composed run over.
        final trimmed = maxLength == null
            ? value.text.trim()
            : CodePointLimitFormatter.truncate(value.text.trim(), maxLength);
        final hasChange =
            trimmed.isNotEmpty && (!requireChange || trimmed != initialValue);
        return AppDialog(
          title: title,
          content: TextField(
            controller: controller,
            autofocus: true,
            inputFormatters: [
              if (maxLength != null) CodePointLimitFormatter(maxLength),
            ],
            textCapitalization: TextCapitalization.sentences,
            style: AppTextStyle.bold14,
            decoration: appInputDecoration(hint: hint),
          ),
          primaryLabel: confirmLabel ?? l10n.save,
          onPrimary: hasChange ? () => Navigator.pop(ctx, trimmed) : null,
        );
      },
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  return result;
}
