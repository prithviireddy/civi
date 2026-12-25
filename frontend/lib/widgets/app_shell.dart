import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'milestone.dart';

class ShellPage {
  const ShellPage(this.label, this.icon, this.build);
  final String label;
  final IconData icon;
  final WidgetBuilder build;
}

/// Navigation around every signed-in screen: a green board at the side on wide
/// screens, a bar at the bottom on phones.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.pages, required this.index, required this.onSelect});
  final List<ShellPage> pages;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    // The key makes each visit load fresh data.
    final page = KeyedSubtree(key: ValueKey(index), child: pages[index].build(context));
    if (isWide(context)) {
      return Scaffold(
        body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _SideBoard(pages: pages, index: index, onSelect: onSelect),
          Expanded(child: SafeArea(left: false, child: page)),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.board,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: Gap.m,
        title: const Brand(),
        actions: [
          IconButton(tooltip: 'Log out', icon: const Icon(Icons.logout_rounded), onPressed: () => confirmLogout(context)),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: SafeArea(top: false, child: page),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: index,
        onDestinationSelected: onSelect,
        destinations: [for (final p in pages) NavigationDestination(icon: Icon(p.icon), label: p.label)],
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const ExcludeSemantics(child: Milestone(text: 'C', cap: AppColors.paint, width: 27)),
        const SizedBox(width: 11),
        Text('CivicSafe', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
      ]);
}

class _SideBoard extends StatelessWidget {
  const _SideBoard({required this.pages, required this.index, required this.onSelect});
  final List<ShellPage> pages;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = context.watch<AuthProvider>().user;
    return Material(
      color: AppColors.board,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: 236,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 26, 14, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.only(left: 10), child: Brand()),
              const SizedBox(height: 32),
              for (final (i, p) in pages.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Semantics(
                    selected: i == index,
                    child: ListTile(
                      dense: true,
                      minTileHeight: 48,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
                      selected: i == index,
                      selectedTileColor: AppColors.stone,
                      selectedColor: AppColors.board,
                      iconColor: Colors.white,
                      textColor: Colors.white,
                      hoverColor: Colors.white12,
                      leading: Icon(p.icon, size: 22),
                      title: Text(p.label, style: text.titleSmall?.copyWith(color: i == index ? AppColors.board : Colors.white)),
                      onTap: () => onSelect(i),
                    ),
                  ),
                ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(user?.fullName ?? user?.email ?? '',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall?.copyWith(color: Colors.white)),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white, textStyle: text.labelMedium),
                  onPressed: () => confirmLogout(context),
                  child: const Text('Log out'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> confirmLogout(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out of CivicSafe?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log out')),
      ],
    ),
  );
  if (yes ?? false) await auth.logout();
}
