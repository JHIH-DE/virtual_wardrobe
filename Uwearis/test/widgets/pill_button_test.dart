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

  Color? glassFill(WidgetTester tester) =>
      pillBoxes(tester).map((d) => d.color).nonNulls.firstOrNull;

  Iterable<CustomPaint> pillPaints(WidgetTester tester) =>
      tester.widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(PillButton),
          matching: find.byType(CustomPaint),
        ),
      );

  // The glass rim and the outer shadow are painted, not decorated.
  bool hasRim(WidgetTester tester) =>
      pillPaints(tester).any((p) => p.foregroundPainter != null);
  bool hasShadow(WidgetTester tester) =>
      pillPaints(tester).any((p) => p.painter != null);

  BackdropFilter blur(WidgetTester tester) => tester.widget<BackdropFilter>(
    find.descendant(
      of: find.byType(PillButton),
      matching: find.byType(BackdropFilter),
    ),
  );

  testWidgets('enabled: frosted glass, accent label, rim and shadow; taps '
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
    expect(fillColor(tester), Colors.transparent);
    expect(glassFill(tester), AppColors.pillFill);
    expect(labelColor(tester, 'Complete with AI'), AppColors.accent);
    expect(hasRim(tester), isTrue);
    expect(hasShadow(tester), isTrue);
    expect(blur(tester).enabled, isTrue);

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
    expect(glassFill(tester), isNull);
    expect(hasRim(tester), isFalse);
    expect(blur(tester).enabled, isFalse);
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
      AppColors.accent,
    );
    expect(
      tester.getCenter(find.byIcon(Icons.bar_chart_rounded)).dx,
      lessThan(tester.getCenter(find.text('View Match')).dx),
    );
  });

  testWidgets('Increase Contrast: opaque fill, no blur, rim kept', (
    tester,
  ) async {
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
    expect(fillColor(tester), AppColors.surface);
    expect(glassFill(tester), isNull);
    expect(blur(tester).enabled, isFalse);
    expect(hasRim(tester), isTrue);
  });
}
