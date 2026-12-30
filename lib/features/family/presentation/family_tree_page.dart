import 'dart:async';
import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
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

/// The family map (specs 05 and 20): header with counts and search, the
/// pan/zoom canvas, and loading / empty / error states.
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

  /// Ties the header and the results together: a tap anywhere else closes
  /// the search.
  final _searchGroup = Object();

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.capture('family_tree_opened'));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab is open: the shell keeps this one alive but offstage.
    if (!TickerMode.valuesOf(context).enabled && _searching) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _closeSearch());
    }
  }

  void _closeSearch() {
    if (!mounted || !_searching) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _searching = false;
      _query.clear();
    });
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
    // Read by the long-press menu; watched so it is ready by then.
    ref.watch(remembranceEnabledProvider);
    final async = ref.watch(familyGraphProvider(widget.spaceId));
    return async.when(
      // A background sync reloads the graph; the map stays on screen.
      skipLoadingOnReload: true,
      loading: () => const LoadingView(skeleton: SkeletonKind.map),
      error: (error, _) => ErrorView(
        failure: AppFailure.from(error),
        onRetry: () => ref.invalidate(familyGraphProvider),
      ),
      data: (graph) {
        final empty = graph.persons.isEmpty;
        final searching = _searching && !empty;
        return Column(
          children: [
            TapRegion(
              groupId: _searchGroup,
              onTapOutside: (_) => _closeSearch(),
              child: _Header(
                name: widget.spaceName,
                graph: graph,
                searching: searching,
                query: _query,
                onToggleSearch: empty
                    ? null
                    : () => searching
                          ? _closeSearch()
                          : setState(() => _searching = true),
                onManage: () {
                  _closeSearch();
                  unawaited(context.push(AppRoutes.familyManage));
                },
              ),
            ),
            Expanded(
              child: empty
                  ? _EmptyMap(
                      onAdd: () =>
                          unawaited(context.push(AppRoutes.familyManage)),
                    )
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: FamilyTreeCanvas(
                            graph: graph,
                            controller: _controller,
                            selectedId: _selected,
                            onTapPerson: (id) =>
                                unawaited(_openSheet(graph, id)),
                            onLongPressPerson: (id) =>
                                unawaited(_openMenu(graph, id)),
                            onZoomed: (via) => unawaited(
                              Analytics.capture('family_tree_zoomed', {
                                'via': via.name,
                              }),
                            ),
                          ),
                        ),
                        if (searching)
                          // Over the map, scrolling in the room above the
                          // bar or the keyboard, so it never overflows.
                          PositionedDirectional(
                            start: AppDimens.lg,
                            end: AppDimens.lg,
                            top: 0,
                            bottom: MediaQuery.paddingOf(context).bottom,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: TapRegion(
                                groupId: _searchGroup,
                                onTapOutside: (_) => _closeSearch(),
                                child: _Results(
                                  graph: graph,
                                  query: _query,
                                  onPick: (id) {
                                    _closeSearch();
                                    _controller.focusOn(id);
                                  },
                                ),
                              ),
                            ),
                          ),
                      ],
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
    required this.onManage,
  });

  final String name;
  final FamilyGraph graph;
  final bool searching;
  final TextEditingController query;

  /// Null when there is nobody to search for.
  final VoidCallback? onToggleSearch;

  /// People & members: add a person, invite, see and remove members.
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final soft = AppTextStyles.caption.copyWith(color: scheme.onSurfaceVariant);
    final empty = graph.persons.isEmpty;
    final summary = l10n.treeSummary(graph.persons.length, graph.totalStories);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.sm,
        AppDimens.lg,
        AppDimens.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.family,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabTitle(
                      arabic: arabic,
                    ).copyWith(color: scheme.onSurface),
                  ),
                ),
              ),
              if (onToggleSearch != null) ...[
                _CircleButton(
                  icon: searching
                      ? AdaptiveIcons.close(context)
                      : AdaptiveIcons.search(context),
                  tooltip: l10n.treeSearchHint,
                  onPressed: onToggleSearch!,
                ),
                SizedBox(width: AppDimens.sm),
              ],
              _CircleButton(
                key: const Key('family_manage_button'),
                icon: AdaptiveIcons.family(context),
                tooltip: l10n.familyManageTitle,
                onPressed: onManage,
              ),
            ],
          ),
          SizedBox(height: AppDimens.xs),
          // A long family name ellipsizes; the counts stay whole.
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: soft,
                  ),
                ),
                if (!empty)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.8),
                    child: Text(' · $summary', style: soft),
                  ),
              ],
            ),
          ),
          if (searching) ...[
            SizedBox(height: AppDimens.sm),
            AppSearchField(
              autofocus: true,
              controller: query,
              label: l10n.treeSearchHint,
              hint: l10n.treeSearchHint,
              clearLabel: l10n.searchClear,
              onClear: query.clear,
              maxLength: 80,
            ),
          ],
        ],
      ),
    );
  }
}

/// Up to five people whose names hold what was typed.
class _Results extends StatelessWidget {
  const _Results({
    required this.graph,
    required this.query,
    required this.onPick,
  });

  final FamilyGraph graph;
  final TextEditingController query;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    // Still part of the field, so scrolling it keeps the keyboard up.
    return TextFieldTapRegion(
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: query,
        builder: (context, value, _) {
          final q = value.text.trim().toLowerCase();
          if (q.isEmpty) return const SizedBox.shrink();
          final hits = [
            for (final p in graph.persons.values)
              if (p.fullName.toLowerCase().contains(q)) p,
          ]..sort((a, b) => a.fullName.compareTo(b.fullName));
          return SingleChildScrollView(
            child: AppGroupCard(
              children: [
                if (hits.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(AppDimens.md),
                    child: Text(context.l10n.treeSearchNone),
                  ),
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
    );
  }
}

/// A round header button: surface, line border, olive icon.
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      color: scheme.primary,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(math.max(48, AppDimens.targetMin)),
        backgroundColor: scheme.surface,
        side: BorderSide(color: context.hk.line),
        splashFactory: context.isCupertino ? NoSplash.splashFactory : null,
      ),
    );
  }
}

/// Nobody in the family yet: where the map starts.
class _EmptyMap extends StatelessWidget {
  const _EmptyMap({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.xl,
          AppDimens.lg,
          AppDimens.xl,
          AppDimens.lg + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: CustomPaint(
                painter: _DashedCircle(scheme.primary),
                child: SizedBox.square(
                  dimension: AppDimens.avatarLarge,
                  child: Icon(
                    AdaptiveIcons.add(context),
                    size: AppDimens.xxl,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
            SizedBox(height: AppDimens.lg),
            Text(
              l10n.treeEmptyTitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
            SizedBox(height: AppDimens.sm),
            Text(
              l10n.treeEmptyBody,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppDimens.xl),
            AppButton.primary(label: l10n.treeEmptyAction, onPressed: onAdd),
          ],
        ),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dashes = 28;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppDimens.treeRingNone
      ..color = color;
    final rect = (Offset.zero & size).deflate(paint.strokeWidth / 2);
    for (var i = 0; i < dashes; i++) {
      final start = i * 2 * math.pi / dashes;
      canvas.drawArc(rect, start, math.pi / dashes, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}
