// lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

// services/widgets (use the correct relative paths you actually have)
import 'notification_service.dart';
import 'map_picker.dart';

// core screens
import 'splash_screen.dart';
import 'home_screen.dart';
import 'phone_auth.dart';
import 'ride_feed_screen.dart';
import 'post_ride_screen.dart';
import 'profile_setup_screen.dart';
import 'social_feed_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase first
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize notifications (asks permission on iOS, registers token, sets listeners)
  await NotificationService().init();

  runApp(const RideSaathiApp());
}

class RideSaathiApp extends StatelessWidget {
  const RideSaathiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JuggadRide',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.teal),

      // Start with splash screen which routes to auth/feed
      home: const SplashScreen(),

      routes: {
        '/phoneAuth': (c) => const PhoneAuthScreen(),
        '/rideFeed': (c) => const RideFeedScreen(),
        '/postRide': (c) => const PostRideScreen(),
        '/profileSetup': (c) => const ProfileSetupScreen(),
        '/social': (c) => const SocialFeedScreen(),
        '/home': (c) => const HomeScreen(),
      },
    );
  }
}
