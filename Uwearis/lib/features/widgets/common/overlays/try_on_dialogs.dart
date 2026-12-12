import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/generated/app_localizations.dart';
import 'app_dialog.dart';

/// Before leaving a screen mid-render (its Stop Waiting action or a system
/// back): the render isn't cancelled, and counts if it finishes. True to
/// leave. [title] / [body] replace the try-on wording for other AI work.
/// [closeWhen] closes the dialog (as Keep Waiting) once the work it asks
/// about has ended, so it never asks about something already done.
Future<bool> showStopWaitingDialog(
  BuildContext context, {
  String? title,
  String? body,
  Future<void>? closeWhen,
}) {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<bool>(
    context: context,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    builder: (ctx) => AppDialog(
      title: title ?? l10n.stopWaitingTitle,
      body: body ?? l10n.stopWaitingBody,
      primaryLabel: l10n.stopWaiting,
      onPrimary: () => Navigator.pop(ctx, true),
      secondaryLabel: l10n.keepWaiting,
      onSecondary: () => Navigator.pop(ctx, false),
    ),
  );
  final answer = Completer<bool>();
  navigator.push(route).then((stop) {
    if (!answer.isCompleted) answer.complete(stop == true);
  });
  closeWhen?.then((_) {
    if (answer.isCompleted) return;
    answer.complete(false);
    if (route.isCurrent) {
      route.navigator?.pop(false);
    } else if (route.isActive) {
      route.navigator?.removeRoute(route);
    }
  });
  return answer.future;
}

/// Before sending another render while the previous one's outcome can't be
/// checked — it may still finish, so this one may use another try-on. True
/// to send.
Future<bool> showRetryWhileUnknownDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final retry = await showDialog<bool>(
    context: context,
    builder: (ctx) => AppDialog(
      title: l10n.tryOnRetryUnknownTitle,
      body: l10n.tryOnRetryUnknownBody,
      primaryLabel: l10n.retry,
      onPrimary: () => Navigator.pop(ctx, true),
    ),
  );
  return retry == true;
}
