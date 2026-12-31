<?php

declare(strict_types=1);

function getDB(): PDO
{
    $host = getenv('DB_HOST');
    $port = getenv('DB_PORT') ?: '3306';
    $dbname = getenv('DB_NAME');
    $username = getenv('DB_USERNAME') ?: getenv('DB_USER');
    $password = getenv('DB_PASSWORD');

    if (!$host || !$dbname || !$username || $password === false) {
        throw new RuntimeException('Database configuration missing.');
    }

    $dsn = "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4";

    $options = [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false
    ];

    return new PDO($dsn, $username, $password, $options);
}