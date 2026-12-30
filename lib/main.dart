import 'package:flutter/material.dart';

import 'screens/login_screen.dart';
import 'screens/dashboard_router.dart';
import 'services/api_service.dart';
import 'services/session_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StudyLinkApp());
}

class StudyLinkApp extends StatelessWidget {
  const StudyLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'StudyLink',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
      ),
      home: const SessionCheckScreen(),
    );
  }
}

class SessionCheckScreen extends StatefulWidget {
  const SessionCheckScreen({super.key});

  @override
  State<SessionCheckScreen> createState() => _SessionCheckScreenState();
}

class _SessionCheckScreenState extends State<SessionCheckScreen> {
  bool _loading = true;
  Widget? _dashboard;
  String? _error;

  @override
  void initState() {
    super.initState();
    checkSession();
  }

  Future<void> checkSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await SessionService.getToken();

      if (token == null) {
        return;
      }

      final response = await ApiService.get('me.php', token: token);

      if (response['success'] == true) {
        final user = Map<String, dynamic>.from(response['data']['user']);

        _dashboard = DashboardRouter.getDashboard(user);

        if (_dashboard == null) {
          await SessionService.clearSession();
        }
      } else {
        await SessionService.clearSession();
      }
    } catch (_) {
      _error = 'Unable to connect to the server.';
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F7FB),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.school_rounded, size: 85, color: Color(0xFF2563EB)),
              SizedBox(height: 15),
              Text(
                'StudyLink',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 25),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: checkSession,
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: () async {
                  await SessionService.clearSession();

                  if (!mounted) return;

                  setState(() {
                    _error = null;
                    _dashboard = null;
                  });
                },
                child: const Text('Return to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return _dashboard ?? const LoginScreen();
  }
}
