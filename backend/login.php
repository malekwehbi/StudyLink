<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';
require_once __DIR__ . '/captcha_verify.php';

requirePost();

$input = getInput();

$email = strtolower(trim((string) ($input['email'] ?? '')));
$password = (string) ($input['password'] ?? '');

$captchaId = (string) ($input['captcha_id'] ?? '');
$captchaAnswer = (string) ($input['captcha_answer'] ?? '');

if (
    !filter_var($email, FILTER_VALIDATE_EMAIL) ||
    $password === ''
) {
    respond(false, 'Enter valid login details.', [], 400);
}

$db = getDB();

// Verify CAPTCHA
if (!verifyCaptcha($db, $captchaId, $captchaAnswer)) {
    respond(false, 'Invalid CAPTCHA.', [], 400);
}

// Find user
$stmt = $db->prepare("
    SELECT *
    FROM users
    WHERE email = ?
    LIMIT 1
");

$stmt->execute([$email]);

$user = $stmt->fetch();

if (
    !$user ||
    !password_verify($password, $user['password_hash'])
) {
    respond(false, 'Invalid email or password.', [], 401);
}

if ($user['email_verified_at'] === null) {
    respond(false, 'Email is not verified.', [], 403);
}

// Create 24-hour session
$token = generateToken();

$tokenHash = hash('sha256', $token);

$stmt = $db->prepare("
    INSERT INTO sessions
    (user_id, token_hash, expires_at)
    VALUES (
        ?,
        ?,
        DATE_ADD(UTC_TIMESTAMP(), INTERVAL 24 HOUR)
    )
");

$stmt->execute([
    $user['id'],
    $tokenHash
]);

respond(true, 'Login successful.', [
    'token' => $token,
    'expires_in' => 86400,
    'user' => [
        'id' => $user['id'],
        'full_name' => $user['full_name'],
        'email' => $user['email'],
        'role' => $user['role']
    ]
]);