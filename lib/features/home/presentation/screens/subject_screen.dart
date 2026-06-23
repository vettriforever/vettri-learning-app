import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SubjectScreen extends StatelessWidget {
  final String examName;
  final String category;

  const SubjectScreen({
    super.key,
    required this.examName,
    required this.category,
  });

  LinearGradient get _gradient {
    if (category == 'ssc') {
      return const LinearGradient(
        colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    return const LinearGradient(
      colors: [Color(0xFF2E7D32), Color(0xFF66BB6A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    const subjects = [
      _SubjectItem('Maths', Icons.calculate_rounded,
          Color(0xFF1565C0), Color(0xFF42A5F5)),
      _SubjectItem('Reasoning', Icons.psychology_rounded,
          Color(0xFF6A1B9A), Color(0xFFAB47BC)),
      _SubjectItem('PYQ Full Test', Icons.assignment_rounded,
          Color(0xFFE65100), Color(0xFFFF7043)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(examName),
        backgroundColor: _gradient.colors.first,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            decoration: BoxDecoration(gradient: _gradient),
            child: Text(
              'Select a subject to begin',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: subjects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final subject = subjects[index];
                return _SubjectCard(
                  subject: subject,
                  onTap: () => context.push(
                    '/quizzes',
                    extra: {
                      'exam': examName,
                      'subject': subject.name,
                      'category': category,
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectItem {
  final String name;
  final IconData icon;
  final Color colorStart;
  final Color colorEnd;
  const _SubjectItem(this.name, this.icon, this.colorStart, this.colorEnd);
}

class _SubjectCard extends StatelessWidget {
  final _SubjectItem subject;
  final VoidCallback onTap;

  const _SubjectCard({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradient = LinearGradient(
      colors: [subject.colorStart, subject.colorEnd],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: subject.colorStart.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(subject.icon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  subject.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
