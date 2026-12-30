import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/family_tree_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Family tab: the family map, full screen, over Home's background.
/// When the map is turned off (production kill switch `family_tree_graph`),
/// the people-and-members list is the tab.
class FamilyTabPage extends ConsumerWidget {
  const FamilyTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treeOn = ref.watch(familyTreeGraphEnabledProvider).value;
    if (treeOn == false) return const FamilyHomeScreen();
    const loading = LoadingView(skeleton: SkeletonKind.map);
    // While the flag loads, the map's shape: not a flash of the list.
    if (treeOn == null) return const _Frame(child: loading);
    return switch (ref.watch(currentSpaceProvider)) {
      AsyncData(:final value?) => _Frame(
        child: FamilyTreePage(
          spaceId: value.id,
          spaceName: value.name,
          onOpenPerson: (id) => context.push(AppRoutes.personDetail(id)),
          onOpenDetails: (id) => context.push(AppRoutes.personDetails(id)),
        ),
      ),
      // No family yet: the list screen explains how to create or join.
      AsyncData() => const FamilyHomeScreen(),
      AsyncError(:final error) => _Frame(
        child: ErrorView(
          failure: AppFailure.from(error),
          onRetry: () => ref.invalidate(currentSpaceProvider),
        ),
      ),
      _ => const _Frame(child: loading),
    };
  }
}

/// Home's background behind the whole tab.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BrandBackground(child: SafeArea(bottom: false, child: child));
  }
}
