import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class PlaylistHeading extends StatelessWidget {
  const PlaylistHeading({
    super.key,
    required this.title,
    this.action,
    this.showBrand = false,
  });
  final String title;
  final Widget? action;
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showBrand) ...[
          Row(
            children: [
              Icon(
                Icons.graphic_eq_rounded,
                color: context.colorScheme.primary,
                size: 23,
              ),
              const SizedBox(width: 6),
              Text(
                context.l10n.appTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: showBrand ? 38 : 29,
                    height: 1.08,
                    letterSpacing: -1.6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ),
      ],
    );
  }
}
