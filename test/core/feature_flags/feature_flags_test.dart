import 'package:family_stories/core/feature_flags/feature_flags.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the new Home is on when analytics is off', () async {
    expect(
      await FeatureFlags.isEnabled(Flags.homeV2, defaultValue: true),
      isTrue,
    );
  });
}
