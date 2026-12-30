<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

$user = requireRole('tutor');
$db = getDB();
$tutorId = $user['id'];

if ($_SERVER['REQUEST_METHOD'] === 'GET') {

    $subjects = $db->query("
        SELECT id, name FROM subjects ORDER BY name
    ")->fetchAll();

    $rooms = $db->query("
        SELECT id, name, capacity FROM rooms ORDER BY name
    ")->fetchAll();

    $stmt = $db->prepare("
        SELECT a.*, s.name AS subject_name,
               r.name AS room_name
        FROM availability_slots a
        JOIN subjects s ON s.id = a.subject_id
        JOIN rooms r ON r.id = a.room_id
        WHERE a.tutor_id = ?
        AND a.status = 'available'
        ORDER BY a.slot_date, a.start_time
    ");

    $stmt->execute([$tutorId]);
    $slots = $stmt->fetchAll();

    $stmt = $db->prepare("
        SELECT res.id, u.full_name AS student_name,
               s.name AS subject_name,
               r.name AS room_name,
               a.slot_date, a.start_time, a.end_time
        FROM reservations res
        JOIN availability_slots a ON a.id = res.slot_id
        JOIN users u ON u.id = res.student_id
        JOIN subjects s ON s.id = a.subject_id
        JOIN rooms r ON r.id = a.room_id
        WHERE a.tutor_id = ?
        AND res.status = 'confirmed'
        ORDER BY a.slot_date, a.start_time
    ");

    $stmt->execute([$tutorId]);

    respond(true, 'Tutor data loaded.', [
        'subjects' => $subjects,
        'rooms' => $rooms,
        'slots' => $slots,
        'bookings' => $stmt->fetchAll()
    ]);
}

requirePost();

$input = getInput();

$action = $input['action'] ?? '';
$slotId = (int) ($input['slot_id'] ?? 0);

if (!in_array($action, ['create', 'update', 'delete'], true)) {
    respond(false, 'Invalid action.', [], 400);
}

$db->beginTransaction();

try {

    // Serialize scheduling changes.
    $db->query("
        SELECT id FROM rooms ORDER BY id FOR UPDATE
    ")->fetchAll();

    $stmt = $db->prepare("
        SELECT id FROM users WHERE id = ? FOR UPDATE
    ");
    $stmt->execute([$tutorId]);

    if ($action !== 'create') {

        $stmt = $db->prepare("
            SELECT id FROM availability_slots
            WHERE id = ? AND tutor_id = ?
            AND status = 'available'
            AND TIMESTAMP(slot_date, start_time) > UTC_TIMESTAMP()
            FOR UPDATE
        ");

        $stmt->execute([$slotId, $tutorId]);

        if (!$stmt->fetch()) {
            $db->rollBack();
            respond(false, 'Slot cannot be modified.', [], 404);
        }

        $stmt = $db->prepare("
            SELECT id FROM reservations
            WHERE slot_id = ?
            AND status = 'confirmed'
            FOR UPDATE
        ");

        $stmt->execute([$slotId]);

        if ($stmt->fetch()) {
            $db->rollBack();
            respond(false, 'This slot has reservations.', [], 409);
        }
    }

    if ($action === 'delete') {

        $stmt = $db->prepare("
            DELETE FROM availability_slots
            WHERE id = ? AND tutor_id = ?
            AND NOT EXISTS (
                SELECT 1 FROM reservations
                WHERE slot_id = ?
            )
        ");

        $stmt->execute([$slotId, $tutorId, $slotId]);

        if ($stmt->rowCount() === 0) {
            $db->rollBack();
            respond(false, 'Slot has reservation history.', [], 409);
        }

        $db->commit();

        respond(true, 'Slot deleted successfully.');
    }

    $subjectId = (int) ($input['subject_id'] ?? 0);
    $roomId = (int) ($input['room_id'] ?? 0);
    $date = (string) ($input['date'] ?? '');
    $start = (string) ($input['start_time'] ?? '');
    $end = (string) ($input['end_time'] ?? '');

    $parsedDate = DateTimeImmutable::createFromFormat(
        '!Y-m-d',
        $date,
        new DateTimeZone('UTC')
    );

    if (
        $subjectId <= 0 ||
        $roomId <= 0 ||
        !$parsedDate ||
        $parsedDate->format('Y-m-d') !== $date ||
        !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $start) ||
        !preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d$/', $end) ||
        $end <= $start
    ) {
        $db->rollBack();
        respond(false, 'Invalid slot details.', [], 400);
    }

    $startDateTime = new DateTimeImmutable(
        "$date $start",
        new DateTimeZone('UTC')
    );

    if ($startDateTime <= new DateTimeImmutable('now')) {
        $db->rollBack();
        respond(false, 'Select a future time.', [], 400);
    }

    $stmt = $db->prepare("
        SELECT id FROM subjects WHERE id = ?
    ");
    $stmt->execute([$subjectId]);
    $subjectExists = $stmt->fetch();

    $stmt = $db->prepare("
        SELECT id FROM rooms WHERE id = ?
    ");
    $stmt->execute([$roomId]);
    $roomExists = $stmt->fetch();

    if (!$subjectExists || !$roomExists) {
        $db->rollBack();
        respond(false, 'Invalid subject or room.', [], 400);
    }

    // Prevent overlapping tutor slots and room conflicts.
    $stmt = $db->prepare("
        SELECT id
        FROM availability_slots
        WHERE slot_date = ?
        AND status = 'available'
        AND id <> ?
        AND (tutor_id = ? OR room_id = ?)
        AND start_time < ?
        AND end_time > ?
        LIMIT 1
        FOR UPDATE
    ");

    $stmt->execute([
        $date,
        $slotId,
        $tutorId,
        $roomId,
        $end,
        $start
    ]);

    if ($stmt->fetch()) {
        $db->rollBack();

        respond(
            false,
            'Tutor or room scheduling conflict.',
            [],
            409
        );
    }
$stmt = $db->prepare("
    INSERT IGNORE INTO tutor_subjects
    (tutor_id, subject_id)
    VALUES (?, ?)
");

$stmt->execute([
    $tutorId,
    $subjectId
]);
    if ($action === 'create') {

        $stmt = $db->prepare("
            INSERT INTO availability_slots
            (
                tutor_id,
                subject_id,
                room_id,
                slot_date,
                start_time,
                end_time,
                status
            )
            VALUES (?, ?, ?, ?, ?, ?, 'available')
        ");

        $stmt->execute([
            $tutorId,
            $subjectId,
            $roomId,
            $date,
            $start,
            $end
        ]);

    } else {

        $stmt = $db->prepare("
            UPDATE availability_slots
            SET subject_id = ?,
                room_id = ?,
                slot_date = ?,
                start_time = ?,
                end_time = ?
            WHERE id = ? AND tutor_id = ?
        ");

        $stmt->execute([
            $subjectId,
            $roomId,
            $date,
            $start,
            $end,
            $slotId,
            $tutorId
        ]);
    }

    $db->commit();

    respond(true, 'Slot saved successfully.');

} catch (Throwable $error) {

    if ($db->inTransaction()) {
        $db->rollBack();
    }

    throw $error;
}