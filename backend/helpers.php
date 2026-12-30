<?php

declare(strict_types=1);

require_once __DIR__ . '/config.php';

date_default_timezone_set('UTC');

header('Content-Type: application/json; charset=UTF-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function respond(
    bool $success,
    string $message,
    array $data = [],
    int $status = 200
): void {
    http_response_code($status);

    echo json_encode([
        'success' => $success,
        'message' => $message,
        'data' => $data
    ], JSON_UNESCAPED_UNICODE);

    exit;
}

function getInput(): array
{
    $input = json_decode(
        file_get_contents('php://input'),
        true
    );

    if (!is_array($input)) {
        respond(false, 'Invalid JSON request.', [], 400);
    }

    return $input;
}

function requirePost(): void
{
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
        respond(false, 'Method not allowed.', [], 405);
    }
}

function generateToken(): string
{
    return bin2hex(random_bytes(32));
}

function requireAuth(): array
{
    $header = $_SERVER['HTTP_AUTHORIZATION'] ?? '';

    if (!preg_match('/^Bearer\s+([a-f0-9]{64})$/i', $header, $matches)) {
        respond(false, 'Unauthorized.', [], 401);
    }

    $tokenHash = hash('sha256', $matches[1]);

    $db = getDB();

    $stmt = $db->prepare("
        SELECT
            users.id,
            users.full_name,
            users.email,
            users.role
        FROM sessions
        INNER JOIN users
            ON sessions.user_id = users.id
        WHERE sessions.token_hash = ?
        AND sessions.expires_at > UTC_TIMESTAMP()
        AND users.email_verified_at IS NOT NULL
        LIMIT 1
    ");

    $stmt->execute([$tokenHash]);

    $user = $stmt->fetch();

    if (!$user) {
        respond(false, 'Session expired or invalid.', [], 401);
    }

    return $user;
}

function requireRole(string $role): array
{
    $user = requireAuth();

    if ($user['role'] !== $role) {
        respond(false, 'Access denied.', [], 403);
    }

    return $user;
}

set_exception_handler(function (Throwable $error): void {
    error_log($error->getMessage());

    respond(false, 'Internal server error.', [], 500);
});