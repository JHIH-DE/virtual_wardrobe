import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  Color labelColor(WidgetTester tester, String label) =>
      tester.widget<Text>(find.text(label)).style!.color!;

  Color? fillColor(WidgetTester tester) => tester
      .widget<TextButton>(find.byType(TextButton))
      .style!
      .backgroundColor!
      .resolve({});

  Iterable<BoxDecoration> pillBoxes(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(PillButton),
          matching: find.byType(DecoratedBox),
        ),
      )
      .map((b) => b.decoration)
      .whereType<BoxDecoration>();

  BoxDecoration? outline(WidgetTester tester) =>
      pillBoxes(tester).where((d) => d.border != null).firstOrNull;

  BoxDecoration? shadowBox(WidgetTester tester) =>
      pillBoxes(tester).where((d) => d.boxShadow != null).firstOrNull;

  testWidgets('enabled: light pill, dark label, hairline and shadow; taps '
      'fire onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        PillButton(
          icon: Icons.auto_awesome,
          label: 'Complete with AI',
          onPressed: () => taps++,
        ),
      ),
    );

    expect(find.text('Complete with AI'), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
    expect(fillColor(tester), AppColors.pillFill);
    expect(labelColor(tester, 'Complete with AI'), AppColors.pillForeground);
    final box = outline(tester)!;
    expect((box.border! as Border).top.color, AppColors.borderSubtle);
    expect(shadowBox(tester)!.boxShadow!.single.color, AppColors.shadowFaint);
    final blur = tester.widget<BackdropFilter>(
      find.descendant(
        of: find.byType(PillButton),
        matching: find.byType(BackdropFilter),
      ),
    );
    expect(blur.enabled, isTrue);

    await tester.tap(find.byType(PillButton));
    expect(taps, 1);
  });

  testWidgets('editorial: near-black fill, white label, no hairline', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        PillButton(
          icon: Icons.auto_awesome,
          label: 'Shop',
          variant: PillButtonVariant.editorial,
          onPressed: () {},
        ),
      ),
    );
    expect(fillColor(tester), AppColors.primary);
    expect(labelColor(tester, 'Shop'), AppColors.textOnPrimary);
    expect(outline(tester), isNull);
  });

  testWidgets('disabled: grey fill and hint label; taps are ignored', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        PillButton(
          icon: Icons.auto_awesome,
          label: 'Complete with AI',
          enabled: false,
          onPressed: () => taps++,
        ),
      ),
    );

    expect(fillColor(tester), AppColors.borderSubtle);
    expect(labelColor(tester, 'Complete with AI'), AppColors.hintText);

    await tester.tap(find.byType(PillButton));
    expect(taps, 0);
  });

  testWidgets('disabled with a disabledMessage: explains why above the pill', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        PillButton(
          icon: Icons.auto_awesome,
          label: 'Generate Outfit',
          enabled: false,
          disabledMessage: 'Missing a core item',
          onPressed: () {},
        ),
      ),
    );

    expect(find.text('Missing a core item'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Missing a core item')).dy,
      lessThan(tester.getTopLeft(find.text('Generate Outfit')).dy),
    );
  });

  testWidgets('enabled: a disabledMessage is not shown', (tester) async {
    await tester.pumpWidget(
      host(
        PillButton(
          icon: Icons.auto_awesome,
          label: 'Generate Outfit',
          disabledMessage: 'Missing a core item',
          onPressed: () {},
        ),
      ),
    );

    expect(find.text('Missing a core item'), findsNothing);
  });

  testWidgets('toggling enabled keeps the same button state', (tester) async {
    Widget pill(bool enabled) => host(
      PillButton(
        icon: Icons.auto_awesome,
        label: 'Analyze',
        enabled: enabled,
        onPressed: () {},
      ),
    );
    await tester.pumpWidget(pill(false));
    final before = tester.state(find.byType(TextButton));
    await tester.pumpWidget(pill(true));
    expect(tester.state(find.byType(TextButton)), same(before));
    await tester.pumpWidget(pill(false));
    expect(tester.state(find.byType(TextButton)), same(before));
  });

  testWidgets('an icon sits before the label, in the label colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        PillButton(
          label: 'View Match',
          icon: Icons.bar_chart_rounded,
          onPressed: () {},
        ),
      ),
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.bar_chart_rounded)).color,
      AppColors.pillForeground,
    );
    expect(
      tester.getCenter(find.byIcon(Icons.bar_chart_rounded)).dx,
      lessThan(tester.getCenter(find.text('View Match')).dx),
    );
  });

  testWidgets('Increase Contrast: the hairline passes 3:1', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: true),
            child: Scaffold(
              body: Center(
                child: PillButton(
                  icon: Icons.auto_awesome,
                  label: 'Analyze',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      (outline(tester)!.border! as Border).top.color,
      AppColors.glassRimHighContrast,
    );
    expect(fillColor(tester), AppColors.surface);
  });
}
