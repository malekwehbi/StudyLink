import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/session_service.dart';
import 'login_screen.dart';

class StudentDashboard extends StatefulWidget {
  final String studentName;

  const StudentDashboard({super.key, required this.studentName});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  static const blue = Color(0xFF2563EB);

  int _index = 0;
  int? _subjectId;

  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;

  bool _loading = false;

  List<dynamic> _subjects = [];
  List<dynamic> _slots = [];
  List<dynamic> _upcoming = [];
  List<dynamic> _past = [];

  @override
  void initState() {
    super.initState();
    loadSubjects();
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String> token() async {
    final value = await SessionService.getToken();

    if (value == null) {
      throw Exception('Session expired. Please sign in again.');
    }

    return value;
  }

  Future<void> loadSubjects() async {
    try {
      final result = await ApiService.get('subjects.php', token: await token());

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _subjects = result['data']['subjects'];
        });
      } else {
        message(result['message'].toString());
      }
    } catch (_) {
      message('Unable to load subjects.');
    }
  }

  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  DateTime selectedDateTime(TimeOfDay time) {
    return DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      time.hour,
      time.minute,
    );
  }

  String formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  String displayTime(dynamic slot, String key) {
    final date = DateTime.tryParse('${slot['slot_date']}T${slot[key]}Z');

    if (date == null) return slot[key].toString();

    final local = date.toLocal();

    return '${formatDate(local)} '
        '${TimeOfDay.fromDateTime(local).format(context)}';
  }

  Future<void> pickDate() async {
    final now = DateTime.now();

    final result = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateUtils.dateOnly(now),
      lastDate: now.add(const Duration(days: 365)),
    );

    if (result != null && mounted) {
      setState(() => _date = result);
    }
  }

  Future<void> pickTime(bool start) async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (result != null && mounted) {
      setState(() {
        if (start) {
          _start = result;
        } else {
          _end = result;
        }
      });
    }
  }

  Future<void> searchSlots() async {
    if (_loading) return;

    if (_subjectId == null || _date == null || _start == null || _end == null) {
      message('Please complete all search fields.');
      return;
    }

    final start = selectedDateTime(_start!).toUtc();
    final end = selectedDateTime(_end!).toUtc();

    if (!end.isAfter(start)) {
      message('End time must be after start time.');
      return;
    }

    if (formatDate(start) != formatDate(end)) {
      message('Please select a time window within one UTC date.');
      return;
    }

    setState(() {
      _loading = true;
      _slots = [];
    });

    try {
      final result = await ApiService.post('search_slots.php', {
        'subject_id': _subjectId,
        'date': formatDate(start),
        'start_time': formatTime(start),
        'end_time': formatTime(end),
      }, token: await token());

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _slots = result['data']['slots'];
        });

        if (_slots.isEmpty) {
          message('No matching slots found.');
        }
      } else {
        message(result['message'].toString());
      }
    } catch (_) {
      message('Unable to connect to the server.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> reserveSlot(dynamic slot) async {
    if (_loading) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Reservation'),
        content: Text(
          'Subject: ${slot['subject_name']}\n'
          'Tutor: ${slot['tutor_name']}\n'
          'Room: ${slot['room_name']}\n'
          'Start: ${displayTime(slot, 'start_time')}\n'
          'End: ${displayTime(slot, 'end_time')}\n'
          'Remaining seats: ${slot['remaining_capacity']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _loading = true);

    bool reserved = false;

    try {
      final result = await ApiService.post('reserve_slot.php', {
        'slot_id': slot['id'],
      }, token: await token());

      if (!mounted) return;

      message(result['message'].toString());

      reserved = result['success'] == true;
    } catch (_) {
      message('Unable to complete reservation.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }

    if (reserved && mounted) {
      await searchSlots();
    }
  }

  Future<void> loadReservations() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final result = await ApiService.get(
        'my_reservations.php',
        token: await token(),
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _upcoming = result['data']['upcoming'];
          _past = result['data']['past'];
        });
      } else {
        message(result['message'].toString());
      }
    } catch (_) {
      message('Unable to load reservations.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> logout() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final savedToken = await SessionService.getToken();

      if (savedToken != null) {
        final result = await ApiService.post(
          'logout.php',
          {},
          token: savedToken,
        );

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
      message('Logout failed. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget selectField(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback action,
  ) {
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        leading: Icon(icon, color: blue),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: _loading ? null : action,
      ),
    );
  }

  Widget slotCard(dynamic slot) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              slot['subject_name'].toString(),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text('Tutor: ${slot['tutor_name']}'),
            Text('Room: ${slot['room_name']}'),
            Text('Start: ${displayTime(slot, 'start_time')}'),
            Text('End: ${displayTime(slot, 'end_time')}'),
            const SizedBox(height: 8),
            Text(
              'Remaining seats: ${slot['remaining_capacity']}',
              style: const TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loading ? null : () => reserveSlot(slot),
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Reserve Slot'),
            ),
          ],
        ),
      ),
    );
  }

  Widget searchPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Hello, ${widget.studentName}!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Find a peer tutor and reserve a study session.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 25),
              const Text(
                'Find a Study Session',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<int>(
                initialValue: _subjectId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Subject',
                  prefixIcon: const Icon(Icons.menu_book),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                items: _subjects.map((subject) {
                  return DropdownMenuItem<int>(
                    value: int.parse(subject['id'].toString()),
                    child: Text(subject['name'].toString()),
                  );
                }).toList(),
                onChanged: _loading
                    ? null
                    : (value) {
                        setState(() => _subjectId = value);
                      },
              ),

              if (_subjects.isEmpty)
                TextButton(
                  onPressed: loadSubjects,
                  child: const Text('Reload Subjects'),
                ),

              const SizedBox(height: 12),

              selectField(
                'Preferred Date',
                _date == null ? 'Select date' : formatDate(_date!),
                Icons.calendar_month,
                pickDate,
              ),

              selectField(
                'Start Time',
                _start?.format(context) ?? 'Select time',
                Icons.access_time,
                () => pickTime(true),
              ),

              selectField(
                'End Time',
                _end?.format(context) ?? 'Select time',
                Icons.access_time,
                () => pickTime(false),
              ),

              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: _loading ? null : searchSlots,
                icon: const Icon(Icons.search),
                label: const Text('Search Available Slots'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 55),
                ),
              ),

              const SizedBox(height: 25),

              const Text(
                'Available Slots',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 15),

              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_slots.isEmpty)
                const Center(child: Text('No slots to display.'))
              else
                ..._slots.map(slotCard),
            ],
          ),
        ),
      ),
    );
  }

  Widget reservationList(List<dynamic> reservations) {
    if (reservations.isEmpty) {
      return const Center(child: Text('No reservations found.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: reservations.length,
      itemBuilder: (context, index) {
        final item = reservations[index];

        return Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(Icons.event_available, color: blue),
            title: Text(item['subject_name'].toString()),
            subtitle: Text(
              'Tutor: ${item['tutor_name']}\n'
              'Room: ${item['room_name']}\n'
              'Start: ${displayTime(item, 'start_time')}\n'
              'End: ${displayTime(item, 'end_time')}\n'
              'Status: ${item['status']}',
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  Widget reservationsPage() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Past'),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [
                      reservationList(_upcoming),
                      reservationList(_past),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: Text(_index == 0 ? 'StudyLink' : 'My Reservations'),
        actions: [
          if (_index == 1)
            IconButton(
              onPressed: _loading ? null : loadReservations,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            onPressed: _loading ? null : logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _index == 0 ? searchPage() : reservationsPage(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) {
          if (_loading) return;

          setState(() => _index = index);

          if (index == 1) {
            loadReservations();
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'Find Slots'),
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'My Reservations',
          ),
        ],
      ),
    );
  }
}
