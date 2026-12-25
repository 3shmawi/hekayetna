import 'dart:convert';

import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The pending invites, on this phone only.
class PendingInviteStore {
  PendingInviteStore([Future<SharedPreferences> Function()? preferences])
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const key = 'share.pending_invites';

  final Future<SharedPreferences> Function() _preferences;

  /// Anything unreadable counts as nothing.
  Future<List<PendingInvite>> read() async {
    final raw = (await _preferences()).getString(key);
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          PendingInvite.fromJson(j as Map<String, dynamic>),
      ];
    } on Object {
      return const [];
    }
  }

  Future<void> write(List<PendingInvite> records) async {
    final prefs = await _preferences();
    if (records.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(
        key,
        jsonEncode([for (final r in records) r.toJson()]),
      );
    }
  }

  Future<void> clear() => write(const []);
}
