import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/features/elder/presentation/elder_listen_view.dart';
import 'package:family_stories/features/elder/presentation/elder_record_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  testWidgets('listen: loading, empty and error with a big retry', (t) async {
    var retried = 0;
    Widget view({bool loading = false, bool failed = false}) => ElderListenView(
      items: const [],
      loading: loading,
      failed: failed,
      onBack: () {},
      onTap: (_) {},
      onRetry: () => retried++,
    );

    await t.pumpApp(view(loading: true));
    expect(find.text(l10nEn.elderLoading), findsOneWidget);

    await t.pumpApp(view());
    expect(find.text(l10nEn.elderEmpty), findsOneWidget);
    await t.expectAccessible();

    await t.pumpApp(view(failed: true));
    expect(find.text(l10nEn.elderLoadFailed), findsOneWidget);
    final retry = find.byKey(const Key('elder_retry'));
    expect(t.getSize(retry).height, greaterThanOrEqualTo(72));
    await t.tap(retry);
    expect(retried, 1);
  });

  testWidgets('saving shows a progress bar and a sentence', (t) async {
    await t.pumpApp(
      ElderSavingView(
        failed: false,
        progress: 0.5,
        onRetry: () {},
        onHome: () {},
      ),
    );
    expect(find.text(l10nEn.elderSaving), findsOneWidget);
    final bar = find.byType(LinearProgressIndicator);
    expect(t.getSize(bar).height, AppDimens.elderProgress);
    await t.expectAccessible();
  });
}
