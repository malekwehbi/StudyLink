<?php

declare(strict_types=1);

// Protect HTTP requests using a secret key.
if (PHP_SAPI !== 'cli') {
    $secret = getenv('CRON_SECRET');
    $provided = $_SERVER['HTTP_X_CRON_SECRET'] ?? '';

    if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
        http_response_code(405);
        exit('Method not allowed');
    }

    if (!$secret || !hash_equals($secret, $provided)) {
        http_response_code(403);
        exit('Forbidden');
    }

    header('Content-Type: text/plain; charset=UTF-8');
}

require_once __DIR__ . '/helpers.php';
require_once __DIR__ . '/mailer.php';

$db = getDB();

// Prevent simultaneous reminder jobs.
$lock = $db->query(
    "SELECT GET_LOCK('studylink_reminders', 0)"
)->fetchColumn();

if ((int) $lock !== 1) {
    exit('Reminder job already running.');
}

try {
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
        LIMIT 5
    ");

    $notifications = $stmt->fetchAll();
    $failed = false;

    foreach ($notifications as $item) {
        try {
            $sent = sendReminderEmail(
                $item['email'],
                $item['full_name'],
                $item['message'],
                $item['slot_date'],
                $item['start_time']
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
                $failed = true;
                echo "Reminder failed.\n";
            }

            sleep(1);

        } catch (Throwable $e) {
            $failed = true;
            error_log('Reminder processing failed.');
            echo "Reminder processing failed.\n";
        }
    }

    if ($failed) {
        http_response_code(502);
    }

    echo "Reminder check completed.\n";

} finally {
    $db->query(
        "SELECT RELEASE_LOCK('studylink_reminders')"
    );
}