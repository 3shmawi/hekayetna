import 'dart:math' as math;

import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// A person's avatar: the photo when there is one, else their first letter
/// on a tint. Members are olive-tint; narrators of the open story are
/// terracotta-tint (Design System PersonChip card).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    required this.name,
    this.photoUrl,
    this.size,
    this.tone = PersonAvatarTone.olive,
    this.cornerRadius,
    super.key,
  });

  final String name;
  final String? photoUrl;

  /// Defaults to the Design System `avatar` size (44).
  final double? size;
  final PersonAvatarTone tone;

  /// A rounded square instead of a circle (the person sheet portrait,
  /// radius 24 at 88).
  final double? cornerRadius;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final diameter = size ?? AppDimens.avatar;
    final (background, foreground) = switch (tone) {
      PersonAvatarTone.olive => (
        Theme.of(context).colorScheme.primaryContainer,
        Theme.of(context).colorScheme.primary,
      ),
      PersonAvatarTone.terracotta => (hk.recordTint, hk.record),
    };
    return Semantics(
      label: name,
      image: photoUrl != null,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: cornerRadius == null ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: cornerRadius == null
              ? null
              : BorderRadius.circular(cornerRadius!),
          color: background,
          image: photoUrl == null
              ? null
              : DecorationImage(
                  image: NetworkImage(photoUrl!),
                  fit: BoxFit.cover,
                ),
        ),
        alignment: Alignment.center,
        child: photoUrl == null
            ? ExcludeSemantics(
                // Scale the letter to the circle: the fixed title size clipped
                // Arabic letters (tall, with marks) in the small avatars.
                child: Text(
                  _initial(name),
                  maxLines: 1,
                  style: AppTextStyles.title.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                    // Scales with the circle (44px → 18, 88px → 35), so big
                    // avatars don't show a tiny letter.
                    fontSize: math.max(15, diameter * 0.4),
                    height: 1,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// The first letter of [name], uppercased (Latin), or "?" when empty.
String _initial(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
}

enum PersonAvatarTone { olive, terracotta }
