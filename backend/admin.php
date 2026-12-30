<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requireRole('admin');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond(false, 'Method not allowed.', [], 405);
}

$db = getDB();

// All registered tutors.
$tutors = $db->query("
    SELECT id, full_name, email
    FROM users
    WHERE role = 'tutor'
    ORDER BY full_name
")->fetchAll();

// Tutor availability.
$slots = $db->query("
    SELECT
        a.id,
        a.tutor_id,
        u.full_name AS tutor_name,
        s.name AS subject_name,
        r.name AS room_name,
        a.slot_date,
        a.start_time,
        a.end_time,
        a.status
    FROM availability_slots a
    JOIN users u ON u.id = a.tutor_id
    JOIN subjects s ON s.id = a.subject_id
    JOIN rooms r ON r.id = a.room_id
    WHERE a.status = 'available'
    ORDER BY a.slot_date, a.start_time
")->fetchAll();

// Reservation history.
$reservations = $db->query("
    SELECT
        res.id,
        student.full_name AS student_name,
        tutor.full_name AS tutor_name,
        s.name AS subject_name,
        r.name AS room_name,
        a.slot_date,
        a.start_time,
        a.end_time,
        res.status
    FROM reservations res
    JOIN availability_slots a ON a.id = res.slot_id
    JOIN users student ON student.id = res.student_id
    JOIN users tutor ON tutor.id = a.tutor_id
    JOIN subjects s ON s.id = a.subject_id
    JOIN rooms r ON r.id = a.room_id
    ORDER BY a.slot_date DESC, a.start_time DESC
")->fetchAll();

// Top helpers based on finished confirmed reservations.
$topHelpers = $db->query("
    SELECT
        u.id,
        u.full_name AS tutor_name,
        COUNT(res.id) AS total_helped
    FROM users u
    LEFT JOIN availability_slots a
        ON a.tutor_id = u.id
    LEFT JOIN reservations res
        ON res.slot_id = a.id
        AND res.status = 'confirmed'
        AND TIMESTAMP(a.slot_date, a.end_time)
            <= UTC_TIMESTAMP()
    WHERE u.role = 'tutor'
    GROUP BY u.id, u.full_name
    ORDER BY total_helped DESC, u.full_name
")->fetchAll();

respond(true, 'Admin data loaded.', [
    'tutors' => $tutors,
    'slots' => $slots,
    'reservations' => $reservations,
    'top_helpers' => $topHelpers
]);