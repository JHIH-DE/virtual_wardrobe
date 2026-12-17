import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/cards/generated_image_card.dart';

import '../helpers/widget_harness.dart';

void main() {
  testWidgets('the empty state keeps its fixed height', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(
        body: GeneratedImageCard(hasAssignment: true, noImageMessage: 'None'),
      ),
    );
    // 140 plus the 1px border on each side.
    expect(tester.getSize(find.byType(GeneratedImageCard)).height, 142);
  });
}
