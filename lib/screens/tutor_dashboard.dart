import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/session_service.dart';
import 'login_screen.dart';

class TutorDashboard extends StatefulWidget {
  final String tutorName;

  const TutorDashboard({super.key, required this.tutorName});

  @override
  State<TutorDashboard> createState() => _TutorDashboardState();
}

class _TutorDashboardState extends State<TutorDashboard> {
  static const blue = Color(0xFF2563EB);

  int _index = 0;
  bool _loading = false;

  List<dynamic> _subjects = [];
  List<dynamic> _rooms = [];
  List<dynamic> _slots = [];
  List<dynamic> _bookings = [];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String> token() async {
    final value = await SessionService.getToken();

    if (value == null) {
      throw Exception('Session expired');
    }

    return value;
  }

  Future<void> loadData() async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final result = await ApiService.get('tutor.php', token: await token());

      if (!mounted) return;

      if (result['success'] == true) {
        final data = result['data'];

        setState(() {
          _subjects = data['subjects'];
          _rooms = data['rooms'];
          _slots = data['slots'];
          _bookings = data['bookings'];
        });
      } else {
        message(result['message'].toString());
      }
    } catch (_) {
      message('Unable to load tutor data.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  DateTime? slotTime(dynamic slot, String key) {
    return DateTime.tryParse('${slot['slot_date']}T${slot[key]}Z')?.toLocal();
  }

  String displayTime(dynamic slot, String key) {
    final date = slotTime(slot, key);

    if (date == null) return slot[key].toString();

    return '${formatDate(date)} '
        '${TimeOfDay.fromDateTime(date).format(context)}';
  }

  Future<void> saveSlot(Map<String, dynamic> data) async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      final result = await ApiService.post(
        'tutor.php',
        data,
        token: await token(),
      );

      message(result['message'].toString());
    } catch (_) {
      message('Unable to save changes.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }

    if (mounted) await loadData();
  }

  Future<void> openSlotForm([dynamic slot]) async {
    if (_subjects.isEmpty || _rooms.isEmpty) {
      message('Subjects or rooms are unavailable.');
      return;
    }

    int? subjectId = slot == null
        ? null
        : int.parse(slot['subject_id'].toString());

    int? roomId = slot == null ? null : int.parse(slot['room_id'].toString());

    DateTime? date;
    TimeOfDay? start;
    TimeOfDay? end;

    if (slot != null) {
      final startDate = slotTime(slot, 'start_time');
      final endDate = slotTime(slot, 'end_time');

      if (startDate != null && endDate != null) {
        date = DateUtils.dateOnly(startDate);
        start = TimeOfDay.fromDateTime(startDate);
        end = TimeOfDay.fromDateTime(endDate);
      }
    }

    String? error;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, update) {
            return AlertDialog(
              title: Text(slot == null ? 'Add Slot' : 'Edit Slot'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: subjectId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        items: _subjects.map((item) {
                          return DropdownMenuItem<int>(
                            value: int.parse(item['id'].toString()),
                            child: Text(item['name'].toString()),
                          );
                        }).toList(),
                        onChanged: (value) {
                          update(() => subjectId = value);
                        },
                      ),

                      const SizedBox(height: 15),

                      DropdownButtonFormField<int>(
                        initialValue: roomId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Room'),
                        items: _rooms.map((item) {
                          return DropdownMenuItem<int>(
                            value: int.parse(item['id'].toString()),
                            child: Text(
                              '${item['name']} '
                              '(${item['capacity']} seats)',
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          update(() => roomId = value);
                        },
                      ),

                      const SizedBox(height: 15),

                      ListTile(
                        leading: const Icon(Icons.calendar_month),
                        title: Text(
                          date == null ? 'Select Date' : formatDate(date!),
                        ),
                        onTap: () async {
                          final now = DateUtils.dateOnly(DateTime.now());

                          final selected = await showDatePicker(
                            context: context,
                            initialDate: date != null && !date!.isBefore(now)
                                ? date!
                                : now,
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 365)),
                          );

                          if (selected != null && context.mounted) {
                            update(() => date = selected);
                          }
                        },
                      ),

                      ListTile(
                        leading: const Icon(Icons.access_time),
                        title: Text(start?.format(context) ?? 'Start Time'),
                        onTap: () async {
                          final selected = await showTimePicker(
                            context: context,
                            initialTime: start ?? TimeOfDay.now(),
                          );

                          if (selected != null && context.mounted) {
                            update(() => start = selected);
                          }
                        },
                      ),

                      ListTile(
                        leading: const Icon(Icons.access_time),
                        title: Text(end?.format(context) ?? 'End Time'),
                        onTap: () async {
                          final selected = await showTimePicker(
                            context: context,
                            initialTime: end ?? TimeOfDay.now(),
                          );

                          if (selected != null && context.mounted) {
                            update(() => end = selected);
                          }
                        },
                      ),

                      if (error != null)
                        Text(error!, style: const TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (subjectId == null ||
                        roomId == null ||
                        date == null ||
                        start == null ||
                        end == null) {
                      update(() {
                        error = 'Complete all fields.';
                      });
                      return;
                    }

                    final startDate = DateTime(
                      date!.year,
                      date!.month,
                      date!.day,
                      start!.hour,
                      start!.minute,
                    ).toUtc();

                    final endDate = DateTime(
                      date!.year,
                      date!.month,
                      date!.day,
                      end!.hour,
                      end!.minute,
                    ).toUtc();

                    if (!endDate.isAfter(startDate) ||
                        startDate.isBefore(DateTime.now().toUtc())) {
                      update(() {
                        error = 'Select a valid future time.';
                      });
                      return;
                    }

                    if (formatDate(startDate) != formatDate(endDate)) {
                      update(() {
                        error = 'Select times within one UTC date.';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'action': slot == null ? 'create' : 'update',
                      'slot_id': slot == null ? 0 : slot['id'],
                      'subject_id': subjectId,
                      'room_id': roomId,
                      'date': formatDate(startDate),
                      'start_time': formatTime(startDate),
                      'end_time': formatTime(endDate),
                    });
                  },
                  child: const Text('Save Slot'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null && mounted) {
      await saveSlot(result);
    }
  }

  Future<void> deleteSlot(dynamic slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Slot'),
        content: const Text('Are you sure you want to delete this slot?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await saveSlot({'action': 'delete', 'slot_id': slot['id']});
    }
  }

  Future<void> logout() async {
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
      message('Logout failed.');
    }
  }

  Widget slotCard(dynamic slot) {
    final start = slotTime(slot, 'start_time');
    final canEdit = start != null && start.isAfter(DateTime.now());

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              slot['subject_name'].toString(),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Text('Room: ${slot['room_name']}'),
            Text('Start: ${displayTime(slot, 'start_time')}'),
            Text('End: ${displayTime(slot, 'end_time')}'),

            const SizedBox(height: 12),

            if (canEdit)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => openSlotForm(slot),
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: () => deleteSlot(slot),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget availabilityPage() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Hello, ${widget.tutorName}!',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 8),

        const Text(
          'Manage your tutoring availability.',
          style: TextStyle(color: Colors.grey),
        ),

        const SizedBox(height: 25),

        ElevatedButton.icon(
          onPressed: () => openSlotForm(),
          icon: const Icon(Icons.add),
          label: const Text('Add Availability Slot'),
          style: ElevatedButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 55),
          ),
        ),

        const SizedBox(height: 25),

        const Text(
          'My Availability',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 15),

        if (_slots.isEmpty)
          const Center(child: Text('No availability slots found.'))
        else
          ..._slots.map(slotCard),
      ],
    );
  }

  Widget bookingsPage() {
    if (_bookings.isEmpty) {
      return const Center(child: Text('No booked sessions found.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _bookings.length,
      itemBuilder: (context, index) {
        final item = _bookings[index];

        return Card(
          color: Colors.white,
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
                Text('Room: ${item['room_name']}'),
                Text('Start: ${displayTime(item, 'start_time')}'),
                Text('End: ${displayTime(item, 'end_time')}'),

                const SizedBox(height: 8),

                const Text('Confirmed', style: TextStyle(color: Colors.green)),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),

      appBar: AppBar(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        title: Text(_index == 0 ? 'Tutor Panel' : 'Booked Sessions'),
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

      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: _index == 0 ? availabilityPage() : bookingsPage(),
              ),
            ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) {
          setState(() => _index = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'Availability',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Booked Sessions',
          ),
        ],
      ),
    );
  }
}
