import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/widgets/common/selection_check_dot.dart';
import 'package:uwearis/features/widgets/common/swatch_dot.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  BoxDecoration decorationOf(WidgetTester tester, Type type) =>
      tester
              .widget<Container>(
                find.descendant(
                  of: find.byType(type),
                  matching: find.byType(Container),
                ),
              )
              .decoration!
          as BoxDecoration;

  group('SwatchDot', () {
    testWidgets('a solid colour fills the dot', (tester) async {
      await tester.pumpWidget(
        host(const SwatchDot(color: AppColors.accent, size: 14)),
      );
      final d = decorationOf(tester, SwatchDot);
      expect(d.color, AppColors.accent);
      expect(d.gradient, isNull);
      expect(tester.getSize(find.byType(SwatchDot)), const Size.square(14));
    });

    testWidgets('a gradient wins over the colour (multicolor)', (tester) async {
      final multi = GarmentColor.multicolor;
      await tester.pumpWidget(
        host(SwatchDot(color: multi.color, gradient: multi.gradient, size: 18)),
      );
      final d = decorationOf(tester, SwatchDot);
      expect(d.color, isNull);
      expect(d.gradient, multi.gradient);
    });

    testWidgets('no colour leaves an empty ring', (tester) async {
      await tester.pumpWidget(
        host(const SwatchDot(size: 18, borderWidth: 1.2)),
      );
      final d = decorationOf(tester, SwatchDot);
      expect(d.color, isNull);
      expect((d.border! as Border).top.width, 1.2);
      expect((d.border! as Border).top.color, AppColors.borderSubtle);
    });

    testWidgets('shows its child (a picker check)', (tester) async {
      await tester.pumpWidget(
        host(
          const SwatchDot(
            color: AppColors.primary,
            size: 44,
            child: Icon(Icons.check),
          ),
        ),
      );
      expect(find.byIcon(Icons.check), findsOneWidget);
    });
  });

  group('SelectionCheckDot', () {
    testWidgets('selected: accent with a white check', (tester) async {
      await tester.pumpWidget(host(const SelectionCheckDot(selected: true)));
      expect(decorationOf(tester, SelectionCheckDot).color, AppColors.accent);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.check)).color,
        AppColors.textOnPrimary,
      );
    });

    testWidgets('unselected: plain white, no check', (tester) async {
      await tester.pumpWidget(host(const SelectionCheckDot(selected: false)));
      expect(decorationOf(tester, SelectionCheckDot).color, AppColors.surface);
      expect(find.byIcon(Icons.check), findsNothing);
    });
  });
}
