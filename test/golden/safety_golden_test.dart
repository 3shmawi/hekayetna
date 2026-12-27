import 'dart:async';

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/people_members_view.dart';
import 'package:family_stories/features/photos/presentation/photo_sheet.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/presentation/report_sheet.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Spec 19's screens: the rules, the report sheet, one photo and the bottom
/// of People & members.
final _screens = <String, Widget Function()>{
  'terms_sheet': () => _SheetHost(
    (_) => TermsSheetView(onAgree: () {}, onNotNow: () {}, onReadFull: () {}),
  ),
  'report_sheet': () => _SheetHost(
    (_) => ReportSheetView(
      reason: ReportReason.privacy,
      note: TextEditingController(),
      busy: false,
      onReason: (_) {},
      onSend: () {},
    ),
  ),
  'photo_sheet': () => _SheetHost(
    (context) => PhotoSheetView(
      image: ColoredBox(color: Theme.of(context).colorScheme.primary),
      caption: 'Eid morning',
      mine: true,
      onDelete: () {},
      onReport: () {},
    ),
  ),
  'members_bottom': () => PeopleMembersView(
    space: const FamilySpace(
      id: 'sp',
      name: 'Al-Mohager family',
      inviteCode: 'code',
    ),
    members: const AsyncData([
      FamilyMember(
        id: 'm1',
        userId: 'u1',
        displayName: 'Mohamed',
        role: 'owner',
      ),
      FamilyMember(
        id: 'm2',
        userId: 'u2',
        displayName: 'Salma',
        role: 'member',
      ),
    ]),
    persons: const AsyncData([
      Person(id: 'p1', spaceId: 'sp', fullName: 'Ahmed', createdBy: 'u1'),
    ]),
    myUserId: 'u1',
    hidden: const {'u2'},
    onInvite: () {},
    onAddPerson: () {},
    onOpenPerson: (_) {},
    onRemoveMember: (_) {},
    onReportMember: (_) {},
    onHideMember: (_) {},
    onShowMember: (_) {},
    onLeave: () {},
    onRetry: () {},
  ),
};

class _SheetHost extends StatefulWidget {
  const _SheetHost(this.sheet);

  final WidgetBuilder sheet;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(
        showAppSheet<void>(context, handleInside: true, builder: widget.sheet),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

void main() {
  setUp(loadAppFonts);

  for (final MapEntry(key: name, value: build) in _screens.entries) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      for (final locale in const ['en', 'ar']) {
        final variant = '${name}_${mode.name}_$locale';
        testWidgets(variant, (tester) async {
          tester.view
            ..physicalSize = const Size(375, 812) * 2
            ..devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            AppUi.testWrap(
              ScreenUtilInit(
                designSize: AppDimens.designSize,
                builder: (context, _) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(locale),
                  theme: AppTheme.light,
                  darkTheme: AppTheme.dark,
                  themeMode: mode,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: build(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (name == 'members_bottom') {
            await tester.scrollUntilVisible(
              find.byKey(const Key('leave_family')),
              200,
            );
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -600),
            );
            await tester.pumpAndSettle();
          }
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/$variant.png'),
          );
        });
      }
    }
  }
}
