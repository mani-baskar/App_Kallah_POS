import 'package:flutter/material.dart';

import '../../ui_kit/ui_kit.dart';

/// Administration overview: navigation only, not fabricated system metrics.
class OverviewPage extends StatelessWidget {
  const OverviewPage({
    super.key,
    required this.sections,
    required this.onOpenSection,
  });

  final List<UiItem<void>> sections;
  final ValueChanged<String> onOpenSection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: const ValueKey('admin-overview-page'),
      padding: const EdgeInsets.all(16),
      children: [
        Text('Administration Overview', style: theme.textTheme.titleLarge),
        const SizedBox(height: 6),
        const Text(
          'Open an administration area below. System status and alerts will '
          'appear here after their local data sources are connected.',
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 800
                ? 3
                : constraints.maxWidth >= 520
                    ? 2
                    : 1;
            final cardWidth =
                (constraints.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final section in sections)
                  SizedBox(
                    width: cardWidth,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('admin-overview-open-' + section.id),
                        onTap: () => onOpenSection(section.id),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Row(
                            children: [
                              Icon(section.icon,
                                  color: theme.colorScheme.primary),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(section.title,
                                        style: theme.textTheme.titleSmall),
                                    const SizedBox(height: 3),
                                    Text(
                                      section.subtitle ?? '',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
