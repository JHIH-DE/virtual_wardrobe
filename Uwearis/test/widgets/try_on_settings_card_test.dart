import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/outfit/try_on_settings_card.dart';

import '../helpers/widget_harness.dart';

void main() {
  testWidgets('screen readers hear what the switch controls', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(
      tester,
      TryOnSettingsCard(
        generateTryOn: true,
        onGenerateTryOnChanged: (_) {},
        selectedBackground: null,
        onBackgroundTap: () {},
      ),
    );

    expect(
      tester.getSemantics(find.byType(CupertinoSwitch)),
      isSemantics(
        label: 'Generate AI try-on image',
        isToggled: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
