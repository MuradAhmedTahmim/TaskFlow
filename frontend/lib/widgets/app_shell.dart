import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../services/auth_provider.dart';
import '../services/notification_center.dart';
import '../services/theme_controller.dart';
import '../theme.dart';
import 'common.dart';

class _Dest {
  const _Dest(this.path, this.label, this.icon, this.selectedIcon);
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Dest('/', 'Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard),
  _Dest('/projects', 'Projects', Icons.folder_outlined, Icons.folder),
  _Dest('/tasks', 'Tasks', Icons.check_circle_outline, Icons.check_circle),
  _Dest('/team', 'Team', Icons.groups_outlined, Icons.groups),
  _Dest('/notifications', 'Notifications', Icons.notifications_outlined, Icons.notifications),
  _Dest('/profile', 'Profile', Icons.person_outline, Icons.person),
];

/// Responsive navigation: side rail on wide screens, drawer on narrow ones.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index {
    for (var i = _destinations.length - 1; i > 0; i--) {
      if (location.startsWith(_destinations[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _SideNav(selected: _index),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const _Logo(),
        actions: const [ThemeToggleButton(), _BellButton(), SizedBox(width: 4), _UserMenu(), SizedBox(width: 8)],
      ),
      drawer: Theme(
        data: buildSidebarTheme(Theme.of(context).brightness),
        child: Drawer(child: SafeArea(child: _NavList(selected: _index, closeDrawer: true))),
      ),
      body: child,
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.task_alt, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Text('TaskFlow', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _SideNav extends StatelessWidget {
  const _SideNav({required this.selected});
  final int selected;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Theme(
      data: buildSidebarTheme(brightness),
      child: Material(
        color: AppColors.sidebar(brightness),
        child: SizedBox(
          width: 240,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(padding: EdgeInsets.fromLTRB(20, 24, 20, 24), child: _Logo()),
                Expanded(child: _NavList(selected: selected)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ThemeModeSelector(pageBrightness: brightness),
                ),
                const Divider(height: 1),
                const Padding(padding: EdgeInsets.all(12), child: _UserTile()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavList extends StatelessWidget {
  const _NavList({required this.selected, this.closeDrawer = false});
  final int selected;
  final bool closeDrawer;

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationCenter>().unread;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        if (closeDrawer) const Padding(padding: EdgeInsets.fromLTRB(8, 8, 8, 20), child: _Logo()),
        for (var i = 0; i < _destinations.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: ListTile(
              selected: i == selected,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              leading: _UnreadBadge(
                count: _destinations[i].path == '/notifications' ? unread : 0,
                child: Icon(i == selected ? _destinations[i].selectedIcon : _destinations[i].icon),
              ),
              title: Text(_destinations[i].label, style: const TextStyle(fontWeight: FontWeight.w500)),
              onTap: () {
                if (closeDrawer) Navigator.of(context).pop();
                context.go(_destinations[i].path);
              },
            ),
          ),
      ],
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    return Badge(label: Text(count > 99 ? '99+' : '$count'), child: child);
  }
}

/// Bell with unread badge, used in the narrow-screen app bar.
class _BellButton extends StatelessWidget {
  const _BellButton();

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationCenter>().unread;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.go('/notifications'),
      icon: _UnreadBadge(count: unread, child: const Icon(Icons.notifications_outlined)),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    return Row(
      children: [
        UserAvatar(user: user, radius: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.displayName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('@${user.username}',
                  overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Log Out',
          icon: const Icon(Icons.logout),
          onPressed: () => confirmLogout(context),
        ),
      ],
    );
  }
}

class _UserMenu extends StatelessWidget {
  const _UserMenu();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Account',
      onSelected: (v) => v == 'profile' ? context.go('/profile') : confirmLogout(context),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'profile', child: ListTile(leading: Icon(Icons.person_outline), title: Text('Profile'))),
        PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Log Out'))),
      ],
      child: UserAvatar(user: user, radius: 16),
    );
  }
}

/// Sun / moon button for the narrow-screen app bar: flips light and dark.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
      icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => context.read<ThemeController>().toggle(Theme.of(context).brightness),
    );
  }
}

/// Compact System / Light / Dark switch shown at the bottom of the sidebar.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key, required this.pageBrightness});
  final Brightness pageBrightness;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        for (final m in ThemeMode.values)
          Expanded(
            child: Tooltip(
              message: '${ThemeController.labels[m]} theme',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => controller.setMode(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: controller.mode == m ? Colors.white.withValues(alpha: 0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(ThemeController.icons[m], size: 16,
                        color: Colors.white.withValues(alpha: controller.mode == m ? 1 : 0.6)),
                    const SizedBox(width: 5),
                    Text(ThemeController.labels[m]!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: controller.mode == m ? FontWeight.w600 : FontWeight.w400,
                          color: Colors.white.withValues(alpha: controller.mode == m ? 1 : 0.65),
                        )),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

Future<void> confirmLogout(BuildContext context) async {
  final ok = await confirmDialog(context, title: 'Log Out?', message: 'You will need to sign in again.', action: 'Log Out');
  if (ok && context.mounted) await context.read<AuthProvider>().logout();
}
