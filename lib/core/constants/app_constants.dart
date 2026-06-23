import 'package:rrb_course_app/core/config/env.dart';

/// Razorpay key id, sourced from `.env` (see [Env]).
/// PRODUCTION TODO: set a live key (rzp_live_...) in `.env` before going live.
/// A test key will NOT process real payments.
String get kRazorpayKeyId => Env.razorpayKeyId;
