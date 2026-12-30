import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/domain/family_layout.dart';
import 'package:family_stories/features/family/domain/kinship.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Zoom limits from spec 05.
const double kTreeMinScale = 0.08;
const double kTreeMaxScale = 1.8;

/// Below this zoom the rope pills and relation lines hide (spec 05).
const double kTreeLabelsMinScale = 0.75;

enum TreeZoomVia { pinch, button, fit, center }

/// Lets the page drive the canvas (search, fit, center) without owning its
/// internals.
class FamilyTreeController {
  _FamilyTreeCanvasState? _state;

  void focusOn(String personId) => _state?._focusOn(personId);
  void fit() => _state?._fit();
  void centerOnMe() => _state?._centerOnMe();
  void zoomBy(double factor) => _state?._zoomButton(factor);

  /// Current zoom (1.0 = 100%), for tests.
  double get scale => _state?._scale ?? 1;
}

/// The pan/zoom canvas: ropes under, nodes over, built only for what is
/// on screen. Pure layout lives in `family_layout.dart`.
class FamilyTreeCanvas extends StatefulWidget {
  const FamilyTreeCanvas({
    required this.graph,
    required this.onTapPerson,
    this.onLongPressPerson,
    this.selectedId,
    this.controller,
    this.onZoomed,
    super.key,
  });

  final FamilyGraph graph;
  final ValueChanged<String> onTapPerson;
  final ValueChanged<String>? onLongPressPerson;

  /// When set, the ropes on the path between this person and "me" are
  /// drawn at full opacity and the rest dimmed to 25%.
  final String? selectedId;
  final FamilyTreeController? controller;
  final ValueChanged<TreeZoomVia>? onZoomed;

  @override
  State<FamilyTreeCanvas> createState() => _FamilyTreeCanvasState();
}

class _FamilyTreeCanvasState extends State<FamilyTreeCanvas> {
  final _tc = TransformationController();
  Size _viewport = Size.zero;

  /// The height at the bottom that the controls, the legend and the shell's
  /// floating bar cover. People are never placed under it.
  double _covered = 0;
  bool _placed = false;
  FamilyLayout? _layout;
  bool _layoutRtl = false;
  FamilyGraph? _layoutGraph;

