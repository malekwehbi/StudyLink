<?php

declare(strict_types=1);

function sendVerificationEmail(
    string $email,
    string $code
): bool {
    $apiKey = getenv('BREVO_API_KEY');
    $senderEmail = getenv('MAIL_FROM');

    if (!$apiKey || !$senderEmail) {
        throw new RuntimeException(
            'Email configuration missing.'
        );
    }

    $payload = [
        'sender' => [
            'name' => 'StudyLink',
            'email' => $senderEmail
        ],
        'to' => [
            ['email' => $email]
        ],
        'subject' => 'StudyLink Verification Code',
        'htmlContent' => "
            <h2>Welcome to StudyLink!</h2>
            <p>Your verification code is:</p>
            <h1 style='color:#2563EB;'>$code</h1>
            <p>This code expires in 10 minutes.</p>
            <p>Do not share this code with anyone.</p>
        "
    ];

    $ch = curl_init(
        'https://api.brevo.com/v3/smtp/email'
    );

    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 20,
        CURLOPT_HTTPHEADER => [
            'accept: application/json',
            'content-type: application/json',
            'api-key: ' . $apiKey
        ],
        CURLOPT_POSTFIELDS => json_encode($payload)
    ]);

    $result = curl_exec($ch);

    $status = curl_getinfo(
        $ch,
        CURLINFO_HTTP_CODE
    );

    curl_close($ch);

    return $result !== false
        && $status >= 200
        && $status < 300;
}