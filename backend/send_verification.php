<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';
require_once __DIR__ . '/captcha_verify.php';
require_once __DIR__ . '/mailer.php';

requirePost();

$input = getInput();

$email = strtolower(trim(
    (string) ($input['email'] ?? '')
));

$captchaId = (string) (
    $input['captcha_id'] ?? ''
);

$captchaAnswer = (string) (
    $input['captcha_answer'] ?? ''
);

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    respond(false, 'Invalid email address.', [], 400);
}

$db = getDB();

if (!verifyCaptcha($db, $captchaId, $captchaAnswer)) {
    respond(false, 'Invalid CAPTCHA.', [], 400);
}

// Check whether the email is already registered
$stmt = $db->prepare("
    SELECT id FROM users
    WHERE email = ?
    LIMIT 1
");

$stmt->execute([$email]);

if ($stmt->fetch()) {
    respond(
        false,
        'Email is already registered.',
        [],
        409
    );
}

// Prevent repeated requests
$stmt = $db->prepare("
    SELECT id FROM email_verifications
    WHERE email = ?
    AND created_at >
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 MINUTE)
    LIMIT 1
");

$stmt->execute([$email]);

if ($stmt->fetch()) {
    respond(
        false,
        'Please wait before requesting another code.',
        [],
        429
    );
}

// Generate OTP
$code = (string) random_int(100000, 999999);

$codeHash = password_hash(
    $code,
    PASSWORD_DEFAULT
);

// Save verification request
$stmt = $db->prepare("
    INSERT INTO email_verifications
    (email, code_hash, expires_at)
    VALUES (
        ?,
        ?,
        DATE_ADD(UTC_TIMESTAMP(), INTERVAL 10 MINUTE)
    )
");

$stmt->execute([$email, $codeHash]);

$verificationId = $db->lastInsertId();

// Send email
try {
    $sent = sendVerificationEmail($email, $code);
} catch (Throwable $error) {
    $sent = false;
    error_log($error->getMessage());
}

if (!$sent) {
    $stmt = $db->prepare("
        DELETE FROM email_verifications
        WHERE id = ?
    ");

    $stmt->execute([$verificationId]);

    respond(
        false,
        'Unable to send verification email.',
        [],
        502
    );
}

respond(true, 'Verification code sent.', [
    'verification_id' => $verificationId,
    'expires_in' => 600
]);