/// The device's push service, behind an interface (spec 17). The app ships no
/// push SDK yet: [NoPushClient] is used until a Firebase project exists
/// (docs/release.md → "Push notifications" has the adapter's contract).
///
/// Messages are the raw data map (`type`, `story_id`): untrusted input, read
/// only through `PushMessage.parse`. Every method may throw: callers catch,
/// and report without the token or the message.
abstract interface class PushClient {
  /// False means no push on this build: nothing else is called then, and
  /// nothing about push is shown.
  bool get isAvailable;

  /// Sets the SDK up, asking nothing.
  Future<void> init();

  /// This phone's address, or null while there is none (no permission yet,
  /// no network).
  Future<String?> token();

  /// A new address replacing the old one.
  Stream<String> get tokenRefreshes;

  /// Messages that arrive while the app is on screen. The system shows no
  /// notification for these.
  Stream<Map<String, Object?>> get foreground;

  /// Notifications the user tapped while the app was running or in the
  /// background.
  Stream<Map<String, Object?>> get opened;

  /// The tapped notification that started the app, if one did.
  Future<Map<String, Object?>?> launchMessage();

  /// Stops this address working; the next [token] is a new one.
  Future<void> deleteToken();
}

/// No push: what every build does until the owner's setup is done.
class NoPushClient implements PushClient {
  const NoPushClient();

  @override
  bool get isAvailable => false;
  @override
  Future<void> init() async {}
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<Map<String, Object?>> get foreground => const Stream.empty();
  @override
  Stream<Map<String, Object?>> get opened => const Stream.empty();
  @override
  Future<Map<String, Object?>?> launchMessage() async => null;
  @override
  Future<void> deleteToken() async {}
}
