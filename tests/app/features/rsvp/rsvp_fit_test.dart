import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';

void main() {
  // The test font draws every character 1 em wide: 10 px at size 10.
  const style = TextStyle(fontSize: 10);

  testWidgets('the default anchor of groups fits about 85 % of the width', (
    tester,
  ) async {
    expect(rsvpCharsThatFit(style, 400, TextScaler.noScaling), 33);
  });

  testWidgets('the anchor ratio decides how many characters fit', (
    tester,
  ) async {
    int fit(double ratio) =>
        rsvpCharsThatFit(style, 400, TextScaler.noScaling, groupRatio: ratio);
    // Anchor and screen point both at 40 %: both edges meet the border.
    expect(fit(0.40), greaterThan(fit(0.35)));
    // Centred: the left part runs out of room first.
    expect(fit(0.50), lessThan(fit(0.35)));
    expect(fit(0.50), 29);
  });
}
