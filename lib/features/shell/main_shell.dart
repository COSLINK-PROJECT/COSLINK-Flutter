import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/liquid_glass_bottom_bar.dart';
import '../community/community_screen.dart';
import '../home/home_screen.dart';
import '../messages/messages_screen.dart';
import '../profile/profile_screen.dart';
import '../services/services_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CoslinkColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _index,
              children: [
                HomeScreen(onExploreServices: () => _selectTab(2)),
                const CommunityScreen(),
                const ServicesScreen(),
                const MessagesScreen(),
                const ProfileScreen(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LiquidGlassBottomBar(
              currentIndex: _index,
              onChanged: _selectTab,
            ),
          ),
        ],
      ),
    );
  }
}
