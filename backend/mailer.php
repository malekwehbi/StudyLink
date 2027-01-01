<?php

declare(strict_types=1);

function sendEmailJS(
    string $templateId,
    array $params
): bool {
    $serviceId = getenv('EMAILJS_SERVICE_ID');
    $publicKey = getenv('EMAILJS_PUBLIC_KEY');
    $privateKey = getenv('EMAILJS_PRIVATE_KEY');

    if (!$serviceId || !$templateId ||
        !$publicKey || !$privateKey) {
        throw new RuntimeException(
            'Email configuration missing.'
        );
    }

    $payload = [
        'service_id' => $serviceId,
        'template_id' => $templateId,
        'user_id' => $publicKey,
        'accessToken' => $privateKey,
        'template_params' => $params
    ];

    $ch = curl_init(
        'https://api.emailjs.com/api/v1.0/email/send'
    );

    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 20,
        CURLOPT_HTTPHEADER => [
            'Content-Type: application/json'
        ],
        CURLOPT_POSTFIELDS => json_encode($payload)
    ]);

    $result = curl_exec($ch);
    $status = curl_getinfo($ch, CURLINFO_HTTP_CODE);

    if ($result === false) {
        error_log('EmailJS connection failed.');
    } elseif ($status < 200 || $status >= 300) {
        error_log('EmailJS HTTP status: ' . $status);
    }

    curl_close($ch);

    return $result !== false
        && $status >= 200
        && $status < 300;
}

function sendVerificationEmail(
    string $email,
    string $code
): bool {
    return sendEmailJS(
        (string) getenv('EMAILJS_TEMPLATE_ID'),
        [
            'email' => $email,
            'passcode' => $code
        ]
    );
}

function sendReminderEmail(
    string $email,
    string $name,
    string $message,
    string $date,
    string $time
): bool {
    return sendEmailJS(
        (string) getenv('EMAILJS_REMINDER_TEMPLATE_ID'),
        [
            'email' => $email,
            'name' => $name,
            'message' => $message,
            'date' => $date,
            'time' => $time
        ]
    );
}