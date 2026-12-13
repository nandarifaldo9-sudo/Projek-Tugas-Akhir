import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.path,
    this.radius = 30,
  });
  final String name;
  final String? path;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? 'F'
        : name.trim().characters.first.toUpperCase();
    final fallback = Center(
      child: Text(
        initials,
        style: TextStyle(
          fontSize: radius * .8,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.teal.withValues(alpha: .4),
          width: 2,
        ),
      ),
      padding: const EdgeInsets.all(3),
      child: ClipOval(
        child: ColoredBox(
          color: AppColors.tealTint,
          child: path == null
              ? fallback
              : Image.file(
                  File(path!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stack) => fallback,
                ),
        ),
      ),
    );
  }
}
