import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/skeleton_card.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/family_tree_page.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Family tab (artboard Family): the interactive tree, full screen, with
/// the family's own name. When the tree is turned off (production flag
/// `family_tree_graph`), the people-and-members list stays the tab.
class FamilyTabPage extends ConsumerWidget {
  const FamilyTabPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treeOn = ref.watch(familyTreeGraphEnabledProvider).value ?? false;
    if (!treeOn) return const FamilyHomeScreen();
    final space = ref.watch(currentSpaceProvider);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: switch (space) {
          AsyncData(:final value?) => FamilyTreePage(
            spaceId: value.id,
            spaceName: value.name,
            onOpenPerson: (id) => context.push(AppRoutes.personDetail(id)),
            onOpenDetails: (id) => context.push(AppRoutes.personDetails(id)),
          ),
          // No family yet: the list screen explains how to create or join.
          AsyncData() => const FamilyHomeScreen(),
          AsyncError(:final error) => ErrorView(
            failure: AppFailure.from(error),
            onRetry: () => ref.invalidate(currentSpaceProvider),
          ),
          _ => const LoadingView(skeleton: SkeletonKind.row),
        },
      ),
    );
  }
}
