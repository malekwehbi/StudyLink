<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

requirePost();

requireAuth();

$header = $_SERVER['HTTP_AUTHORIZATION'] ?? '';

preg_match(
    '/^Bearer\s+([a-f0-9]{64})$/i',
    $header,
    $matches
);

$tokenHash = hash('sha256', $matches[1]);

$db = getDB();

$stmt = $db->prepare("
    DELETE FROM sessions
    WHERE token_hash = ?
");

$stmt->execute([$tokenHash]);

respond(true, 'Logged out successfully.');