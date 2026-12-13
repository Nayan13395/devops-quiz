import 'package:flutter/material.dart';
import 'set_screen.dart';
import '../widgets/category_button.dart';
import '../l10n/app_localizations.dart';

class ScriptingScreen extends StatefulWidget {
  const ScriptingScreen({super.key});

  @override
  State<ScriptingScreen> createState() => _ScriptingScreenState();
}

class _ScriptingScreenState extends State<ScriptingScreen> {
  bool _isGridView = false;

  Widget scriptingCard(
    BuildContext context, {
    required String title,
    required String category,
  }) {
    return CategoryButton(
      title: title,
      category: category,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SetScreen(category: category)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = [
      (l10n.bashScripting, 'Bash'),
      ('Python', 'Python'),
      ('Perl', 'Perl'),
      ('PowerShell', 'PowerShell'),
      ('JavaScript', 'JavaScript'),
      ('Ruby', 'Ruby'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.scripting),
        actions: [
          IconButton(
            key: const ValueKey('scripting-view-toggle'),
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
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: _isGridView
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 700 ? 3 : 2;
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(16) / 16;
                  return GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 0,
                      mainAxisExtent: 132 * textScale,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, index) => scriptingCard(
                      context,
                      title: items[index].$1,
                      category: items[index].$2,
                    ),
                  );
                },
              )
            : ListView(
                children: [
                  for (final item in items)
                    scriptingCard(context, title: item.$1, category: item.$2),
                ],
              ),
      ),
    );
  }
}
