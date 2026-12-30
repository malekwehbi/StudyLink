<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requirePost();

$user = requireRole('student');

$input = getInput();

$slotId = (int) ($input['slot_id'] ?? 0);

if ($slotId <= 0) {
    respond(false, 'Invalid slot.', [], 400);
}

$db = getDB();

$db->beginTransaction();

try {
    // Lock student to prevent simultaneous bookings.
    $stmt = $db->prepare("
        SELECT id FROM users
        WHERE id = ?
        FOR UPDATE
    ");

    $stmt->execute([$user['id']]);

    // Lock selected slot.
    $stmt = $db->prepare("
        SELECT *
        FROM availability_slots
        WHERE id = ?
        AND status = 'available'
        AND TIMESTAMP(slot_date, start_time) > UTC_TIMESTAMP()
        FOR UPDATE
    ");

    $stmt->execute([$slotId]);

    $slot = $stmt->fetch();

    if (!$slot) {
        $db->rollBack();

        respond(false, 'Slot is unavailable.', [], 404);
    }

    // Lock room.
    $stmt = $db->prepare("
        SELECT capacity
        FROM rooms
        WHERE id = ?
        FOR UPDATE
    ");

    $stmt->execute([$slot['room_id']]);

    $room = $stmt->fetch();

    // Check room conflicts.
    $stmt = $db->prepare("
        SELECT id
        FROM availability_slots
        WHERE room_id = ?
        AND id <> ?
        AND slot_date = ?
        AND status = 'available'
        AND start_time < ?
        AND end_time > ?
        LIMIT 1
        FOR UPDATE
    ");

    $stmt->execute([
        $slot['room_id'],
        $slotId,
        $slot['slot_date'],
        $slot['end_time'],
        $slot['start_time']
    ]);

    if ($stmt->fetch()) {
        $db->rollBack();

        respond(false, 'Room scheduling conflict.', [], 409);
    }

    // Check student conflicts.
    $stmt = $db->prepare("
        SELECT res.id
        FROM reservations res
        INNER JOIN availability_slots a
            ON res.slot_id = a.id
        WHERE res.student_id = ?
        AND res.status = 'confirmed'
        AND a.slot_date = ?
        AND a.start_time < ?
        AND a.end_time > ?
        LIMIT 1
        FOR UPDATE
    ");

    $stmt->execute([
        $user['id'],
        $slot['slot_date'],
        $slot['end_time'],
        $slot['start_time']
    ]);

    if ($stmt->fetch()) {
        $db->rollBack();

        respond(
            false,
            'You already have a conflicting reservation.',
            [],
            409
        );
    }

    // Check remaining capacity.
    $stmt = $db->prepare("
        SELECT id
        FROM reservations
        WHERE slot_id = ?
        AND status = 'confirmed'
        FOR UPDATE
    ");

    $stmt->execute([$slotId]);

    $booked = count($stmt->fetchAll());

    if ($booked >= (int) $room['capacity']) {
        $db->rollBack();

        respond(false, 'Room capacity is full.', [], 409);
    }

    // Create reservation.
    $stmt = $db->prepare("
        INSERT INTO reservations
        (student_id, slot_id, status)
        VALUES (?, ?, 'confirmed')
    ");

    $stmt->execute([
        $user['id'],
        $slotId
    ]);

    $reservationId = $db->lastInsertId();

    // Schedule reminders one hour before the session.
    $sessionStart = new DateTimeImmutable(
        $slot['slot_date'] . ' ' . $slot['start_time'],
        new DateTimeZone('UTC')
    );

    $reminderTime = $sessionStart
        ->modify('-1 hour')
        ->format('Y-m-d H:i:s');

    $stmt = $db->prepare("
        INSERT INTO notifications
        (
            user_id,
            reservation_id,
            title,
            message,
            scheduled_at
        )
        VALUES (?, ?, ?, ?, ?)
    ");

    // Student reminder.
    $stmt->execute([
        $user['id'],
        $reservationId,
        'Study Session Reminder',
        'Your reserved study session starts soon.',
        $reminderTime
    ]);

    // Tutor reminder.
    $stmt->execute([
        $slot['tutor_id'],
        $reservationId,
        'Tutoring Session Reminder',
        'Your booked tutoring session starts soon.',
        $reminderTime
    ]);

    $db->commit();

    respond(true, 'Reservation successful.', [
        'reservation_id' => $reservationId
    ], 201);

} catch (Throwable $error) {
    if ($db->inTransaction()) {
        $db->rollBack();
    }

    if (
        $error instanceof PDOException &&
        ($error->errorInfo[1] ?? null) === 1062
    ) {
        respond(false, 'Reservation already exists.', [], 409);
    }

    throw $error;
}