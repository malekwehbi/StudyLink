import 'package:flutter/material.dart';

import 'student_dashboard.dart';
import 'tutor_dashboard.dart';
import 'admin_dashboard.dart';

class DashboardRouter {
  static Widget? getDashboard(Map<String, dynamic> user) {
    final name = user['full_name']?.toString() ?? '';
    final role = user['role']?.toString();

    switch (role) {
      case 'student':
        return StudentDashboard(studentName: name);

      case 'tutor':
        return TutorDashboard(tutorName: name);

      case 'admin':
        return AdminDashboard(adminName: name);

      default:
        return null;
    }
  }
}
