import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// "الله يرحمه" / "الله يرحمها": Arabic only, only when the gender is known
/// (never guessed) and the person's switch is on. Otherwise nothing.
class MercyLine extends StatelessWidget {
  const MercyLine({required this.person, this.textAlign, super.key});

  final Person person;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final line = switch (person.gender) {
      PersonGender.male => s.remembranceMercyMale,
      PersonGender.female => s.remembranceMercyFemale,
      null => null,
    };
    if (line == null ||
        !person.showMercyLine ||
        Localizations.localeOf(context).languageCode != 'ar') {
      return const SizedBox.shrink();
    }
    return Text(
      line,
      textAlign: textAlign,
      style: AppTextStyles.body.copyWith(color: context.hk.inkSoft),
    );
  }
}
