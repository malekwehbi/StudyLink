<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requirePost();

$input = getInput();

$name = trim((string) ($input['full_name'] ?? ''));
$email = strtolower(trim((string) ($input['email'] ?? '')));
$password = (string) ($input['password'] ?? '');
$role = (string) ($input['role'] ?? '');

$verificationId = (int) ($input['verification_id'] ?? 0);
$verificationToken = (string) ($input['verification_token'] ?? '');

if (
    $name === '' ||
    mb_strlen($name) > 100 ||
    !filter_var($email, FILTER_VALIDATE_EMAIL) ||
    strlen($email) > 255 ||
    strlen($password) < 8 ||
    strlen($password) > 72 ||
    !in_array($role, ['student', 'tutor'], true)
) {
    respond(false, 'Invalid registration data.', [], 400);
}

$db = getDB();

$db->beginTransaction();

try {
    // Check email verification
    $stmt = $db->prepare("
        SELECT id, code_hash
        FROM email_verifications
        WHERE id = ?
        AND email = ?
        AND verified_at IS NOT NULL
        AND consumed_at IS NULL
        AND expires_at > UTC_TIMESTAMP()
        FOR UPDATE
    ");

    $stmt->execute([$verificationId, $email]);

    $verification = $stmt->fetch();

    if (
        !$verification ||
        !password_verify(
            $verificationToken,
            $verification['code_hash']
        )
    ) {
        $db->rollBack();

        respond(
            false,
            'Please verify your email first.',
            [],
            400
        );
    }

    // Check existing account
    $stmt = $db->prepare("
        SELECT id FROM users WHERE email = ?
    ");

    $stmt->execute([$email]);

    if ($stmt->fetch()) {
        $db->rollBack();

        respond(false, 'Email already registered.', [], 409);
    }

    // Create account
    $stmt = $db->prepare("
        INSERT INTO users
        (
            full_name,
            email,
            password_hash,
            role,
            email_verified_at
        )
        VALUES (?, ?, ?, ?, UTC_TIMESTAMP())
    ");

    $stmt->execute([
        $name,
        $email,
        password_hash($password, PASSWORD_DEFAULT),
        $role
    ]);

    // Mark verification as used
    $stmt = $db->prepare("
        UPDATE email_verifications
        SET consumed_at = UTC_TIMESTAMP()
        WHERE id = ?
    ");

    $stmt->execute([$verificationId]);

    $db->commit();

    respond(
        true,
        'Account created successfully.',
        [],
        201
    );

} catch (Throwable $error) {
    if ($db->inTransaction()) {
        $db->rollBack();
    }

    if (
        $error instanceof PDOException &&
        ($error->errorInfo[1] ?? null) === 1062
    ) {
        respond(false, 'Email already registered.', [], 409);
    }

    throw $error;
}