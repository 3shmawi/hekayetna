import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:flutter/widgets.dart';

/// "1934 – 2021", from the exact dates or else the approximate texts; empty
/// when nothing is known.
String lifeYears(Person person, Locale locale) {
  final years = [
    person.birthDate?.year.toString() ?? person.approxBirthDate?.trim(),
    person.deathDate?.year.toString() ?? person.approxDeathDate?.trim(),
  ].nonNulls.where((t) => t.isNotEmpty).join(' – ');
  return localizedDigits(years, locale);
}

/// The ICU select value of a person's gender.
String genderKey(Person person) => person.gender?.name ?? 'other';
