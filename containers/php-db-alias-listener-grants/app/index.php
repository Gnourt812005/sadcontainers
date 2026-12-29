<?php
// Small inventory API: read stock, record stock adjustments.
mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);

function reply(int $status, $body): void {
    http_response_code($status);
    header('Content-Type: application/json');
    echo json_encode($body), "\n";
    exit;
}

function db(): mysqli {
    return new mysqli(
        getenv('DB_HOST'), getenv('DB_USER'), getenv('DB_PASS'),
        getenv('DB_NAME'), (int) (getenv('DB_PORT') ?: 3306)
    );
}

$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
$method = $_SERVER['REQUEST_METHOD'];

try {
    $db = db();
} catch (mysqli_sql_exception $e) {
    error_log('database connection failed: ' . $e->getMessage());
    reply(503, ['error' => 'database unavailable']);
}

try {
    if ($method === 'GET' && $path === '/items') {
        $rows = $db->query(
            'SELECT i.sku, i.name, i.quantity + COALESCE(SUM(a.delta), 0) AS quantity
               FROM items i LEFT JOIN adjustments a ON a.sku = i.sku
              GROUP BY i.sku, i.name, i.quantity ORDER BY i.sku'
        )->fetch_all(MYSQLI_ASSOC);
        reply(200, $rows);
    }
    if ($method === 'POST' && $path === '/adjustments') {
        $in = json_decode(file_get_contents('php://input'), true);
        if (!is_array($in) || !isset($in['sku'], $in['delta'], $in['note'])) {
            reply(400, ['error' => 'sku, delta and note are required']);
        }
        $stmt = $db->prepare('INSERT INTO adjustments (sku, delta, note) VALUES (?, ?, ?)');
        $sku = (string) $in['sku'];
        $delta = (int) $in['delta'];
        $note = (string) $in['note'];
        $stmt->bind_param('sis', $sku, $delta, $note);
        $stmt->execute();
        reply(201, ['id' => $db->insert_id]);
    }
    if ($method === 'GET' && preg_match('#^/adjustments/(\d+)$#', $path, $m)) {
        $stmt = $db->prepare('SELECT id, sku, delta, note FROM adjustments WHERE id = ?');
        $id = (int) $m[1];
        $stmt->bind_param('i', $id);
        $stmt->execute();
        $row = $stmt->get_result()->fetch_assoc();
        $row ? reply(200, $row) : reply(404, ['error' => 'not found']);
    }
    reply(404, ['error' => 'no such route']);
} catch (mysqli_sql_exception $e) {
    error_log('query failed: ' . $e->getMessage());
    reply(500, ['error' => 'request failed']);
}
