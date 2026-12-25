import 'dart:async';

import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Keep their stories on this phone" on a person (spec 14); nothing while
/// stories are not kept on the phone.
class KeepPersonSwitch extends ConsumerWidget {
  const KeepPersonSwitch({required this.personId, super.key});

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(audioLibraryProvider);
    final shelf = ref.watch(audioShelfProvider)?.value;
    if (library == null || shelf == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsetsDirectional.only(top: AppDimens.sm),
      child: Material(
        type: MaterialType.transparency,
        child: SettingsSwitchRow(
          key: const Key('keep_person'),
          label: context.l10n.keepPersonStories,
          icon: AdaptiveIcons.onPhone(context),
          value: shelf.pinnedPeople.contains(personId),
          onChanged: (on) => unawaited(
            on
                ? library.pin(PinScope.person, personId)
                : library.unpin(PinScope.person, personId),
          ),
        ),
      ),
    );
  }
}
