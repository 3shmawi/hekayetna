import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const code = ShortInviteCode('7K4QM9X');
  late SharedPreferences prefs;
  var now = DateTime(2026, 12, 25, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime(2026, 12, 25, 10);
    Auth.user.value = null;
    PendingJoin.load(prefs, enabled: true);
    PendingJoin.now = () => now;
    demoModeSignedInOverride = false;
  });
  tearDown(() {
    PendingJoin.reset();
    Auth.user.value = null;
    demoModeSignedInOverride = null;
  });

  String? redirect(String location) => appRedirect(Uri.parse(location));
  const signedIn = AppUser(id: 'u');

  test('keeps a code for under 24 hours only', () {
    PendingJoin.save(code);
    now = now.add(const Duration(hours: 23, minutes: 59));
    expect(PendingJoin.code, code.value);
    now = now.add(const Duration(minutes: 1));
    expect(PendingJoin.code, isNull);
    expect(prefs.getKeys(), isEmpty);
  });

  test('a clock set back a day does not keep it for ever', () {
    PendingJoin.save(code);
    now = now.subtract(const Duration(days: 1));
    expect(PendingJoin.code, isNull);
  });

  test('junk in storage is ignored', () async {
    await prefs.setString(PendingJoin.codeKey, '../../etc');
    await prefs.setInt(PendingJoin.timeKey, now.millisecondsSinceEpoch);
    expect(PendingJoin.code, isNull);
  });

  test('signing out forgets it; signing in does not', () {
    PendingJoin.save(code);
    Auth.user.value = signedIn;
    expect(PendingJoin.code, code.value);
    Auth.user.value = null;
    expect(PendingJoin.code, isNull);
  });

  test('a link opened signed out is kept and survives to Home once', () {
    expect(redirect('/j/7K4QM9X'), startsWith('/sign-in?from='));
    expect(PendingJoin.code, code.value);
    // The confirmation mail brought the person back, signed in.
    Auth.user.value = signedIn;
    expect(redirect('familystories://auth-callback?code=abc'), '/stories');
    expect(redirect('/stories'), '/join/7K4QM9X');
    // Back from the join screen: not again.
    expect(redirect('/stories'), isNull);
  });

  test('hostile links store nothing, and the flag off stores nothing', () {
    [
      '/j/..%2F..',
      '/join/%3Cscript%3E',
      '/j/7K4QM9X/extra',
      '/stories/7K4QM9X',
    ].forEach(redirect);
    expect(prefs.getKeys(), isEmpty);
    PendingJoin.enabled = false;
    redirect('/j/7K4QM9X');
    expect(prefs.getKeys(), isEmpty);
    Auth.user.value = signedIn;
    expect(redirect('/stories'), isNull);
  });

  test('links with the app’s own scheme become paths inside the app', () {
    Auth.user.value = signedIn;
    expect(redirect('familystories://join/7K4QM9X'), '/join/7K4QM9X');
    expect(redirect('familystories://j/7K4QM9X'), '/j/7K4QM9X');
    expect(redirect('familystories://settings'), '/settings');
    expect(redirect('familystories:///settings/storage'), '/settings/storage');
    expect(redirect('familystories://auth-callback?code=x'), '/stories');
    expect(redirect('familystories:////evil.example.com'), '/stories');
    // Another host name is only a path inside the app (not found).
    expect(redirect('familystories://evil.example.com'), '/evil.example.com');
    expect(redirect('https://evil.example.com/settings'), isNull);
  });
}
