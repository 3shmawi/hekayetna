import 'package:family_stories/core/ui/app_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Platform-adaptive building blocks: Cupertino look on iOS/macOS,
/// Material on Android. Prefer Flutter's own `.adaptive` constructors
/// (`Switch.adaptive`, `AlertDialog.adaptive`,
/// `CircularProgressIndicator.adaptive`, `showAdaptiveDialog`) and these
/// widgets over platform checks inside feature code.
extension AdaptivePlatform on BuildContext {
  bool get isCupertino {
    final platform = Theme.of(this).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }
}

/// Primary call-to-action button.
class AdaptiveButton extends StatelessWidget {
  const AdaptiveButton({
    required this.onPressed,
    required this.child,
    super.key,
  });

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) {
      return CupertinoButton.filled(onPressed: onPressed, child: child);
    }
    return FilledButton(onPressed: onPressed, child: child);
  }
}

/// A "Paste" button that reads the clipboard only when tapped. Nothing on
/// iOS: reading the clipboard from code asks the user for permission there,
/// so the field's own system Paste menu does it.
class AdaptivePasteButton extends StatelessWidget {
  const AdaptivePasteButton({
    required this.label,
    required this.onPasted,
    super.key,
  });

  final String label;

  /// The clipboard's text; empty when there is none.
  final ValueChanged<String> onPasted;

  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) return const SizedBox.shrink();
    return AppButton.text(
      key: const Key('invite_paste'),
      label: label,
      icon: Icons.content_paste_outlined,
      wrap: true,
      onPressed: () async {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        onPasted(data?.text ?? '');
      },
    );
  }
}

/// An action button for `AlertDialog.adaptive`.
class AdaptiveDialogAction extends StatelessWidget {
  const AdaptiveDialogAction({
    required this.onPressed,
    required this.child,
    this.isDefault = false,
    this.isDestructive = false,
    super.key,
  });

  final VoidCallback onPressed;
  final Widget child;
  final bool isDefault;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) {
      return CupertinoDialogAction(
        onPressed: onPressed,
        isDefaultAction: isDefault,
        isDestructiveAction: isDestructive,
        child: child,
      );
    }
    final color = isDestructive ? Theme.of(context).colorScheme.error : null;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: color),
      child: child,
    );
  }
}

