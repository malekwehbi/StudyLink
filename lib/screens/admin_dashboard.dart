import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/session_service.dart';
import 'login_screen.dart';

class AdminDashboard extends StatefulWidget {
  final String adminName;

  const AdminDashboard({super.key, required this.adminName});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  static const blue = Color(0xFF2563EB);

  int _index = 0;
  bool _loading = false;
  String? _error;

  List<dynamic> _tutors = [];
  List<dynamic> _slots = [];
  List<dynamic> _reservations = [];
  List<dynamic> _topHelpers = [];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> loadData() async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await SessionService.getToken();

      if (token == null) {
        throw Exception('Session expired.');
      }

      final result = await ApiService.get('admin.php', token: token);

      if (!mounted) return;

      if (result['success'] == true) {
        final data = result['data'];

        setState(() {
          _tutors = data['tutors'];
          _slots = data['slots'];
          _reservations = data['reservations'];
          _topHelpers = data['top_helpers'];
        });
      } else {
        setState(() {
          _error = result['message'].toString();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load admin data.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String displayTime(dynamic item, String key) {
    final date = DateTime.tryParse('${item['slot_date']}T${item[key]}Z');

    if (date == null) {
      return '${item['slot_date']} ${item[key]}';
    }

    final local = date.toLocal();

    return '${local.day}/${local.month}/${local.year} '
        '${TimeOfDay.fromDateTime(local).format(context)}';
  }

  Future<void> logout() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final token = await SessionService.getToken();

      if (token != null) {
        final result = await ApiService.post('logout.php', {}, token: token);

        if (result['success'] != true) {
          message(result['message'].toString());
          return;
        }
      }

      await SessionService.clearSession();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (_) {
      message('Logout failed.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget heading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(subtitle, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 24),
      ],
    );
  }

  // Tutor directory.
  Widget tutorsPage() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        heading(
          'Hello, ${widget.adminName}!',
          'Peer tutor directory and availability.',
        ),

        Text(
          'Registered Tutors (${_tutors.length})',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 16),

        if (_tutors.isEmpty) const Center(child: Text('No tutors registered.')),

        ..._tutors.map((tutor) {
          final tutorSlots = _slots
              .where(
                (slot) => slot['tutor_id'].toString() == tutor['id'].toString(),
              )
              .toList();

          return Card(
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE0EAFF),
                child: Icon(Icons.person, color: blue),
              ),
              title: Text(
                tutor['full_name'].toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${tutor['email']}\n'
                '${tutorSlots.length} availability slots',
              ),
              children: [
                if (tutorSlots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No availability declared.'),
                  ),

                ...tutorSlots.map((slot) {
                  return ListTile(
                    leading: const Icon(Icons.calendar_month, color: blue),
                    title: Text(slot['subject_name'].toString()),
                    subtitle: Text(
                      'Room: ${slot['room_name']}\n'
                      'Start: ${displayTime(slot, 'start_time')}\n'
                      'End: ${displayTime(slot, 'end_time')}',
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  // Reservation history.
  Widget reservationsPage() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        heading(
          'Reservation History',
          'View active and previous reservations.',
        ),

        if (_reservations.isEmpty)
          const Center(child: Text('No reservations found.')),

        ..._reservations.map((item) {
          final end = DateTime.tryParse(
            '${item['slot_date']}T${item['end_time']}Z',
          );

          final confirmed = item['status'] == 'confirmed';

          final completed =
              confirmed && end != null && !end.isAfter(DateTime.now());

          final status = completed
              ? 'Completed'
              : confirmed
              ? 'Confirmed'
              : item['status'].toString();

          return Card(
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['subject_name'].toString(),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text('Student: ${item['student_name']}'),
                  Text('Tutor: ${item['tutor_name']}'),
                  Text('Room: ${item['room_name']}'),
                  Text('Start: ${displayTime(item, 'start_time')}'),
                  Text('End: ${displayTime(item, 'end_time')}'),

                  const SizedBox(height: 10),

                  Text(
                    status,
                    style: TextStyle(
                      color: confirmed ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // Top helpers chart.
  Widget chartsPage() {
    int maxValue = 0;

    for (final item in _topHelpers) {
      final count = int.tryParse(item['total_helped'].toString()) ?? 0;

      if (count > maxValue) {
        maxValue = count;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        heading('Top Helpers', 'Tutors ranked by completed reservations.'),

        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Completed Reservations',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 25),

                if (_topHelpers.isEmpty)
                  const Center(child: Text('No data available.')),

                ..._topHelpers.map((item) {
                  final count =
                      int.tryParse(item['total_helped'].toString()) ?? 0;

                  final fraction = maxValue == 0 ? 0.0 : count / maxValue;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item['tutor_name'].toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text('$count'),
                          ],
                        ),

                        const SizedBox(height: 8),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            return Container(
                              height: 24,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5E7EB),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Container(
                                height: 24,
                                width: constraints.maxWidth * fraction,
                                decoration: BoxDecoration(
                                  color: blue,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget currentPage() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: loadData, child: const Text('Retry')),
          ],
        ),
      );
    }

    switch (_index) {
      case 1:
        return reservationsPage();
      case 2:
        return chartsPage();
      default:
        return tutorsPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Admin Panel', 'Reservations', 'Top Helpers'];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: Text(titles[_index]),
        actions: [
          IconButton(
            onPressed: _loading ? null : loadData,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: _loading ? null : logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 750),
          child: currentPage(),
        ),
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) {
          setState(() => _index = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Tutors',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'Reservations',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart),
            label: 'Top Helpers',
          ),
        ],
      ),
    );
  }
}
