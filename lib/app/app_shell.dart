import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/sync_triggers.dart';
import 'package:family_stories/core/privacy/consent_sheet.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/update/app_update_listener.dart';
import 'package:family_stories/core/widgets/offline_banner.dart';
import 'package:family_stories/features/elder/presentation/elder_mode_listener.dart';
import 'package:family_stories/features/export/presentation/export_housekeeping.dart';
import 'package:family_stories/features/memories/presentation/reminders_listener.dart';
import 'package:family_stories/features/push/presentation/push_listener.dart';
import 'package:family_stories/features/recording/presentation/launch_recovery_listener.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/data/app_settings.dart';
import 'package:family_stories/features/stories/presentation/share_search_privacy.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// The MaterialApp, configured once: screen scaling, themes, localization
/// (Arabic → RTL automatically), routing and the update gate.
class AppShell extends StatelessWidget {
  const AppShell({required this.settings, super.key});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: AppDimens.designSize,
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, _) => MaterialApp.router(
        onGenerateTitle: (context) => context.l10n.appTitle,
        debugShowCheckedModeBanner: false,
        routerConfig: appRouter,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: settings.themeMode,
        locale: settings.locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => TermsResend(
          child: ExportHousekeeping(
            child: AppUpdateListener(
              child: ConsentListener(
                child: ElderModeListener(
                  router: appRouter,
                  child: ShareSearchPrivacy(
                    child: LaunchRecoveryListener(
                      router: appRouter,
                      child: SyncTriggers(
                        child: PushListener(
                          router: appRouter,
                          child: RemindersListener(
                            router: appRouter,
                            child: Consumer(
                              builder: (context, ref, _) => OfflineBanner(
                                localFirst:
                                    ref.watch(syncEngineProvider) != null,
                                child: child ?? const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
