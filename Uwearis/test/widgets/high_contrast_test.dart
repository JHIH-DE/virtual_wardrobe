import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/app/theme/app_glass.dart';
import 'package:uwearis/features/widgets/common/buttons/action_disc_button.dart';
import 'package:uwearis/features/widgets/common/buttons/circle_icon_button.dart';
import 'package:uwearis/features/widgets/common/cards/card_corner_badge.dart';
import 'package:uwearis/features/widgets/common/fields/app_search_bar.dart';
import 'package:uwearis/features/widgets/common/nav_bar_tab.dart';
import 'package:uwearis/features/widgets/common/overlays/dialog_glass_panel.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

void main() {
  Widget host(Widget child, {required bool highContrast}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(highContrast: highContrast),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );

  Iterable<BoxDecoration> decorations(WidgetTester tester, Finder within) =>
      tester
          .widgetList<DecoratedBox>(
            find.descendant(of: within, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>();

  Color? borderColor(BoxDecoration d) =>
      d.border is Border ? (d.border as Border).top.color : null;

  for (final highContrast in [false, true]) {
    group(highContrast ? 'Increase Contrast on' : 'Increase Contrast off', () {
      testWidgets('NavBarGlass field: even white fill, no sheen', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            const NavBarGlass(
              clipper: ShapeBorderClipper(shape: StadiumBorder()),
              variant: NavBarGlassVariant.field,
              child: SizedBox(width: 200, height: 56),
            ),
            highContrast: highContrast,
          ),
        );
        final boxes = decorations(tester, find.byType(NavBarGlass));
        expect(
          boxes.first.color,
          highContrast
              ? AppColors.glassFieldHighContrast
              : AppColors.glassField,
        );
        expect(boxes.every((d) => d.gradient == null), isTrue);
      });

      testWidgets('DialogGlassPanel: fill, rim and sheen', (tester) async {
        await tester.pumpWidget(
          host(
            const DialogGlassPanel(
              borderRadius: BorderRadius.zero,
              child: SizedBox.square(dimension: 40),
            ),
            highContrast: highContrast,
          ),
        );
        final boxes = decorations(tester, find.byType(DialogGlassPanel));
        final panel = boxes.firstWhere((d) => d.border != null);
        expect(
          panel.gradient,
          highContrast ? AppGlass.panelFillHighContrast : AppGlass.panelFill,
        );
        expect(
          borderColor(panel),
          highContrast
              ? AppColors.glassRimHighContrast
              : AppColors.borderSubtle,
        );
        expect(boxes.any((d) => d.gradient == AppGlass.sheen), !highContrast);
      });

      testWidgets('CircleIconButton: opaque disc, strong rim', (tester) async {
        await tester.pumpWidget(
          host(
            CircleIconButton(icon: const Icon(Icons.info), onPressed: () {}),
            highContrast: highContrast,
          ),
        );
        final boxes = decorations(tester, find.byType(CircleIconButton));
        final fill = boxes.firstWhere((d) => d.boxShadow != null);
        final rim = boxes.firstWhere((d) => d.border != null);
        expect(
          fill.color,
          highContrast ? AppColors.glassDiscHighContrast : null,
        );
        expect(fill.gradient == null, highContrast);
        expect(
          borderColor(rim),
          highContrast
              ? AppColors.glassRimHighContrast
              : AppColors.glassIconDiscRim,
        );
      });

      testWidgets('ActionDisc: opaque disc, strong rim', (tester) async {
        await tester.pumpWidget(
          host(
            const ActionDisc(child: Icon(Icons.add)),
            highContrast: highContrast,
          ),
        );
        final container = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(ActionDisc),
                matching: find.byType(Container),
              )
              .first,
        );
        final decoration = container.decoration! as BoxDecoration;
        expect(
          decoration.color,
          highContrast ? AppColors.glassDiscHighContrast : null,
        );
        expect(
          borderColor(decoration),
          highContrast
              ? AppColors.glassRimHighContrast
              : AppColors.glassActionDiscRim,
        );
      });

      testWidgets('CardCornerBadge: a translucent badge turns opaque', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            CardCornerBadge(
              icon: Icons.close,
              backgroundColor: AppColors.surfaceTranslucent,
              border: Border.all(color: AppColors.borderSubtle),
            ),
            highContrast: highContrast,
          ),
        );
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(CardCornerBadge),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.color!.a, highContrast ? 1 : lessThan(1));
        expect(
          borderColor(decoration),
          highContrast
              ? AppColors.glassRimHighContrast
              : AppColors.borderSubtle,
        );
      });

      testWidgets('LoadingOverlay: frosted wash', (tester) async {
        await tester.pumpWidget(
          host(
            const LoadingOverlay(label: 'Loading…', frosted: true),
            highContrast: highContrast,
          ),
        );
        final wash = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(LoadingOverlay),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          wash.color,
          highContrast
              ? AppColors.scrimFrostHighContrast
              : AppColors.scrimFrost,
        );
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('AppSearchBar: placeholder contrast', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            AppSearchBar(controller: controller, hint: 'Search'),
            highContrast: highContrast,
          ),
        );
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(
          field.decoration!.hintStyle!.color,
          highContrast ? AppColors.textSecondary : AppColors.hintText,
        );
      });
    });
  }
}
