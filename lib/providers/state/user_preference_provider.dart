import 'package:flutter/widgets.dart';

import '../../service/local_database_service.dart';

class UserPreferenceProvider extends ChangeNotifier {
  final localDatabase = LocalDatabaseService.instance;
  bool _isDarkMode = false;
  bool _notificationsEnabled = true;
  String _currentLanguage = 'en';
  bool _isInitialized = false;

  final List<String> languages = ['en', 'ne'];

  bool get isDarkMode => _isDarkMode;
  bool get notificationsEnabled => _notificationsEnabled;
  String get currentLanguage => _currentLanguage;
  bool get isInitialized => _isInitialized;

  UserPreferenceProvider() {
    _initializePreferences();
  }

  Future<void> _initializePreferences() async {
    try {
      await localDatabase.initializePreferences();
      _isDarkMode = await localDatabase.isDarkTheme();
      _notificationsEnabled = await localDatabase.areNotificationsEnabled();
      _currentLanguage = await localDatabase.currentLanguage();
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error initializing preferences: $e');
      _isDarkMode = false;
      // Asymmetric with darkMode: opt-out defaults to today's behaviour.
      _notificationsEnabled = true;
      _currentLanguage = 'en';
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> setDarkMode(bool isDark) async {
    if (_isDarkMode == isDark) return; // Avoid unnecessary updates
    try {
      await localDatabase.setDarkTheme(isDark);
      _isDarkMode = isDark;
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting dark mode: $e');
    }
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    if (_notificationsEnabled == enabled) return; // Avoid unnecessary updates
    try {
      await localDatabase.setNotificationsEnabled(enabled);
      _notificationsEnabled = enabled;
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting notifications enabled: $e');
    }
  }

  Future<void> setLanguage(String language) async {
    if (!languages.contains(language)) return; // Validate language
    if (_currentLanguage == language) return; // Avoid unnecessary updates

    try {
      await localDatabase.setLanguage(language);
      _currentLanguage = language;
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting language: $e');
    }
  }
}
