import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/family_tree_canvas.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/family/presentation/person_sheet.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The interactive family tree (spec 05): header with counts and search,
/// the pan/zoom canvas, and loading / empty / error states.
class FamilyTreePage extends ConsumerStatefulWidget {
  const FamilyTreePage({
    required this.spaceId,
    required this.spaceName,
    required this.onOpenPerson,
    this.onOpenDetails,
    super.key,
  });

  final String spaceId;
  final String spaceName;

  /// Opens a person (the person sheet lands in the next slice; until then
  /// this goes to the existing person page).
  final ValueChanged<String> onOpenPerson;

  /// Opens the plain person page, also for someone whose page is a
  /// remembrance page; defaults to [onOpenPerson].
  final ValueChanged<String>? onOpenDetails;

  @override
  ConsumerState<FamilyTreePage> createState() => _FamilyTreePageState();
}

class _FamilyTreePageState extends ConsumerState<FamilyTreePage> {
  final _controller = FamilyTreeController();
  bool _searching = false;
  String? _selected;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.capture('family_tree_opened'));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _openSheet(FamilyGraph graph, String id) async {
    setState(() => _selected = id);
    final action = await showPersonSheet(context, graph: graph, personId: id);
    if (!mounted) return;
    setState(() => _selected = null);
    _run(action, id);
  }

  Future<void> _openMenu(FamilyGraph graph, String id) async {
    final name = graph.persons[id]?.fullName ?? '';
    final person = graph.persons[id];
    final action = await showPersonQuickMenu(
      context,
      name: name,
      remembered:
          person != null &&
          (ref.read(remembranceEnabledProvider).value ?? false) &&
          isRemembered(person),
    );
    if (!mounted) return;
    unawaited(
      Analytics.capture('person_long_press_action', {'action': ?action?.name}),
    );
    _run(action, id);
  }

  void _run(PersonAction? action, String id) {
    switch (action) {
      case null:
        return;
      case PersonAction.record:
        unawaited(Analytics.capture('person_record_started'));
        ref.read(settingsControllerProvider.notifier).setLastNarrator(id);
        unawaited(context.push(AppRoutes.record));
      case PersonAction.seeAll:
        ref.read(feedNarratorRequestProvider.notifier).request(id);
        context.go(AppRoutes.stories);
      case PersonAction.addRelative || PersonAction.edit || PersonAction.photos:
        // These use the existing person page flows.
        (widget.onOpenDetails ?? widget.onOpenPerson)(id);
      case PersonAction.memory:
        addMemory(context, id);
      case PersonAction.page:
        widget.onOpenPerson(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Read by the long-press menu; watched so it is ready by then.
    ref.watch(remembranceEnabledProvider);
    final async = ref.watch(familyGraphProvider(widget.spaceId));
    return async.when(
      // A background sync reloads the graph; the tree stays on screen.
      skipLoadingOnReload: true,
      loading: () => const LoadingView(skeleton: SkeletonKind.row),
      error: (error, _) => ErrorView(
        failure: AppFailure.from(error),
        onRetry: () => ref.invalidate(familyGraphProvider),
      ),
      data: (graph) {
        if (graph.persons.isEmpty) {
          return EmptyView(
            message: l10n.treeEmpty,
            icon: AdaptiveIcons.family(context),
            actionLabel: l10n.addPerson,
            onAction: () => unawaited(context.push(AppRoutes.familyManage)),
          );
        }
        return Column(
          children: [
            _Header(
              name: widget.spaceName,
              graph: graph,
              searching: _searching,
              query: _query,
              onToggleSearch: () => setState(() {
                _searching = !_searching;
                if (!_searching) _query.clear();
              }),
              onInvite: () => unawaited(context.push(AppRoutes.invite)),
              onManage: () => unawaited(context.push(AppRoutes.familyManage)),
              onPick: (id) {
                setState(() {
                  _searching = false;
                  _query.clear();
                });
                _controller.focusOn(id);
              },
            ),
            Expanded(
              child: FamilyTreeCanvas(
                graph: graph,
                controller: _controller,
                selectedId: _selected,
                onTapPerson: (id) => unawaited(_openSheet(graph, id)),
                onLongPressPerson: (id) => unawaited(_openMenu(graph, id)),
                onZoomed: (via) => unawaited(
                  Analytics.capture('family_tree_zoomed', {'via': via.name}),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.graph,
    required this.searching,
    required this.query,
    required this.onToggleSearch,
    required this.onInvite,
    required this.onManage,
    required this.onPick,
  });

  final String name;
  final FamilyGraph graph;
  final bool searching;
  final TextEditingController query;
  final VoidCallback onToggleSearch;
  final VoidCallback onInvite;

  /// People & members: add a person, see and remove members.
  final VoidCallback onManage;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      // `.top`: 16 at the sides, 12 under the row.
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.sm,
        AppDimens.lg,
        AppDimens.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headline.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      l10n.treeSummary(
                        graph.persons.length,
                        graph.totalStories,
                      ),
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AppIconButton(
                icon: searching
                    ? AdaptiveIcons.close(context)
                    : AdaptiveIcons.search(context),
                tooltip: l10n.treeSearchHint,
                onPressed: onToggleSearch,
              ),
              AppIconButton(
                icon: AdaptiveIcons.invite(context),
                tooltip: l10n.inviteTitle,
                onPressed: onInvite,
              ),
              AppIconButton(
                key: const Key('family_manage_button'),
                icon: AdaptiveIcons.family(context),
                tooltip: l10n.familyManageTitle,
                onPressed: onManage,
              ),
            ],
          ),
          if (searching) ...[
            AppTextField(
              autofocus: true,
              label: l10n.treeSearchHint,
              controller: query,
              prefixIcon: AdaptiveIcons.search(context),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: query,
              builder: (context, value, _) {
                final q = value.text.trim().toLowerCase();
                if (q.isEmpty) return const SizedBox.shrink();
                final hits = [
                  for (final p in graph.persons.values)
                    if (p.fullName.toLowerCase().contains(q)) p,
                ]..sort((a, b) => a.fullName.compareTo(b.fullName));
                if (hits.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.all(AppDimens.md),
                    child: Text(l10n.treeSearchNone),
                  );
                }
                return Padding(
                  padding: EdgeInsets.only(top: AppDimens.sm),
                  child: AppGroupCard(
                    children: [
                      for (final p in hits.take(5))
                        AppPressable(
                          onTap: () => onPick(p.id),
                          child: AppListRow(
                            leading: PersonAvatar(name: p.fullName),
                            title: p.fullName,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
