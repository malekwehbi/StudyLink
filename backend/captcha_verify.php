<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

function verifyCaptcha(
    PDO $db,
    string $captchaId,
    string $answer
): bool {
    $answer = strtoupper(trim($answer));

    if (!preg_match('/^[a-f0-9]{64}$/', $captchaId)) {
        return false;
    }

    $db->beginTransaction();

    try {
        $stmt = $db->prepare("
            SELECT id, answer_hash
            FROM captcha_challenges
            WHERE id = ?
            AND expires_at > UTC_TIMESTAMP()
            AND used_at IS NULL
            AND attempts < 3
            FOR UPDATE
        ");

        $stmt->execute([$captchaId]);

        $challenge = $stmt->fetch();

        if (!$challenge) {
            $db->rollBack();
            return false;
        }

        $valid = password_verify(
            $answer,
            $challenge['answer_hash']
        );

        if ($valid) {
            $update = $db->prepare("
                UPDATE captcha_challenges
                SET used_at = UTC_TIMESTAMP()
                WHERE id = ?
            ");
        } else {
            $update = $db->prepare("
                UPDATE captcha_challenges
                SET attempts = attempts + 1
                WHERE id = ?
            ");
        }

        $update->execute([$captchaId]);

        $db->commit();

        return $valid;

    } catch (Throwable $error) {
        if ($db->inTransaction()) {
            $db->rollBack();
        }

        throw $error;
    }
}