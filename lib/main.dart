import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rrb_course_app/app.dart';
import 'package:rrb_course_app/core/config/env.dart';
import 'package:rrb_course_app/core/services/fcm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load runtime configuration (.env) before anything reads it.
  await Env.load();

  await Firebase.initializeApp();

  // Note: On mobile, Firebase Auth automatically persists session
  // No need to call setPersistence (only works on web)

  // Check if user is already logged in
  final _ = FirebaseAuth.instance.currentUser;

  // FCM init in background - don't block app startup
  unawaited(
    FCMService().init().catchError((_) {}),
  );
  runApp(const ProviderScope(child: RRBCourseApp()));
}
