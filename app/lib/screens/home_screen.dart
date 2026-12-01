import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import 'classroom/classrooms_screen.dart';
import 'meeting/meetings_overview_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import 'admin/admin_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final isAdmin = auth.user?.isAdmin ?? false;

    final screens = [
      const ClassroomsScreen(),
      const MeetingsOverviewScreen(),
      const NotificationsScreen(),
      const SettingsScreen(),
      if (isAdmin) const AdminScreen(),
    ];

    final destinations = [
      const NavigationDestination(
        icon: Icon(Icons.class_outlined),
        selectedIcon: Icon(Icons.class_),
        label: 'Classes',
      ),
      const NavigationDestination(
        icon: Icon(Icons.videocam_outlined),
        selectedIcon: Icon(Icons.videocam),
        label: 'Meetings',
      ),
      const NavigationDestination(
        icon: Icon(Icons.notifications_outlined),
        selectedIcon: Icon(Icons.notifications),
        label: 'Alerts',
      ),
      const NavigationDestination(
        icon: Icon(Icons.settings_outlined),
        selectedIcon: Icon(Icons.settings),
        label: 'Settings',
      ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'Admin',
        ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: destinations,
      ),
    );
  }
}
