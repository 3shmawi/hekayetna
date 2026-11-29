import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_list.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:family_stories/core/ui/app_section_label.dart';
import 'package:family_stories/core/ui/app_text_field.dart';
import 'package:family_stories/core/ui/app_ui.dart'
    show AppIconButton, showAppSheet;
import 'package:flutter/material.dart';

// Selects, choices and menus in the app's own look. Screens never use the
// Material dropdown, radio or popup menu (docs/design.md).

/// One option of an [AppSelectField] or [AppChoiceList].
class AppOption<T> {
  const AppOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.leading,
    this.key,
  });

  final T value;
  final String label;
  final String? subtitle;
  final Widget? leading;

  /// Key of this option's row, for tests and automation.
  final Key? key;
}

/// More options than this get a search box in the sheet.
const _searchThreshold = 8;

/// A select: looks like [AppTextField] (label above, surface box, 1.5 line
/// border) and opens a sheet of options when tapped. Replaces the Material
/// dropdown. `onChanged == null` disables it.
class AppSelectField<T> extends StatelessWidget {
  const AppSelectField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.fieldKey,
    this.errorText,
    super.key,
  });

  final String label;
  final T? value;
  final List<AppOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? hint;

  /// Key of the tappable box, for tests and automation.
  final Key? fieldKey;
  final String? errorText;

  AppOption<T>? get _selected {
    for (final o in options) {
      if (o.value == value) return o;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showAppSheet<({T value})>(
      context,
      builder: (sheet) =>
          _SelectSheet<T>(title: label, options: options, value: value),
    );
    if (picked != null) onChanged?.call(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final selected = _selected;
    final hasError = errorText != null;
    final enabled = onChanged != null;
    final radius = BorderRadius.circular(AppDimens.radiusMd);
    final textStyle = AppTextStyles.body.copyWith(
      color: selected != null ? scheme.onSurface : hk.inkSoft,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppDimens.xs,
            bottom: AppDimens.sm,
          ),
          child: ExcludeSemantics(
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(color: hk.inkSoft),
            ),
          ),
        ),
        Semantics(
          container: true,
          button: true,
          enabled: enabled,
          label: '$label: ${selected?.label ?? hint ?? ''}',
          excludeSemantics: true,
          onTap: enabled ? () => _open(context) : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: AppPressable(
              key: fieldKey,
              onTap: enabled ? () => _open(context) : null,
              borderRadius: radius,
              color: scheme.surface,
              border: BorderSide(
                color: hasError ? scheme.error : hk.line,
                width: hasError ? 2 : 1.5,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: AppDimens.targetMin),
                child: Padding(
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: AppDimens.lg,
                    vertical: AppDimens.md,
                  ),
                  child: Row(
                    children: [
                      if (selected?.leading != null) ...[
                        selected!.leading!,
                        SizedBox(width: AppDimens.md),
                      ],
                      Expanded(
                        child: Text(
                          selected?.label ?? hint ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textStyle,
                        ),
                      ),
                      SizedBox(width: AppDimens.sm),
                      Icon(
                        AdaptiveIcons.chevronDown(context),
                        color: hk.inkSoft,
                        size: AppDimens.iconMd,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: AppDimens.xs,
              top: AppDimens.xs,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                errorText!,
                style: AppTextStyles.caption.copyWith(color: scheme.error),
              ),
            ),
          ),
      ],
    );
  }
}

class _SelectSheet<T> extends StatefulWidget {
  const _SelectSheet({
    required this.title,
    required this.options,
    required this.value,
  });

  final String title;
  final List<AppOption<T>> options;
  final T? value;

  @override
  State<_SelectSheet<T>> createState() => _SelectSheetState<T>();
}

