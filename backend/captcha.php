<?php

declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    respond(false, 'Method not allowed.', [], 405);
}

$db = getDB();

// Generate random CAPTCHA text
$characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
$captcha = '';

for ($i = 0; $i < 6; $i++) {
    $captcha .= $characters[random_int(
        0,
        strlen($characters) - 1
    )];
}

// Generate unique challenge ID
$captchaId = bin2hex(random_bytes(32));

$answerHash = password_hash(
    $captcha,
    PASSWORD_DEFAULT
);

// Store CAPTCHA in database
$stmt = $db->prepare("
    INSERT INTO captcha_challenges
    (id, answer_hash, expires_at)
    VALUES (?, ?, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 5 MINUTE))
");

$stmt->execute([
    $captchaId,
    $answerHash
]);

// Create CAPTCHA image
$image = imagecreatetruecolor(240, 80);

$background = imagecolorallocate(
    $image, 235, 240, 250
);

$textColor = imagecolorallocate(
    $image, 15, 23, 42
);

imagefill($image, 0, 0, $background);

// Add random lines
for ($i = 0; $i < 12; $i++) {
    $lineColor = imagecolorallocate(
        $image,
        random_int(100, 200),
        random_int(100, 200),
        random_int(100, 200)
    );

    imageline(
        $image,
        random_int(0, 239),
        random_int(0, 79),
        random_int(0, 239),
        random_int(0, 79),
        $lineColor
    );
}

// Draw CAPTCHA characters
for ($i = 0; $i < strlen($captcha); $i++) {
    imagestring(
        $image,
        5,
        25 + ($i * 34),
        random_int(22, 40),
        $captcha[$i],
        $textColor
    );
}

// Convert image to Base64
ob_start();
imagepng($image);
$imageData = ob_get_clean();

respond(true, 'CAPTCHA generated.', [
    'captcha_id' => $captchaId,
    'image' => base64_encode($imageData),
    'expires_in' => 300
]);