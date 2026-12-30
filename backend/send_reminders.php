<?php

declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit('Forbidden');
}

require_once __DIR__ . '/helpers.php';

$db = getDB();

$stmt = $db->query("
    SELECT
        n.id,
        n.title,
        n.message,
        u.email,
        u.full_name,
        a.slot_date,
        a.start_time
    FROM notifications n
    JOIN users u ON u.id = n.user_id
    JOIN reservations res
        ON res.id = n.reservation_id
    JOIN availability_slots a
        ON a.id = res.slot_id
    WHERE n.sent_at IS NULL
    AND n.scheduled_at <= UTC_TIMESTAMP()
    AND res.status = 'confirmed'
    AND a.status = 'available'
    AND TIMESTAMP(a.slot_date, a.start_time)
        > UTC_TIMESTAMP()
    ORDER BY n.scheduled_at
");

$notifications = $stmt->fetchAll();

foreach ($notifications as $item) {

    $subject = 'StudyLink - ' . $item['title'];

    $message =
        "Hello " . $item['full_name'] . ",\n\n" .
        $item['message'] . "\n\n" .
        "Date: " . $item['slot_date'] . "\n" .
        "Time (UTC): " . $item['start_time'] . "\n\n" .
        "StudyLink Team";

    $sent = mail(
        $item['email'],
        $subject,
        $message
    );

    if ($sent) {
        $update = $db->prepare("
            UPDATE notifications
            SET sent_at = UTC_TIMESTAMP()
            WHERE id = ?
            AND sent_at IS NULL
        ");

        $update->execute([$item['id']]);

        echo "Reminder accepted for sending.\n";
    } else {
        echo "Reminder failed.\n";
    }
}

echo "Reminder check completed.\n";