class _SelectSheetState<T> extends State<_SelectSheet<T>> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? widget.options
        : [
            for (final o in widget.options)
              if (o.label.toLowerCase().contains(q)) o,
          ];
    final searchable = widget.options.length > _searchThreshold;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: AppTextStyles.title.copyWith(color: scheme.onSurface),
          ),
          SizedBox(height: AppDimens.lg),
          if (searchable) ...[
            AppTextField(
              label: widget.title,
              controller: _search,
              prefixIcon: AdaptiveIcons.search(context),
              onChanged: (v) => setState(() => _query = v),
            ),
            SizedBox(height: AppDimens.lg),
          ],
          if (shown.isNotEmpty)
            AppGroupCard(
              children: [
                for (final o in shown)
                  AppPressable(
                    key: o.key,
                    onTap: () => Navigator.pop(context, (value: o.value)),
                    child: Semantics(
                      selected: o.value == widget.value,
                      child: AppListRow(
                        leading: o.leading ?? const SizedBox.shrink(),
                        title: o.label,
                        subtitle: o.subtitle,
                        trailing: o.value == widget.value
                            ? Icon(
                                AdaptiveIcons.check(context),
                                color: scheme.primary,
                                size: AppDimens.iconMd,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A single-choice list: rows on one card with a radio indicator. Replaces
/// `RadioListTile` groups.
class AppChoiceList<T> extends StatelessWidget {
  const AppChoiceList({
    required this.options,
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final List<AppOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          AppSectionLabel(label!),
          SizedBox(height: AppDimens.sm),
        ],
        AppGroupCard(
          children: [
            for (final o in options)
              AppPressable(
                key: o.key,
                onTap: () => onChanged(o.value),
                child: Semantics(
                  inMutuallyExclusiveGroup: true,
                  checked: o.value == value,
                  button: true,
                  child: AppListRow(
                    leading: _RadioDot(selected: o.value == value),
                    title: o.label,
                    subtitle: o.subtitle,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = AppDimens.iconMd;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      curve: AppMotion.standard,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? scheme.primary : context.hk.line,
          width: 2,
        ),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.standard,
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
          ),
        ),
      ),
    );
  }
}

/// One entry of an [AppMenuButton].
class AppMenuItem<T> {
  const AppMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
    this.key,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool destructive;
  final Key? key;
}

/// An icon button that opens a sheet of actions. Replaces `PopupMenuButton`.
/// The sheet closes first, then [onSelected] runs.
class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    required this.items,
    required this.onSelected,
    required this.tooltip,
    this.icon,
    super.key,
  });

  final List<AppMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final String tooltip;

  /// Defaults to [AdaptiveIcons.more].
  final IconData? icon;

  Future<void> _open(BuildContext context) async {
    final picked = await showAppSheet<({T value})>(
      context,
      builder: (sheet) {
        final scheme = Theme.of(sheet).colorScheme;
        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppDimens.lg,
            0,
            AppDimens.lg,
            AppDimens.lg,
          ),
          child: AppGroupCard(
            children: [
              for (var i = 0; i < items.length; i++)
                _row(sheet, scheme, i, items[i]),
            ],
          ),
        );
      },
    );
    if (picked != null) onSelected(picked.value);
  }

  Widget _row(
    BuildContext sheet,
    ColorScheme scheme,
    int index,
    AppMenuItem<T> item,
  ) {
    final color = item.destructive ? scheme.error : scheme.onSurface;
    return AppPressable(
      key: item.key ?? Key('menu_item_$index'),
      onTap: () => Navigator.pop(sheet, (value: item.value)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: AppDimens.targetMin + AppDimens.lg,
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
          child: Row(
            children: [
              if (item.icon != null) ...[
                Icon(item.icon, color: color, size: AppDimens.iconMd),
                SizedBox(width: AppDimens.md),
              ],
              Expanded(
                child: Text(
                  item.label,
                  style: AppTextStyles.label.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: icon ?? AdaptiveIcons.more(context),
      tooltip: tooltip,
      onPressed: () => _open(context),
    );
  }
}
