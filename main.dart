import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'engine.dart';
import 'toast.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

// Caducidad cada 2 meses (igual que en la versión de Godot).
// En cada versión nueva cambia BUILD_DATE por la fecha de hoy.
const String buildDate = '2026-12-11';
const int validDays = 60;
const String telegramUrl = 'https://t.me/HARDFMO';

bool isExpired() {
  final limit = DateTime.parse(buildDate).add(const Duration(days: validDays));
  return DateTime.now().isAfter(limit);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await engine.init();
  final handler = await AudioService.init(
    builder: () => DjHandler(engine),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.djmusicpro.audio',
      androidNotificationChannelName: 'DJ Music Pro',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  engine.attach(handler);
  runApp(const DjApp());
}

class DjApp extends StatelessWidget {
  const DjApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DJ Music Pro',
      debugShowCheckedModeBanner: false,
      theme: djTheme(),
      scaffoldMessengerKey: messengerKey,
      home: isExpired() ? const ExpiredPage() : const HomePage(),
    );
  }
}

class ExpiredPage extends StatelessWidget {
  const ExpiredPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_clock, size: 80, color: kPink),
            const SizedBox(height: 16),
            const Text('Esta versión caducó',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Descarga la versión nueva en el canal de Telegram.',
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => launchUrl(Uri.parse(telegramUrl),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.telegram),
              label: const Text('Abrir Telegram HARDFMO'),
            ),
          ]),
        ),
      ),
    );
  }
}
