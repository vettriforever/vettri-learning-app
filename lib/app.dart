import 'package:flutter/material.dart';
import 'package:rrb_course_app/core/theme/app_theme.dart';
import 'package:rrb_course_app/core/router/app_router.dart';

class RRBCourseApp extends StatelessWidget {
  const RRBCourseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Vettri Learning',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: AppRouter.router,
    );
  }
}