  double get _scale => _tc.value.entry(0, 0);

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _tc.addListener(_onTransform);
  }

  @override
  void didUpdateWidget(FamilyTreeCanvas old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    _tc
      ..removeListener(_onTransform)
      ..dispose();
    super.dispose();
  }

  void _onTransform() => setState(() {});

  FamilyLayout _ensureLayout(bool rtl) {
    if (_layout == null || _layoutRtl != rtl || _layoutGraph != widget.graph) {
      final base = layoutFamily(widget.graph);
      _layout = rtl ? base.mirrored() : base;
      _layoutRtl = rtl;
      _layoutGraph = widget.graph;
      _placed = false;
    }
    return _layout!;
  }

  /// The part of the viewport nothing floats over.
  Rect get _usable => Rect.fromLTWH(
    0,
    0,
    _viewport.width,
    math.max(1, _viewport.height - _covered),
  );

  Rect _visibleScene() {
    if (_viewport.isEmpty) return Rect.zero;
    final inv = Matrix4.copy(_tc.value)..invert();
    final tl = MatrixUtils.transformPoint(inv, Offset.zero);
    final br = MatrixUtils.transformPoint(
      inv,
      Offset(_viewport.width, _viewport.height),
    );
    return Rect.fromPoints(tl, br);
  }

  void _setMatrix(double scale, Offset sceneAt, Offset viewportAt) {
    final s = scale.clamp(kTreeMinScale, kTreeMaxScale);
    _tc.value = Matrix4.identity()
      ..translateByDouble(
        viewportAt.dx - sceneAt.dx * s,
        viewportAt.dy - sceneAt.dy * s,
        0,
        1,
      )
      ..scaleByDouble(s, s, 1, 1);
  }

  void _zoomAround(double factor, Offset viewportAt) {
    final scene = _tc.toScene(viewportAt);
    _setMatrix(_scale * factor, scene, viewportAt);
  }

  void _zoomButton(double factor) {
    _zoomAround(factor, _usable.center);
    widget.onZoomed?.call(TreeZoomVia.button);
  }

  /// Everyone, with a small gap around them instead of the scene's wide
  /// margin (which is there to pan into).
  Rect _family(FamilyLayout l) => l.nodes.isEmpty
      ? l.bounds
      : l.nodes.values
            .map((n) => n.bounds)
            .reduce((a, b) => a.expandToInclude(b))
            .inflate(12);

  /// The zoom that shows the whole family, never above 100%.
  double _fitScale(FamilyLayout l) {
    final family = _family(l);
    return math.min(
      1,
      math.min(_usable.width / family.width, _usable.height / family.height),
    );
  }

  void _fit() {
    final l = _layout;
    if (l == null || _viewport.isEmpty) return;
    _setMatrix(_fitScale(l), _family(l).center, _usable.center);
    widget.onZoomed?.call(TreeZoomVia.fit);
  }

  /// The first view: the whole family when it fits with people still big
  /// enough to tap (48), otherwise "me" in the middle at 100%.
  void _open() {
    final l = _layout;
    if (l == null || _viewport.isEmpty) return;
    final s = _fitScale(l);
    if (s * TreeMetrics.avatar < 48) return _centerOnMe(notify: false);
    _setMatrix(s, _family(l).center, _usable.center);
  }

  void _centerOnMe({bool notify = true}) {
    final l = _layout;
    if (l == null || _viewport.isEmpty) return;
    final me = widget.graph.meId;
    // The whole node (circle and name) is what sits in the middle.
    final at = me != null && l.nodes[me] != null
        ? l.nodes[me]!.bounds.center
        : l.bounds.center;
    _setMatrix(1, at, _usable.center);
    if (notify) widget.onZoomed?.call(TreeZoomVia.center);
  }

  void _focusOn(String id) {
    final n = _layout?.nodes[id];
    if (n == null || _viewport.isEmpty) return;
    _setMatrix(1.2, n.bounds.center, _usable.center);
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final layout = _ensureLayout(rtl);
    // The legend explains dashed lines, so it shows only when there is one.
    final legend = layout.ropes.any((r) => r.pending);
    // With `extendBody` in the shell this padding already includes the
    // floating bar and the mini player above it.
    final bottom = MediaQuery.paddingOf(context).bottom + AppDimens.md;
    _covered =
        bottom +
        AppDimens.treeToolHeight +
        (legend ? AppDimens.treeLegendHeight + AppDimens.sm : 0) +
        AppDimens.sm;
    return Stack(
      children: [
        Positioned.fill(child: _viewer(layout)),
        Positioned(
          left: 0,
          right: 0,
          bottom: bottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (legend) ...[const _Legend(), SizedBox(height: AppDimens.sm)],
              _Controls(
                onZoomIn: () => _zoomButton(1.25),
                onZoomOut: () => _zoomButton(0.8),
                onFit: _fit,
                onCenter: _centerOnMe,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _viewer(FamilyLayout layout) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = constraints.biggest;
        if (!_placed && !_viewport.isEmpty) {
          _placed = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _open();
          });
        }
        return ClipRect(
          child: InteractiveViewer(
            transformationController: _tc,
            constrained: false,
            minScale: kTreeMinScale,
            maxScale: kTreeMaxScale,
            // In scene units: enough below the last row (which has
            // `TreeMetrics.margin` under it already) to pan it clear of
            // what floats over the bottom, at any zoom.
            boundaryMargin: EdgeInsets.fromLTRB(
              200,
              200,
              200,
              math.max(200, _covered / _scale),
            ),
            child: _Scene(
              layout: layout,
              graph: widget.graph,
              visible: _visibleScene().inflate(160),
              zoom: _scale,
              selectedId: widget.selectedId,
              onTapPerson: widget.onTapPerson,
              onLongPressPerson: widget.onLongPressPerson,
              // Double tap lives on the background only, so a tap on
              // a person is never delayed waiting for a second tap.
              onDoubleTapAt: (scenePoint) {
                _zoomAround(
                  1.5,
                  MatrixUtils.transformPoint(_tc.value, scenePoint),
                );
                widget.onZoomed?.call(TreeZoomVia.pinch);
              },
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------

class _Scene extends StatelessWidget {
  const _Scene({
    required this.layout,
    required this.graph,
    required this.visible,
    required this.zoom,
    required this.selectedId,
    required this.onTapPerson,
    required this.onLongPressPerson,
    required this.onDoubleTapAt,
  });

  final ValueChanged<Offset> onDoubleTapAt;
  final FamilyLayout layout;
  final FamilyGraph graph;
  final Rect visible;
  final double zoom;
  final String? selectedId;
  final ValueChanged<String> onTapPerson;
  final ValueChanged<String>? onLongPressPerson;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final me = graph.meId;
    Set<int>? lit;
    if (selectedId != null && me != null) {
      final path = graph.pathBetween(selectedId!, me);
      if (path != null) lit = ropesOnPath(layout, path);
    }
    final showLabels = zoom >= kTreeLabelsMinScale;
    final nodes = [
      for (final n in layout.nodes.values)
        if (n.bounds.overlaps(visible)) n,
    ];
    return SizedBox(
      width: layout.bounds.width,
      height: layout.bounds.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: _BackgroundTap(
              onDoubleTapAt: onDoubleTapAt,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: TreePainter(
                    layout: layout,
                    visible: visible,
                    litRopes: lit,
                    confirmed: scheme.primary,
                    pending: context.hk.inkSoft,
                    sand: context.hk.sand,
                  ),
                ),
              ),
            ),
          ),
          if (layout.unconnected.isNotEmpty)
            Positioned(
              left: TreeMetrics.margin,
              top: layout.unconnectedTop,
              child: Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: l10n.treeNotConnected,
                        style: AppTextStyles.label,
                      ),
                      TextSpan(
                        text: '  ${l10n.treeNotConnectedHint}',
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          for (final p in layout.pills)
            if (showLabels && visible.contains(p.at)) _PillWidget(pill: p),
          for (final n in nodes)
            Positioned.fromRect(
              rect: n.bounds,
              child: _TreeNode(
                node: n,
                graph: graph,
                showRelation: showLabels,
                selected: n.id == selectedId,
                onTap: () => onTapPerson(n.id),
                onLongPress: onLongPressPerson == null
                    ? null
                    : () => onLongPressPerson!(n.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _BackgroundTap extends StatelessWidget {
  const _BackgroundTap({required this.onDoubleTapAt, required this.child});

  final ValueChanged<Offset> onDoubleTapAt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    var at = Offset.zero;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTapDown: (d) => at = d.localPosition,
      onDoubleTap: () => onDoubleTapAt(at),
      child: child,
    );
  }
}

class _PillWidget extends StatelessWidget {
  const _PillWidget({required this.pill});

  final RopePill pill;

  /// The widest a pill gets; a longer translation ellipsizes.
  static const _width = 112.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = context.hk.inkSoft;
    final height = AppDimens.treePillHeight;
    // A couple's label rides above the two heads (and their badges), so it
    // covers neither them nor a name; a child's sits on its rope, in the
    // empty band above the child.
    final lift = pill.kind == PillKind.couple
        ? TreeMetrics.radius + AppDimens.xs + height / 2
        : 0.0;
    return Positioned(
      left: pill.at.dx - _width / 2,
      top: pill.at.dy - lift - height / 2,
      width: _width,
      height: height,
      child: IgnorePointer(
        child: Center(
          child: CustomPaint(
            painter: _PillBorder(color: color, fill: scheme.surface),
            child: SizedBox(
              height: height,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppDimens.sm),
                child: MediaQuery.withNoTextScaling(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.l10n.treePendingPill,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.ropePill.copyWith(color: color),
                        ),
                      ),
                    ],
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

/// The pill's fill and its dashed 1.5 border.
class _PillBorder extends CustomPainter {
  const _PillBorder({required this.color, required this.fill});

  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    final path = Path()..addRRect(rrect);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), stroke);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_PillBorder old) => old.color != color || old.fill != fill;
}

class _TreeNode extends StatelessWidget {
  const _TreeNode({
    required this.node,
    required this.graph,
    required this.showRelation,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final NodeLayout node;
  final FamilyGraph graph;
  final bool showRelation;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final person = graph.persons[node.id]!;
    final count = graph.storyCounts[node.id] ?? 0;
    final isMe = graph.meId == node.id;
    final me = graph.meId;
    final relation = me == null
        ? null
        : l10n.kinshipLabel(kinshipKey(graph, me, node.id));
    final semantics = relation == null
        ? l10n.treeNodeSemanticsNoRelation(person.fullName, count)
        : l10n.treeNodeSemantics(person.fullName, relation, count);
    // Artboard `.ph` / `.ph.terra`: olive tint and initial, terracotta for
    // the men of the family.
    final male = person.gender == PersonGender.male;
    final tint = male ? hk.recordTint : scheme.primaryContainer;
    final ink = male ? hk.record : scheme.primary;
    return Semantics(
      container: true,
      button: true,
      label: semantics,
      onTap: onTap,
      onLongPress: onLongPress,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(
            children: [
              SizedBox(
                // The count badge hangs 8 past the circle.
                width: TreeMetrics.avatar + 16,
                height: TreeMetrics.avatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(TreeMetrics.avatar),
                      painter: _RingPainter(
                        color: scheme.primary,
                        dashColor: hk.inkSoft,
                        fill: tint,
                        halo: scheme.primaryContainer,
                        hasStories: count > 0,
                        highlighted: isMe || selected,
                      ),
                      child: SizedBox.square(
                        dimension: TreeMetrics.avatar,
                        child: Center(
                          child: Text(
                            person.fullName.characters.first,
                            style: AppTextStyles.nodeInitial.copyWith(
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (count > 0)
                      PositionedDirectional(
                        end: 0,
                        top: -4,
                        child: Container(
                          constraints: BoxConstraints(
                            minWidth: AppDimens.treeBadge,
                            minHeight: AppDimens.treeBadge,
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: AppDimens.xs + 1,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusPill,
                            ),
                            border: Border.all(color: hk.sand, width: 1.5),
                          ),
                          child: Text(
                            '$count',
                            style: AppTextStyles.countBadge.copyWith(
                              color: scheme.onPrimary,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: TreeMetrics.labelGap),
              // The tree is fixed geometry that the user zooms: a node's label
              // keeps its drawn size instead of growing with the system text
              // scale and overflowing its reserved height.
              MediaQuery.withNoTextScaling(
                child: SizedBox(
                  height: TreeMetrics.labelHeight,
                  width: node.label.width,
                  // Screen scaling can make the text bigger than the drawn
                  // box (tablets): then it shrinks to fit.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: node.label.width,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            person.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.nodeName.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          if (showRelation && relation != null)
                            Text(
                              relation,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.nodeRelation.copyWith(
                                color: hk.inkSoft,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A node's avatar: the fill, then the ring inside the circle. With stories
/// it is solid olive; without, a dashed ink-soft one. "Me" and the selected
/// person also get an olive-tint halo.
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.color,
    required this.dashColor,
    required this.fill,
    required this.halo,
    required this.hasStories,
    required this.highlighted,
  });

  final Color color;
  final Color dashColor;
  final Color fill;
  final Color halo;
  final bool hasStories;
  final bool highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.width / 2;
    final strokeWidth = hasStories
        ? AppDimens.treeRing
        : AppDimens.treeRingNone;
    if (highlighted) {
      canvas.drawCircle(c, outer + AppDimens.treeHalo, Paint()..color = halo);
    }
    // An opaque base: a tint with a ring must not show the halo through.
    canvas.drawCircle(c, outer, Paint()..color = fill);
    final r = outer - strokeWidth / 2;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = hasStories ? color : dashColor;
    if (hasStories) {
      canvas.drawCircle(c, r, stroke);
    } else {
      _dashedCircle(canvas, c, r, stroke);
    }
  }

  void _dashedCircle(Canvas canvas, Offset c, double r, Paint paint) {
    const dashes = 18;
    for (var i = 0; i < dashes; i++) {
      final start = i * 2 * math.pi / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        math.pi / dashes,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color ||
      old.dashColor != dashColor ||
      old.fill != fill ||
      old.halo != halo ||
      old.hasStories != hasStories ||
      old.highlighted != highlighted;
}

/// The ropes and their junctions, painted under the nodes.
class TreePainter extends CustomPainter {
  const TreePainter({
    required this.layout,
    required this.visible,
    required this.litRopes,
    required this.confirmed,
    required this.pending,
    required this.sand,
  });

  final FamilyLayout layout;
  final Rect visible;

  /// Rope indexes on the selected path, or null when nothing is selected.
  final Set<int>? litRopes;
  final Color confirmed;
  final Color pending;

  /// The fill of a "not confirmed" junction.
  final Color sand;

  /// Opacity with nobody selected, on the lit path, and off it.
  static const restAlpha = 0.55;
  static const offPathAlpha = 0.25;

  double _alpha(int rope, {required bool isPending}) {
    final lit = litRopes;
    if (lit == null) return isPending ? 1 : restAlpha;
    return lit.contains(rope) ? 1 : offPathAlpha;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // One path per look, so ropes that share a segment do not add up their
    // opacity into darker patches.
    final paths = <(bool, double), Path>{};
    for (var i = 0; i < layout.ropes.length; i++) {
      final rope = layout.ropes[i];
      final bounds = _boundsOf(rope.points).inflate(4);
      if (!bounds.overlaps(visible)) continue;
      final path = roundedPath(rope.points, TreeMetrics.cornerRadius);
      paths
          .putIfAbsent((
            rope.pending,
            _alpha(i, isPending: rope.pending),
          ), Path.new)
          .addPath(rope.pending ? _dotted(path) : path, Offset.zero);
    }
    // Dimmed first, so the lit path is drawn over the rest.
    final looks = paths.keys.toList()..sort((a, b) => a.$2.compareTo(b.$2));
    for (final look in looks) {
      final (isPending, alpha) = look;
      canvas.drawPath(
        paths[look]!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = (isPending ? pending : confirmed).withValues(alpha: alpha),
      );
    }
    _junctions(canvas);
  }

  /// The knot where a couple's children hang (artboard: an olive dot of
  /// radius 7 on the couple's rope; hollow with an ink-soft ring when the
  /// couple is not confirmed).
  void _junctions(Canvas canvas) {
    final trunkStarts = [
      for (final r in layout.ropes)
        if (r.kind == RopeKind.trunk && !r.pending) r.points.first,
    ];
    for (var i = 0; i < layout.ropes.length; i++) {
      final rope = layout.ropes[i];
      if (rope.kind != RopeKind.couple) continue;
      final mid = (rope.points.first + rope.points.last) / 2;
      if (!mid.dx.isFinite || !visible.inflate(16).contains(mid)) continue;
      final alpha = _alpha(i, isPending: rope.pending);
      if (rope.pending) {
        canvas
          ..drawCircle(mid, 7, Paint()..color = sand)
          ..drawCircle(
            mid,
            6,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = pending.withValues(alpha: alpha),
          );
      } else if (trunkStarts.any((t) => (t - mid).distance < 1)) {
        canvas.drawCircle(
          mid,
          7,
          Paint()..color = confirmed.withValues(alpha: alpha),
        );
      }
    }
  }

  static Rect _boundsOf(List<Offset> pts) {
    var r = Rect.fromPoints(pts.first, pts.first);
    for (final p in pts) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r;
  }

  /// Round dots 10 apart (artboard: `stroke-dasharray: 2 8`, round caps).
  Path _dotted(Path source) {
    final out = Path();
    for (final m in source.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        out.addPath(m.extractPath(d, math.min(d + 0.1, m.length)), Offset.zero);
        d += 10;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(TreePainter old) =>
      old.layout != layout ||
      old.visible != visible ||
      old.litRopes != litRopes ||
      old.confirmed != confirmed ||
      old.pending != pending ||
      old.sand != sand;
}

/// An orthogonal polyline with rounded corners of radius up to [radius].
Path roundedPath(List<Offset> pts, double radius) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length - 1; i++) {
    final prev = pts[i - 1];
    final cur = pts[i];
    final next = pts[i + 1];
    final r = math.min(
      radius,
      math.min((cur - prev).distance, (next - cur).distance) / 2,
    );
    final a = cur + (prev - cur) / (prev - cur).distance * r;
    final b = cur + (next - cur) / (next - cur).distance * r;
    path
      ..lineTo(a.dx, a.dy)
      ..quadraticBezierTo(cur.dx, cur.dy, b.dx, b.dy);
  }
  path.lineTo(pts.last.dx, pts.last.dy);
  return path;
}

/// One glass pill: zoom out, zoom in, the whole family, go to me.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    required this.onCenter,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final VoidCallback onCenter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    Widget button(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      icon: Icon(icon),
      color: scheme.primary,
      onPressed: onTap,
      style: IconButton.styleFrom(
        fixedSize: Size(AppDimens.treeToolWidth, AppDimens.treeToolHeight),
        splashFactory: context.isCupertino ? NoSplash.splashFactory : null,
      ),
    );
    return Center(
      child: GlassSurface(
        radius: BorderRadius.circular(AppDimens.treeToolsRadius),
        padding: EdgeInsets.symmetric(horizontal: AppDimens.xs),
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              button(
                AdaptiveIcons.zoomOut(context),
                l10n.treeZoomOut,
                onZoomOut,
              ),
              button(AdaptiveIcons.zoomIn(context), l10n.treeZoomIn, onZoomIn),
              button(AdaptiveIcons.fitAll(context), l10n.treeFit, onFit),
              button(
                AdaptiveIcons.centerMe(context),
                l10n.treeCenterMe,
                onCenter,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the rings and the dashed line mean: a centred glass pill above the
/// controls.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    Widget entry(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: AppDimens.xs + 2),
        Text(text, style: AppTextStyles.treeLegend.copyWith(color: hk.inkSoft)),
      ],
    );
    Widget ring({required bool stories}) => CustomPaint(
      size: const Size.square(14),
      painter: _RingPainter(
        color: scheme.primary,
        dashColor: hk.inkSoft,
        fill: Colors.transparent,
        halo: Colors.transparent,
        hasStories: stories,
        highlighted: false,
      ),
    );
    return Center(
      child: SizedBox(
        height: AppDimens.treeLegendHeight,
        child: GlassSurface(
          radius: BorderRadius.circular(AppDimens.treeLegendRadius),
          padding: EdgeInsets.symmetric(horizontal: AppDimens.md),
          child: MediaQuery.withNoTextScaling(
            // One line like the artboard; a long translation shrinks the
            // legend a little instead of wrapping it over the tree.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppDimens.md,
                children: [
                  entry(ring(stories: true), l10n.treeLegendStories),
                  entry(ring(stories: false), l10n.treeLegendNone),
                  entry(
                    SizedBox(
                      width: 22,
                      height: 14,
                      child: CustomPaint(painter: _DotsSample(hk.inkSoft)),
                    ),
                    l10n.treeLegendPending,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "not confirmed" sample: a dotted line, as the artboard legend draws it.
class _DotsSample extends CustomPainter {
  const _DotsSample(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var x = 2.0; x <= size.width - 2; x += 6) {
      canvas.drawPoints(PointMode.points, [Offset(x, size.height / 2)], p);
    }
  }

  @override
  bool shouldRepaint(_DotsSample old) => old.color != color;
}
