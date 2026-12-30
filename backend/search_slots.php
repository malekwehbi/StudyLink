<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requirePost();

$user = requireRole('student');

$input = getInput();

$subjectId = (int) ($input['subject_id'] ?? 0);
$date = (string) ($input['date'] ?? '');
$startTime = (string) ($input['start_time'] ?? '');
$endTime = (string) ($input['end_time'] ?? '');

$parsedDate = DateTimeImmutable::createFromFormat('!Y-m-d', $date);

if (
    $subjectId <= 0 ||
    !$parsedDate ||
    $parsedDate->format('Y-m-d') !== $date ||
    !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $startTime) ||
    !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $endTime) ||
    $endTime <= $startTime
) {
    respond(false, 'Invalid search filters.', [], 400);
}

$db = getDB();

$stmt = $db->prepare("
    SELECT
        a.id,
        a.slot_date,
        a.start_time,
        a.end_time,
        u.full_name AS tutor_name,
        s.name AS subject_name,
        r.name AS room_name,
        r.capacity,

        r.capacity - (
            SELECT COUNT(*)
            FROM reservations res
            WHERE res.slot_id = a.id
            AND res.status = 'confirmed'
        ) AS remaining_capacity

    FROM availability_slots a

    INNER JOIN users u
        ON a.tutor_id = u.id

    INNER JOIN subjects s
        ON a.subject_id = s.id

    INNER JOIN rooms r
        ON a.room_id = r.id

    WHERE a.subject_id = ?
    AND a.slot_date = ?
    AND a.start_time >= ?
    AND a.end_time <= ?
    AND a.status = 'available'
    AND TIMESTAMP(a.slot_date, a.start_time) > UTC_TIMESTAMP()

    AND NOT EXISTS (
        SELECT 1
        FROM reservations res
        INNER JOIN availability_slots booked
            ON res.slot_id = booked.id
        WHERE res.student_id = ?
        AND res.status = 'confirmed'
        AND booked.slot_date = a.slot_date
        AND booked.start_time < a.end_time
        AND booked.end_time > a.start_time
    )

    AND NOT EXISTS (
        SELECT 1
        FROM availability_slots other
        WHERE other.room_id = a.room_id
        AND other.id <> a.id
        AND other.slot_date = a.slot_date
        AND other.status = 'available'
        AND other.start_time < a.end_time
        AND other.end_time > a.start_time
    )

    HAVING remaining_capacity > 0

    ORDER BY a.start_time
");

$stmt->execute([
    $subjectId,
    $date,
    $startTime,
    $endTime,
    $user['id']
]);

respond(true, 'Available slots loaded.', [
    'slots' => $stmt->fetchAll()
]);