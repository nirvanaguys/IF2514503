import 'package:flutter/material.dart';

import '../features/auth/services/auth_service.dart';
import '../features/diagnosis/diagnosis_screen.dart';
import '../features/home/screens/home_screen.dart';
import '../features/marketplace/screens/marketplace_screen.dart';
import '../features/notifications/services/notification_service.dart';
import '../features/profile/screens/profile_screen.dart';
import 'widgets/main_bottom_nav.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  late int _currentIndex;
  late final ValueNotifier<int> _tabActivationNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex;
    _tabActivationNotifier = ValueNotifier<int>(widget.initialIndex);
    _syncNotificationsAndReminders();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabActivationNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncNotificationsAndReminders();
    }
  }

  Future<void> _syncNotificationsAndReminders() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null || userId.isEmpty) return;
    await NotificationService().syncCareReminders(userId);
    await NotificationService().refreshUnreadCount(userId);
  }

  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      setState(() => _currentIndex = index);
    }
    _tabActivationNotifier.value = index;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(
            onStartDiagnosis: () => _onTabSelected(1),
            onOpenMarketplace: () => _onTabSelected(2),
            onOpenProfile: () => _onTabSelected(3),
            tabActivationListenable: _tabActivationNotifier,
          ),
          DiagnosisScreen(
            onOpenProfile: () => _onTabSelected(3),
            tabActivationListenable: _tabActivationNotifier,
          ),
          MarketplaceScreen(
            onNavigateToDiagnosis: () => _onTabSelected(1),
            onOpenProfile: () => _onTabSelected(3),
            tabActivationListenable: _tabActivationNotifier,
          ),
          ProfileScreen(tabActivationListenable: _tabActivationNotifier),
        ],
      ),
      bottomNavigationBar: MainBottomNav(
        currentIndex: _currentIndex,
        onTap: _onTabSelected,
      ),
    );
  }
}
