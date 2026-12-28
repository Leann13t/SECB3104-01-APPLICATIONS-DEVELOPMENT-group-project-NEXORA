import 'package:flutter/material.dart';
import '../viewmodels/app_data.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onEditProfile});

  /// Opens the username/bio editor on the Profile screen. Called after
  /// Settings closes, so the editor shows on top of Profile.
  final VoidCallback? onEditProfile;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _locationEnabled = true;
  String _selectedLanguage = 'English';

  static const Color navy = Color(0xFF1C2B49);
  static const Color background = Color(0xFFFFF8EF);
  static const Color border = Color(0xFFE5D8C9);
  static const Color grey = Color(0xFF7A7A7A);

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose Language'),
        content: RadioGroup<String>(
          groupValue: _selectedLanguage,
          onChanged: (value) {
            if (value == null) return;
            setState(() => _selectedLanguage = value);
            Navigator.pop(dialogContext);
            _showMessage('Language selected: $value');
          },
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(value: 'English', title: Text('English')),
              RadioListTile<String>(value: '中文', title: Text('中文')),
              RadioListTile<String>(
                value: 'Bahasa Melayu',
                title: Text('Bahasa Melayu'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAccountDetails() {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? 'Not signed in';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Account & Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Email address'),
            const SizedBox(height: 6),
            SelectableText(email),
            const SizedBox(height: 16),
            const Text(
              'Your account information is managed securely through LoraGuide.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          if (user != null && widget.onEditProfile != null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pop(context);
                widget.onEditProfile!();
              },
              child: const Text('Edit profile'),
            ),
        ],
      ),
    );
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Help & Support'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'How do I discover cultural places?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Open the Map or Hunt tab to explore cultural discoveries.'),
              SizedBox(height: 14),
              Text(
                'How do I contribute a place?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Open the Add tab and submit information about a cultural place.',
              ),
              SizedBox(height: 14),
              Text(
                'How do I manage my profile?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Visit the Profile tab to view your contributions and badges.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'LoraGuide',
      applicationVersion: '1.0',
      applicationLegalese: 'Group NEXORA\nSECB3104 Applications Development',
    );
  }

  Widget _settingTile({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    // A Material (not a coloured Container) so the ListTile's tap ripple
    // shows and Flutter does not assert about hidden ink splashes.
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: border),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 5,
          ),
          title: Text(
            title,
            style: GoogleFonts.nunito(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: navy,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: GoogleFonts.nunito(fontSize: 10, color: grey),
          ),
          trailing: const Icon(Icons.chevron_right, color: Color(0xFF33383F)),
          onTap: onTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        foregroundColor: navy,
        title: Text(
          'Settings',
          style: GoogleFonts.nunito(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: navy,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: border),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          children: [
            _settingTile(
              title: 'Account & Profile',
              subtitle: 'Manage your personal details',
              onTap: _showAccountDetails,
            ),

            _settingTile(
              title: 'Notifications',
              subtitle: 'Manage unread badges on Home and Map',
              onTap: () {
                final inbox = AppScope.of(context).discoveries.notices;
                showDialog(
                  context: context,
                  builder: (dialogContext) => ListenableBuilder(
                    listenable: inbox,
                    builder: (context, _) => AlertDialog(
                      title: const Text('Notifications'),
                      content: SwitchListTile(
                        title: const Text('Show unread badge'),
                        subtitle: Text(inbox.signedIn ? 'You can always open the bell to see your updates.' : 'Sign in to change this setting.'),
                        value: inbox.enabled,
                        onChanged: inbox.signedIn ? inbox.setEnabled : null,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            _settingTile(
              title: 'Location Privacy',
              subtitle: 'Control location permissions',
              onTap: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => StatefulBuilder(
                    builder: (context, updateDialog) => AlertDialog(
                      title: const Text('Location Privacy'),
                      content: SwitchListTile(
                        title: const Text('Allow location features'),
                        subtitle: const Text(
                          'Control location-related features in LoraGuide.',
                        ),
                        value: _locationEnabled,
                        onChanged: (value) {
                          setState(() {
                            _locationEnabled = value;
                          });
                          updateDialog(() {});
                        },
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            _settingTile(
              title: 'Language',
              subtitle: _selectedLanguage,
              onTap: _showLanguageDialog,
            ),

            _settingTile(
              title: 'Help & Support',
              subtitle: 'FAQs and contact',
              onTap: _showHelp,
            ),

            _settingTile(
              title: 'About LoraGuide',
              subtitle: 'Version 1.0',
              onTap: _showAbout,
            ),
          ],
        ),
      ),
    );
  }
}
