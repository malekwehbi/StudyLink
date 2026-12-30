<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond(false, 'Method not allowed.', [], 405);
}

$user = requireRole('student');

$db = getDB();

$stmt = $db->prepare("
    SELECT
        res.id AS reservation_id,
        res.status,
        a.slot_date,
        a.start_time,
        a.end_time,
        s.name AS subject_name,
        u.full_name AS tutor_name,
        r.name AS room_name,

        CASE
            WHEN TIMESTAMP(a.slot_date, a.end_time)
                > UTC_TIMESTAMP()
                AND res.status = 'confirmed'
            THEN 'upcoming'
            ELSE 'past'
        END AS reservation_type

    FROM reservations res

    INNER JOIN availability_slots a
        ON res.slot_id = a.id

    INNER JOIN subjects s
        ON a.subject_id = s.id

    INNER JOIN users u
        ON a.tutor_id = u.id

    INNER JOIN rooms r
        ON a.room_id = r.id

    WHERE res.student_id = ?

    ORDER BY a.slot_date DESC, a.start_time DESC
");

$stmt->execute([$user['id']]);

$upcoming = [];
$past = [];

foreach ($stmt->fetchAll() as $reservation) {
    if ($reservation['reservation_type'] === 'upcoming') {
        $upcoming[] = $reservation;
    } else {
        $past[] = $reservation;
    }
}

respond(true, 'Reservations loaded.', [
    'upcoming' => $upcoming,
    'past' => $past
]);