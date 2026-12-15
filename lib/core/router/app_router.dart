import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/features/admin/screens/admin_analytics_screen.dart';
import 'package:rrb_course_app/features/admin/screens/admin_dashboard_screen.dart';
import 'package:rrb_course_app/features/admin/screens/manage_courses_screen.dart';
import 'package:rrb_course_app/features/admin/screens/manage_materials_screen.dart';
import 'package:rrb_course_app/features/admin/screens/manage_quizzes_screen.dart';
import 'package:rrb_course_app/features/admin/screens/create_quiz_screen.dart';
import 'package:rrb_course_app/features/auth/presentation/screens/login_screen.dart';
import 'package:rrb_course_app/features/auth/presentation/screens/signup_screen.dart';
import 'package:rrb_course_app/features/auth/presentation/screens/splash_screen.dart';
import 'package:rrb_course_app/features/auth/presentation/screens/verify_email_screen.dart';
import 'package:rrb_course_app/features/courses/presentation/screens/course_detail_screen.dart';
import 'package:rrb_course_app/features/courses/presentation/screens/course_list_screen.dart';
import 'package:rrb_course_app/features/courses/presentation/screens/pdf_viewer_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/exam_category_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/free_course_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/general_science_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/help_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/home_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/main_shell_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/privacy_policy_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/profile_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/purchased_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/subject_screen.dart';
import 'package:rrb_course_app/features/home/presentation/screens/terms_screen.dart';
import 'package:rrb_course_app/features/payment/screens/play_billing_payment_screen.dart';
import 'package:rrb_course_app/features/quiz/presentation/screens/quiz_list_screen.dart';
import 'package:rrb_course_app/features/quiz/presentation/screens/quiz_taking_screen.dart';
import 'package:rrb_course_app/features/quiz/presentation/screens/quiz_result_screen.dart';
import 'package:rrb_course_app/features/quiz/presentation/screens/quiz_history_screen.dart';

class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (_, __) => const SignupScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (_, __) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, __) => const AdminDashboardScreen(),
        routes: [
          GoRoute(
            path: 'courses',
            builder: (_, __) => const ManageCoursesScreen(),
          ),
          GoRoute(
            path: 'materials',
            builder: (_, __) => const ManageMaterialsScreen(),
          ),
          GoRoute(
            path: 'quizzes',
            builder: (_, __) => const ManageQuizzesScreen(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, state) => CreateQuizScreen(
                  initialCategory:
                      state.extra is String ? state.extra as String : null,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'analytics',
            builder: (_, __) => const AdminAnalyticsScreen(),
          ),
        ],
      ),
      // PDF Viewer route (outside shell — full screen reader)
      GoRoute(
        path: '/pdf-viewer',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return PdfViewerScreen(
            url: extra['url'] as String? ?? '',
            title: extra['title'] as String? ?? 'PDF',
          );
        },
      ),
      // Terms & Conditions (outside shell — full screen)
      GoRoute(
        path: '/terms',
        builder: (_, __) => const TermsScreen(),
      ),
      // Privacy Policy (outside shell — full screen)
      GoRoute(
        path: '/privacy',
        builder: (_, __) => const PrivacyPolicyScreen(),
      ),
      // Quiz Result route (outside shell)
      GoRoute(
        path: '/quiz-result',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return QuizResultScreen(
            totalQuestions: extra?['total'] ?? 0,
            correctAnswers: extra?['correct'] ?? 0,
            percentage: extra?['percentage'] ?? 0.0,
            obtainedMarks: extra?['obtainedMarks'] ?? 0,
            totalMarks: extra?['totalMarks'] ?? 0,
            quizId: extra?['quizId'] ?? '',
            saved: extra?['saved'] ?? true,
          );
        },
      ),
      // Quiz attempt history (outside shell)
      GoRoute(
        path: '/quiz-history',
        builder: (_, __) => const QuizHistoryScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, __) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'courses/:type',
                    builder: (context, state) {
                      final type = state.pathParameters['type'] ?? 'free';
                      final extra = state.extra as Map<String, dynamic>? ?? {};
                      return CourseListScreen(
                        filterType: type,
                        category: extra['category'] as String? ?? '',
                      );
                    },
                  ),
                  GoRoute(
                    path: 'course/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return CourseDetailScreen(courseId: id);
                    },
                  ),
                  GoRoute(
                    path: 'pay/:courseId',
                    builder: (context, state) {
                      final courseId = state.pathParameters['courseId']!;
                      return PlayBillingPaymentScreen(itemId: courseId);
                    },
                  ),
                  GoRoute(
                    path: 'pay-quiz/:quizId',
                    builder: (context, state) {
                      final quizId = state.pathParameters['quizId']!;
                      return PlayBillingPaymentScreen(
                          itemId: quizId, isQuiz: true);
                    },
                  ),
                  GoRoute(
                    path: 'quizzes',
                    builder: (context, state) {
                      final extra =
                          state.extra as Map<String, dynamic>? ?? {};
                      return QuizListScreen(
                        category: extra['category'] as String? ?? '',
                        subCategory: extra['subCategory'] as String? ?? '',
                        subject: extra['subject'] as String? ?? '',
                        testType: extra['testType'] as String? ?? '',
                        exam: extra['exam'] as String? ?? '',
                        title: extra['title'] as String? ?? '',
                      );
                    },
                  ),
                  GoRoute(
                    path: 'category/:category',
                    builder: (context, state) {
                      final category = state.pathParameters['category']!;
                      return ExamCategoryScreen(category: category);
                    },
                    routes: [
                      GoRoute(
                        path: 'mock-tests',
                        builder: (context, state) => SubjectScreen(
                            category: state.pathParameters['category']!),
                      ),
                      GoRoute(
                        path: 'mock-tests/:subject',
                        builder: (context, state) => TestTypeScreen(
                          category: state.pathParameters['category']!,
                          subject: state.pathParameters['subject']!,
                        ),
                      ),
                      GoRoute(
                        path: 'free',
                        builder: (context, state) => FreeCourseScreen(
                            category: state.pathParameters['category']!),
                      ),
                      GoRoute(
                        path: 'pyp',
                        builder: (context, state) => PypExamScreen(
                            category: state.pathParameters['category']!),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'general-science',
                    builder: (_, __) => const GeneralScienceScreen(),
                  ),
                  GoRoute(
                    path: 'quiz/:id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return QuizTakingScreen(quizId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/purchased',
                builder: (_, __) => const PurchasedScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/help',
                builder: (_, __) => const HelpScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, __) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