/// Adaptive icons for the few icons that differ between platforms.
abstract final class AdaptiveIcons {
  static IconData settings(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.settings : Icons.settings_outlined;

  static IconData check(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.check_mark : Icons.check;

  /// A story's topic.
  static IconData tag(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.tag : Icons.sell_outlined;

  static IconData chevronDown(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.chevron_down : Icons.expand_more;

  static IconData back(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.back : Icons.arrow_back;

  /// "Opens something" chevron at a row's end. Mirrors in RTL (points to
  /// the end edge in Arabic too), like iOS; `CupertinoIcons.forward`
  /// itself doesn't mirror.
  static IconData forward(BuildContext context) =>
      context.isCupertino ? _cupertinoForward : Icons.chevron_right;

  @visibleForTesting
  static const IconData forwardForTest = _cupertinoForward;

  static const IconData _cupertinoForward = IconData(
    0xf3d1,
    fontFamily: CupertinoIcons.iconFont,
    fontPackage: CupertinoIcons.iconFontPackage,
    matchTextDirection: true,
  );

  // Settings rows: SF Symbols' look on iOS, Material outlines on Android.
  static IconData language(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.globe : Icons.translate;

  static IconData theme(BuildContext context) => context.isCupertino
      ? CupertinoIcons.circle_lefthalf_fill
      : Icons.contrast;

  static IconData privacy(BuildContext context) => context.isCupertino
      ? CupertinoIcons.hand_raised
      : Icons.privacy_tip_outlined;

  static IconData terms(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.doc_text : Icons.gavel_outlined;

  static IconData licenses(BuildContext context) => context.isCupertino
      ? CupertinoIcons.doc_on_doc
      : Icons.description_outlined;

  static IconData info(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.info_circle : Icons.info_outline;

  /// A story kept on the phone: an arrow down to a line.
  static IconData onPhone(BuildContext context) => context.isCupertino
      ? CupertinoIcons.arrow_down_to_line
      : Icons.download_outlined;

  /// Download our stories (spec 18).
  static IconData archive(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.archivebox : Icons.archive_outlined;

  /// Settings › Storage.
  static IconData storage(BuildContext context) => context.isCupertino
      ? CupertinoIcons.tray_arrow_down
      : Icons.sd_storage_outlined;

  /// The update sheet / forced-update screen.
  static IconData update(BuildContext context) => context.isCupertino
      ? CupertinoIcons.arrow_down_circle
      : Icons.system_update_outlined;

  static IconData account(BuildContext context) => context.isCupertino
      ? CupertinoIcons.person_crop_circle
      : Icons.account_circle_outlined;

  /// A plain person: the header's account button.
  static IconData profile(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.person : Icons.person_outline;

  static IconData signOut(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.square_arrow_right : Icons.logout;

  static IconData delete(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.delete : Icons.delete_outline;

  /// Apple's logo for "Continue with Apple" (same on both platforms).
  static const IconData apple = Icons.apple;

  static IconData mail(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.mail : Icons.mail_outline;

  // Hekayetna (design foundation, spec 01): SF Symbol look on iOS,
  // Material outlined on Android. Icons are 24px, ink or ink-soft; only
  // the record icon is terracotta.

  /// The centre tab and recording: the mic.
  static IconData reminders(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.bell : Icons.notifications_outlined;

  static IconData record(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.mic : Icons.mic_none;

  /// Playback. Play mirrors in RTL (it points in the reading direction);
  /// pause is symmetric and doesn't.
  static IconData play(BuildContext context) => context.isCupertino
      ? _cupertinoPlay
      : const IconData(
          0xe4cb, // Icons.play_arrow (checked against the SDK in a test)
          fontFamily: 'MaterialIcons',
          matchTextDirection: true,
        );

  @visibleForTesting
  static IconData playForTest(BuildContext context) => play(context);

  @visibleForTesting
  static const IconData cupertinoPlayForTest = _cupertinoPlay;

  static const IconData _cupertinoPlay = IconData(
    0xf488, // CupertinoIcons.play_fill
    fontFamily: CupertinoIcons.iconFont,
    fontPackage: CupertinoIcons.iconFontPackage,
    matchTextDirection: true,
  );

  static IconData pause(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.pause_fill : Icons.pause;

  /// The circular arrows of the skip buttons; the seconds are written over
  /// them, in the screen's digits.
  static IconData skipBack(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.gobackward : Icons.replay;

  /// Material has no forward one: its button mirrors [skipBack].
  static IconData skipForward(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.goforward : Icons.replay;

  /// Kept on this phone ([onPhone] when it isn't).
  static IconData keptOnPhone(BuildContext context) => context.isCupertino
      ? CupertinoIcons.arrow_down_circle_fill
      : Icons.download_done;

  /// The words of a story.
  static IconData words(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.text_alignleft : Icons.notes;

  /// The stories tab: a waveform.
  static IconData stories(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.waveform : Icons.graphic_eq;

  /// The family tab.
  static IconData family(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.person_2 : Icons.people_alt_outlined;

  static IconData search(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.search : Icons.search;

  /// Invite a family member (person.badge.plus).
  static IconData invite(BuildContext context) => context.isCupertino
      ? CupertinoIcons.person_badge_plus
      : Icons.person_add_alt_outlined;

  /// Add a person to the family directory (person.badge.plus).
  static IconData addPerson(BuildContext context) => context.isCupertino
      ? CupertinoIcons.person_badge_plus
      : Icons.person_add_alt_1_outlined;

  /// Remove a member (person.badge.minus).
  static IconData removePerson(BuildContext context) => context.isCupertino
      ? CupertinoIcons.person_badge_minus
      : Icons.person_remove_outlined;

  static IconData report(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.flag : Icons.flag_outlined;

  static IconData hide(BuildContext context) => context.isCupertino
      ? CupertinoIcons.eye_slash
      : Icons.visibility_off_outlined;

  static IconData show(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.eye : Icons.visibility_outlined;

  static IconData close(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.xmark : Icons.close;

  static IconData more(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.ellipsis : Icons.more_horiz;

  /// "Add family members" on Home: two people and a plus.
  static IconData familyAdd(BuildContext context) => context.isCupertino
      ? CupertinoIcons.person_badge_plus
      : Icons.group_add_outlined;

  /// The "All" item of the people rail and the Stories tab: sound bars.
  static IconData waveform(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.waveform : Icons.graphic_eq;

  /// A question (the question of the week).
  static IconData question(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.question_circle : Icons.help_outline;

  /// Private content (visibility: only me).
  static IconData lock(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.lock_fill : Icons.lock_outline;

  /// Audience: chosen people can hear it (two people).
  static IconData chosenPeople(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.person_2_fill : Icons.people_outline;

  /// Audience: the whole family (a house).
  static IconData house(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.house : Icons.home_outlined;

  /// Empty state placeholder.
  static IconData empty(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.tray : Icons.inbox_outlined;

  /// No connection.
  static IconData offline(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.wifi_slash : Icons.wifi_off_outlined;

  /// A story waiting for the internet. SF Symbols' cloud-with-a-slash has
  /// no `CupertinoIcons` glyph, so iOS shows the slashed Wi-Fi.
  static IconData waitingToUpload(BuildContext context) => context.isCupertino
      ? CupertinoIcons.wifi_slash
      : Icons.cloud_off_outlined;

  /// Something went wrong.
  static IconData problem(BuildContext context) => context.isCupertino
      ? CupertinoIcons.exclamationmark_circle
      : Icons.error_outline;

  static IconData share(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.share : Icons.share_outlined;

  // Family-tree zoom controls (artboard Family): a plus, a minus, the four
  // corners and a crosshair, the same glyphs on both platforms' icon sets.
  /// A plain plus: the first person on an empty family map.
  static IconData add(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.plus : Icons.add;

  static IconData zoomIn(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.plus : Icons.add;

  static IconData zoomOut(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.minus : Icons.remove;

  static IconData fitAll(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.viewfinder : Icons.crop_free;

  static IconData centerMe(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.scope : Icons.gps_not_fixed;

  static IconData bookmark(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.bookmark : Icons.bookmark_border;

  /// A bookmark that is switched on (saved for later).
  static IconData bookmarkSaved(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.bookmark_fill : Icons.bookmark;

  static IconData checkCircle(BuildContext context) => context.isCupertino
      ? CupertinoIcons.checkmark_circle_fill
      : Icons.check_circle_outline;

  static IconData calendar(BuildContext context) => context.isCupertino
      ? CupertinoIcons.calendar
      : Icons.calendar_month_outlined;

  static IconData moon(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.moon : Icons.nightlight_outlined;

  static IconData photo(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.photo : Icons.photo_outlined;

  /// Edit a person (pencil).
  static IconData edit(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.pencil : Icons.edit_outlined;

  /// Link two people (relationship).
  static IconData link(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.link : Icons.link;

  /// Add a photo.
  static IconData addPhoto(BuildContext context) => context.isCupertino
      ? CupertinoIcons.photo_on_rectangle
      : Icons.add_photo_alternate_outlined;

  /// Relationship kinds: parent, child, spouse, sibling.
  static IconData relParent(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.arrow_up : Icons.arrow_upward;

  static IconData relChild(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.arrow_down : Icons.arrow_downward;

  static IconData relSpouse(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.heart : Icons.favorite_outline;

  static IconData relSibling(BuildContext context) =>
      context.isCupertino ? CupertinoIcons.person_2 : Icons.people_outline;

  /// "Upload a recording" from the phone's files.
  static IconData upload(BuildContext context) => context.isCupertino
      ? CupertinoIcons.square_arrow_up
      : Icons.upload_file_outlined;

  // Welcome slides: change them with the slides' content.
  static IconData onboardingWelcome(BuildContext context) => context.isCupertino
      ? CupertinoIcons.hand_raised
      : Icons.waving_hand_outlined;

  static IconData onboardingFeature(BuildContext context) => context.isCupertino
      ? CupertinoIcons.sparkles
      : Icons.auto_awesome_outlined;

  static IconData onboardingReady(BuildContext context) => context.isCupertino
      ? CupertinoIcons.checkmark_seal
      : Icons.rocket_launch_outlined;
}

/// Picks one calendar day: the wheels on iOS, the calendar on Android.
/// Returns null when cancelled.
Future<DateTime?> showAdaptiveDayPicker(
  BuildContext context, {
  required DateTime first,
  required DateTime initial,
  required DateTime last,
}) async {
  if (!context.isCupertino) {
    return await showDatePicker(
      context: context,
      firstDate: first,
      initialDate: initial,
      lastDate: last,
    );
  }
  var picked = initial;
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (popup) {
      final m = MaterialLocalizations.of(popup);
      return Material(
        color: Theme.of(popup).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(popup, false),
                    child: Text(m.cancelButtonLabel),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(popup, true),
                    child: Text(m.okButtonLabel),
                  ),
                ],
              ),
              SizedBox(
                height: MediaQuery.sizeOf(popup).height / 3,
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  minimumDate: first,
                  maximumDate: last,
                  initialDateTime: initial,
                  onDateTimeChanged: (d) => picked = d,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return (ok ?? false) ? picked : null;
}
