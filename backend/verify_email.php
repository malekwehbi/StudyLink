<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requirePost();

$input = getInput();

$email = strtolower(trim(
    (string) ($input['email'] ?? '')
));

$code = trim(
    (string) ($input['code'] ?? '')
);

$verificationId = (int) (
    $input['verification_id'] ?? 0
);

if (
    !filter_var($email, FILTER_VALIDATE_EMAIL)
    || !preg_match('/^[0-9]{6}$/', $code)
    || $verificationId <= 0
) {
    respond(false, 'Invalid verification data.', [], 400);
}

$db = getDB();

$db->beginTransaction();

try {
    $stmt = $db->prepare("
        SELECT id, code_hash
        FROM email_verifications
        WHERE id = ?
        AND email = ?
        AND expires_at > UTC_TIMESTAMP()
        AND verified_at IS NULL
        AND consumed_at IS NULL
        AND attempts < 5
        FOR UPDATE
    ");

    $stmt->execute([
        $verificationId,
        $email
    ]);

    $verification = $stmt->fetch();

    if (!$verification) {
        $db->rollBack();

        respond(
            false,
            'Verification expired or invalid.',
            [],
            400
        );
    }

    if (!password_verify(
        $code,
        $verification['code_hash']
    )) {
        $stmt = $db->prepare("
            UPDATE email_verifications
            SET attempts = attempts + 1
            WHERE id = ?
        ");

        $stmt->execute([$verificationId]);

        $db->commit();

        respond(
            false,
            'Incorrect verification code.',
            [],
            400
        );
    }

    $verificationToken = generateToken();

    $stmt = $db->prepare("
        UPDATE email_verifications
        SET verified_at = UTC_TIMESTAMP(),
            code_hash = ?
        WHERE id = ?
    ");

    $stmt->execute([
        password_hash(
            $verificationToken,
            PASSWORD_DEFAULT
        ),
        $verificationId
    ]);

    $db->commit();

    respond(true, 'Email verified successfully.', [
        'verification_id' => $verificationId,
        'verification_token' => $verificationToken
    ]);

} catch (Throwable $error) {
    if ($db->inTransaction()) {
        $db->rollBack();
    }

    throw $error;
}