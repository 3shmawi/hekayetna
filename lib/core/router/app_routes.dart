/// Every route path in one place. Each path is also a deep link:
/// `familystories://<path>` and, once the domain is verified,
/// `https://example.com<path>`. Document new paths in
/// docs/deep_links.md.
abstract final class AppRoutes {
  /// The app's default destination: the stories feed.
  static const String home = stories;
  static const stories = '/stories';
  static const search = '/stories/search';
  static const record = '/record';
  static const family = '/family';
  static const settings = '/settings';
  static const storage = '/settings/storage';

  /// Download our stories (spec 18), signed-in only.
  static const export = '/settings/export';
  static const signIn = '/sign-in';
  static const account = '/account';
  static const newPassword = '/new-password';
  static const welcome = '/welcome';
  static const invite = '/family/invite';

  /// People and members: the directory list, add a person, remove members.
  static const familyManage = '/family/manage';
  static const join = '/join';
  static String joinWith(String code) => '/join/$code';

  /// The short form of [join] in invite links (spec 16).
  static const joinShort = '/j';
  static const prompts = '/prompts';

  /// A memory (spec 15), from a notification or a link.
  static const memories = '/memories';
  static String memory(String kind, String id) => '$memories/$kind/$id';
  static const reminders = '/settings/reminders';

  /// Elder mode (spec 08).
  static const elderHome = '/easy';
  static const elderListen = '/easy/listen';
  static const elderRecord = '/easy/record';

  /// Nested paths (used with `context.push`, never as branch roots).
  static String storyDetail(String id) => '/stories/$id';

  /// The words of a story (spec 10).
  static String storyWords(String id) => '${storyDetail(id)}/words';
  static String recordNewStory(String draftId) => '/record/new-story/$draftId';
  static String personDetail(String id) => '/family/people/$id';

  /// The plain person page (relationships, photos, editing), also for
  /// someone whose [personDetail] is a remembrance page.
  static String personDetails(String id) => '${personDetail(id)}?view=details';

  /// Record a memory of [personId] (spec 09).
  static String recordMemory(String personId) =>
      Uri(path: record, queryParameters: {'about': personId}).toString();

  /// "Questions to ask"; [from] is where the user came from (analytics).
  static String promptsFrom(String from) => '$prompts?from=$from';

  /// Paths that need a signed-in user; signed-out users are sent to
  /// [signIn] first (core/auth/auth_redirect.dart). In demo mode (no
  /// backend configured) everything is reachable so the app stays
  /// explorable.
  static const Set<String> signedInOnly = {
    stories,
    record,
    family,
    account,
    newPassword,
    join,
    joinShort,
    prompts,
    elderHome,
    memories,
    export,
  };
}
