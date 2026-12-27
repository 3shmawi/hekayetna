import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The members I hid; empty until the server answers.
final hiddenMembersProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(currentUserIdProvider);
  return (await ref.watch(safetyRepositoryProvider).hiddenMembers()).unwrap();
});
