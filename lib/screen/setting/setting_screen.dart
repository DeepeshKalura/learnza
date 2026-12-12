import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:learnza/l10n/app_localizations.dart';
import 'package:learnza/locator/injector.dart' as di;
import 'package:provider/provider.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/auth_provider.dart';
import '../../providers/state/settings/settings_state_provider.dart';
import '../../providers/state/user_preference_provider.dart';
import '../../router/app_urls.dart';
import '../../service/notification_service.dart';
import '../../utils/theme.dart';

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          localizations?.settingsAppBarTitle ?? 'Settings',
          style: ShadTheme.of(context).textTheme.h3.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Application Settings Card
              _buildSettingsCard(
                icon: LucideIcons.settings,
                title:
                    localizations?.applicationSettingsCardTitle ??
                    'Application Settings',
                children: [
                  _buildSettingsTile(
                    icon: LucideIcons.bell,
                    title: 'Notifications',
                    subtitle: 'Receive updates and alerts',
                    trailing: Consumer<UserPreferenceProvider>(
                      builder: (context, userPreference, child) => Switch(
                        value: userPreference.notificationsEnabled,
                        onChanged: (bool value) async {
                          // Capture before await (logout pattern): no
                          // context use across the gap. Persist first;
                          // only touch the FCM token if the write stuck.
                          final authProvider = context.read<AuthProvider>();
                          final notificationService =
                              di.injector.get<NotificationService>();
                          await userPreference
                              .setNotificationsEnabled(value);
                          if (userPreference.notificationsEnabled != value) {
                            return;
                          }
                          final uid = authProvider.user?.uid;
                          if (uid == null) return;
                          if (value) {
                            await notificationService.getAndSaveToken(uid);
                          } else {
                            await notificationService.removeToken(uid);
                          }
                        },
                        activeThumbColor: primaryColor,
                      ),
                    ),
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.moon,
                    title: localizations?.darkModeTitle ?? 'Dark Mode',
                    subtitle:
                        localizations?.darkModeSubtitle ??
                        'Toggle between light and dark themes',
                    trailing: Consumer<UserPreferenceProvider>(
                      builder: (context, userPreference, child) => Switch(
                        value: userPreference.isDarkMode,
                        onChanged: (bool value) async {
                          await userPreference.setDarkMode(value);
                        },
                        activeThumbColor: primaryColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Language Settings Card
              Consumer<UserPreferenceProvider>(
                builder: (context, userPreference, _) => RadioGroup<String>(
                  groupValue: userPreference.currentLanguage,
                  onChanged: (String? value) async {
                    if (value != null) {
                      await userPreference.setLanguage(value);
                    }
                  },
                  child: _buildSettingsCard(
                    icon: LucideIcons.languages,
                    title:
                        localizations?.languagePreferencesCardTitle ??
                        'Language Preferences',
                    children: [
                      ...userPreference.languages.map(
                        (language) => _buildSettingsTile(
                          icon: LucideIcons.globe,
                          title: language,
                          trailing: Radio<String>(
                            value: language,
                            activeColor: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Account Settings Card
              _buildSettingsCard(
                icon: LucideIcons.user,
                title: localizations?.accountCardTitle ?? 'Account',
                children: [
                  _buildSettingsTile(
                    icon: LucideIcons.logOut,
                    title: localizations?.logoutTitle ?? 'Logout',
                    subtitle:
                        localizations?.logoutSubtitle ??
                        'Sign out of your account',
                    onTap: _showLogoutConfirmation,
                  ),
                  _buildSettingsTile(
                    icon: LucideIcons.lock,
                    title: localizations?.privacyTitle ?? 'Privacy',
                    subtitle:
                        localizations?.privacySubtitle ??
                        'Manage your privacy settings',
                    onTap: () {
                      launchUrl(
                        Uri.parse(
                          'https://sites.google.com/view/shadanda/privacy',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Icon(icon, color: primaryColor, size: 24),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: ShadTheme.of(context).textTheme.h4.copyWith(
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle != null
          ? Text(subtitle, style: const TextStyle(color: Colors.grey))
          : null,
      trailing: trailing,
      onTap: onTap,
    );
  }

  void _showLogoutConfirmation() {
    final localizations = AppLocalizations.of(context);
    // Capture before showDialog: the dialog's own context is not the
    // reliable place to look up providers after async gaps.
    final authProvider = context.read<AuthProvider>();
    showDialog(
      context: context,
      builder: (context) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.all(16.0),
        child: ShadDialog(
          title: Text(localizations?.logoutDialogTitle ?? "Logout"),
          description: Text(
            localizations?.logoutDialogDescription ??
                "Are you sure you want to log out?",
          ),
          actions: [
            ShadButton.outline(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text(localizations?.cancelButton ?? "Cancel"),
            ),
            Consumer<SettingsStateProvider>(
              builder: (context, settingsState, child) {
                return ShadButton.destructive(
                  onPressed: settingsState.isLoading
                      ? null
                      : () async {
                          try {
                            await settingsState.logout(authProvider);
                          } catch (e) {
                            if (!context.mounted) return;
                            ShadToaster.of(context).show(
                              ShadToast.destructive(
                                title: Text(
                                  localizations?.errorTitle ??
                                      'Uh oh! Something went wrong',
                                ),
                                description: Text(e.toString()),
                              ),
                            );
                            return;
                          }
                          if (!context.mounted) return;
                          context.goNamed(AppUrls.authenticationScreen);
                        },
                  child: settingsState.isLoading
                      ? CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            ShadTheme.of(context).colorScheme.primary,
                          ),
                        )
                      : Text(localizations?.logoutButton ?? "Logout"),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
