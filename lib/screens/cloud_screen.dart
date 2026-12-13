import 'package:flutter/material.dart';

import '../widgets/category_button.dart';
import '../l10n/app_localizations.dart';
import 'set_screen.dart';

class CloudScreen extends StatefulWidget {
  const CloudScreen({super.key});

  @override
  State<CloudScreen> createState() => _CloudScreenState();
}

class _CloudScreenState extends State<CloudScreen> {
  bool _isGridView = false;

  static const _categories = [
    'AWS',
    'Azure',
    'GCP',
    'Oracle Cloud',
    'IBM Cloud',
    'Multi Cloud',
    'Hybrid Cloud',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.cloudComputing),
        actions: [
          IconButton(
            key: const ValueKey('cloud-view-toggle'),
            tooltip: _isGridView
                ? l10n.switchToListView
                : l10n.switchToGridView,
            onPressed: () => setState(() => _isGridView = !_isGridView),
            icon: Icon(
              _isGridView
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: _isGridView
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 700 ? 3 : 2;
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(16) / 16;
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 0,
                      mainAxisExtent: 132 * textScale,
                    ),
                    itemCount: _categories.length,
                    itemBuilder: (_, index) =>
                        CloudCard(category: _categories[index]),
                  );
                },
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  12,
                  12,
                  12,
                  // Extra bottom space so the
                  // Hybrid Cloud card can scroll
                  // above the navigation bar.
                  40,
                ),
                children: [
                  for (final category in _categories)
                    CloudCard(category: category),
                ],
              ),
      ),
    );
  }
}

class CloudCard extends StatelessWidget {
  final String category;

  const CloudCard({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return CategoryButton(
      title: category,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SetScreen(category: category)),
        );
      },
    );
  }
}
