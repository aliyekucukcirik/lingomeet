import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'services/meeting_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      debugPrint('Firebase init error (continuing in Demo Mode): $e');
    }
  }

  final settingsService = SettingsService();
  await settingsService.init();

  runApp(LingoMeetApp(settingsService: settingsService));
}

class LingoMeetApp extends StatelessWidget {
  final SettingsService settingsService;

  const LingoMeetApp({super.key, required this.settingsService});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ChangeNotifierProvider<MeetingService>(
          create: (_) => MeetingService(settings: settingsService),
        ),
      ],
      child: MaterialApp(
        title: 'LingoMeet',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
  }
}
