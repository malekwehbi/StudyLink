<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond(false, 'Method not allowed.', [], 405);
}

requireAuth();

$db = getDB();

$stmt = $db->query("
    SELECT id, name
    FROM subjects
    ORDER BY name
");

respond(true, 'Subjects loaded.', [
    'subjects' => $stmt->fetchAll()
]);