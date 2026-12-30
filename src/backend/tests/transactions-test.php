<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';

$settings = config();
$base = getenv('OURBUDGET_TEST_API');
if ($base === false || !preg_match('#^http://127\.0\.0\.1:\d+$#D', $base)
    || $settings['db_host'] !== '127.0.0.1'
    || !preg_match('/^[a-zA-Z0-9_]+_test$/D', $settings['db_name'])) {
    echo "Chưa chạy: cần OURBUDGET_TEST_API và PostgreSQL _test trên localhost.\n";
    exit(77);
}

function expect(bool $condition, string $message): void
{
    if (!$condition) {
        throw new RuntimeException($message);
    }
    echo "PASS: {$message}\n";
}

function request(string $method, string $path, int $expected, ?string $token = null, ?array $body = null, ?string $key = null): array
{
    global $base;
    $headers = ["Content-Type: application/json"];
    if ($token !== null) {
        $headers[] = "Authorization: Bearer {$token}";
    }
    if ($key !== null) {
        $headers[] = "Idempotency-Key: {$key}";
    }
    $raw = file_get_contents($base . '/api/v1/' . $path, false, stream_context_create(['http' => [
        'method' => $method,
        'header' => implode("\r\n", $headers),
        'content' => $body === null ? '' : json_encode($body, JSON_THROW_ON_ERROR),
        'ignore_errors' => true,
        'timeout' => 10,
    ]]));
    $status = (int)explode(' ', $http_response_header[0] ?? '')[1];
    $json = json_decode($raw, true, flags: JSON_THROW_ON_ERROR);
    if ($status !== $expected) {
        throw new RuntimeException("{$method} {$path}: chờ {$expected}, nhận {$status} " . ($json['error']['code'] ?? ''));
    }
    return $json;
}

function openPost(string $url, string $path, string $token, array $body, ?string $key = null)
{
    $port = parse_url($url, PHP_URL_PORT);
    $socket = stream_socket_client("tcp://127.0.0.1:{$port}", timeout: 5);
    stream_set_timeout($socket, 10);
    $payload = json_encode($body, JSON_THROW_ON_ERROR);
    $keyHeader = $key === null ? '' : "Idempotency-Key: {$key}\r\n";
    fwrite($socket, "POST /api/v1/{$path} HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer {$token}\r\n"
        . $keyHeader . "Content-Type: application/json\r\nContent-Length: " . strlen($payload)
        . "\r\nConnection: close\r\n\r\n{$payload}");
    return $socket;
}

$pdo = database($settings);
$account = $pdo->prepare(
    "INSERT INTO public.users (users_name, users_email, users_sessions_hash, users_sessions_expires_at)
     VALUES ('Kiểm thử', ?, decode(?, 'hex'), CURRENT_TIMESTAMP + INTERVAL '1 hour')"
);
$owner = bin2hex(random_bytes(32));
$other = bin2hex(random_bytes(32));
foreach ([$owner, $other] as $token) {
    $account->execute([substr($token, 0, 20) . '@example.test', hash('sha256', $token)]);
}

request('GET', 'transactions', 401);
expect(request('GET', 'wallets', 200, $owner)['data'] === [], 'Phiên hợp lệ và tài khoản mới chưa có ví');
$walletType = request('GET', 'wallet-categories', 200, $owner)['data']['items'][0]['id'];
$types = request('GET', 'wallet-categories?sync=snapshot', 200, $owner)['data'];
$renameType = $pdo->prepare('UPDATE public.wallet_categories SET walletcates_name = ? WHERE walletcates_id = ?');
$typeName = $types['items'][0]['name'];
$renameType->execute([$typeName . ' thử đồng bộ', $walletType]);
try {
    $renamed = request('GET', 'wallet-categories?sync=summary', 200, $owner)['data'];
} finally {
    $renameType->execute([$typeName, $walletType]);
}
expect($renamed['count'] === $types['count'] && $renamed['version'] !== $types['version']
    && !array_key_exists('items', $renamed), 'Đổi tên loại ví làm đổi phiên bản dù số lượng giữ nguyên');
$walletInput = ['category_id' => $walletType, 'opening_balance' => '100000'];
$wallet = request('POST', 'wallets', 201, $owner, ['name' => 'Ví thử'] + $walletInput)['data']['id'];
$second = request('POST', 'wallets', 201, $owner, ['name' => 'Ví phụ'] + $walletInput)['data']['id'];
$list = request('GET', 'wallets', 200, $owner)['data'];
expect(array_column($list, 'priority') === [0, 1] && $list[0]['id'] === $wallet
    && $list[0]['current_balance'] === '100000', 'Tạo hai ví với số dư đầu kỳ và thứ tự 0, 1');

request('PATCH', 'wallets', 200, $owner, ['id' => $second, 'priority' => 0]);
request('PATCH', 'wallets', 200, $owner, ['id' => $second, 'is_active' => false]);
request('PATCH', 'wallets', 200, $owner, ['id' => $second, 'is_active' => true, 'is_default' => true]);
$list = request('GET', 'wallets', 200, $owner)['data'];
expect(array_column($list, 'priority') === [0, 1] && $list[0]['id'] === $second, 'Đổi mặc định, ngừng dùng và kích hoạt lại ví');
expect(request('GET', 'wallets', 200, $other)['data'] === [], 'Tài khoản B không thấy ví của A');
request('PATCH', 'wallets', 404, $other, ['id' => $wallet, 'priority' => 0]);
$system = request('GET', 'categories?type=income', 200, $owner)['data'][0];
request('PATCH', 'categories', 403, $owner, ['id' => $system['id'], 'type' => 'income', 'name' => 'Tên khác']);
$category = request('POST', 'categories', 201, $owner, ['type' => 'expense', 'name' => 'Chi thử'])['data']['id'];
$others = request('GET', 'categories?type=expense', 200, $other)['data'];
expect($system['is_system'] === true && $system['type'] === 'income'
    && !in_array($category, array_column($others, 'id'), true), 'Danh mục hệ thống đúng loại, danh mục riêng không rò sang B');
request('PATCH', 'categories', 404, $other, ['id' => $category, 'type' => 'expense', 'name' => 'Tên khác']);
request('PATCH', 'categories', 200, $owner, ['id' => $category, 'type' => 'expense', 'name' => 'Chi thử đã sửa']);

$expense = [
    'wallet_id' => $wallet, 'type' => 'expense', 'category_id' => $category,
    'amount' => '-25000', 'occurred_at' => '2026-11-28T00:01:00+07:00', 'note' => 'Bữa trưa',
];
request('POST', 'transactions', 422, $other, $expense, 'x-foreign-wallet');
request('POST', 'transactions', 422, $owner, array_replace($expense, ['amount' => '25000']), 'x-wrong-sign');
$key = 'expense-' . $wallet;
$versionBefore = request('GET', 'wallets?sync=snapshot', 200, $owner)['data'];
$insufficient = request('POST', 'transactions', 422, $owner, array_replace($expense, ['amount' => '-100001']), 'x-unfunded');
expect($versionBefore['count'] === 2 && count($versionBefore['items']) === 2
    && request('GET', 'wallets?sync=summary', 200, $other)['data']['count'] === 0
    && $insufficient['error']['code'] === 'insufficient_balance'
    && request('GET', 'transactions', 200, $owner)['data'] === [],
    'Đồng bộ ví theo tài khoản và từ chối khoản chi vượt số dư');

// Bỏ phản hồi đầu tiên, sau đó gửi lại chính payload và khóa cũ.
$socket = openPost($base, 'transactions', $owner, $expense, $key);
$statusLine = fgets($socket);
fclose($socket);
if (!str_contains($statusLine ?: '', ' 201 ')) {
    throw new RuntimeException('Yêu cầu đầu tiên không được commit.');
}
$replay = request('POST', 'transactions', 201, $owner, array_reverse($expense, true), $key)['data'];
$list = request('GET', 'transactions', 200, $owner)['data'];
expect(count($list) === 1 && $replay['id'] === $list[0]['id']
    && $replay['wallet_current_balance'] === '75000', 'Bỏ nội dung phản hồi rồi gửi lại vẫn chỉ có một giao dịch, còn 75.000 đ');
request('POST', 'transactions', 409, $owner, array_replace($expense, ['amount' => '-30000']), $key);
expect(request('GET', 'transactions', 200, $other)['data'] === [], 'Giữ phản hồi 409 khi đổi nội dung và cô lập lịch sử');

$income = array_replace($expense, ['type' => 'income', 'category_id' => $system['id'],
    'amount' => '10000', 'occurred_at' => '2026-11-29T02:01:00+07:00', 'note' => 'Lương']);
$created = request('POST', 'transactions', 201, $owner, $income, 'income-' . $wallet)['data'];
expect($created['wallet_current_balance'] === '85000', 'Ghi thu 10.000 đ và cập nhật số dư');
expect(request('GET', 'wallets?sync=summary', 200, $owner)['data']['version'] !== $versionBefore['version'],
    'Phiên bản ví thay đổi cùng số dư');
expect(request('POST', 'transactions', 201, $owner, $expense, $key)['data']['wallet_current_balance'] === '85000',
    'Phát lại trả số dư mới nhất');

$page = request('GET', 'transactions?page=1&page_size=1', 200, $owner);
$next = request('GET', 'transactions?page=2&page_size=1', 200, $owner);
$filtered = request('GET', 'transactions?' . http_build_query([
    'wallet_id' => $wallet, 'type' => 'expense', 'category_id' => $category,
    'start_date' => '2026-11-28', 'end_date' => '2026-11-28', 'search' => 'Bữa trưa',
]), 200, $owner);
expect($page['meta']['has_more'] === true && $next['meta']['has_more'] === false
    && $page['data'][0]['id'] !== $next['data'][0]['id']
    && count($filtered['data']) === 1 && $filtered['data'][0]['id'] === $replay['id']
    && $filtered['data'][0]['occurred_at'] === $expense['occurred_at'], 'Phân trang, lọc kết hợp và giữ ngày giờ Việt Nam');
request('GET', 'transactions?start_date=2026-02-30', 422, $owner);

$pdo->exec("ALTER TABLE public.transactions ADD CONSTRAINT step6_test_reject_note
    CHECK (transactions_note <> 'step6-force-rollback') NOT VALID");
try {
    request('POST', 'transactions', 500, $owner,
        array_replace($expense, ['note' => 'step6-force-rollback']), 'rollback-' . $wallet);
} finally {
    $pdo->exec('ALTER TABLE public.transactions DROP CONSTRAINT step6_test_reject_note');
}
$list = request('GET', 'wallets', 200, $owner)['data'];
expect($list[1]['current_balance'] === '85000'
    && count(request('GET', 'transactions', 200, $owner)['data']) === 2,
    'Lỗi khi chèn giao dịch hoàn tác cả phép cập nhật số dư');

$updated = request('PATCH', 'wallets', 200, $owner, ['id' => $wallet, 'opening_balance' => '150000'])['data'];
expect($updated['current_balance'] === '135000', 'Đổi số dư đầu kỳ giữ nguyên chênh lệch do thu chi');
$categoryDeleted = request('DELETE', 'categories', 200, $owner, ['id' => $category, 'type' => 'expense'])['data'];
request('POST', 'transactions', 422, $owner, $expense, 'x-inactive-category');
$walletDeleted = request('DELETE', 'wallets', 200, $owner, ['id' => $wallet])['data'];
request('POST', 'transactions', 422, $owner, $income, 'x-inactive-wallet');
$list = request('GET', 'transactions', 200, $owner)['data'];
expect($categoryDeleted['deactivated'] && $walletDeleted['deactivated'] && $list[1]['category'] === 'Chi thử đã sửa'
    && $list[1]['wallet_name'] === 'Ví thử', 'Ngừng dùng ví và danh mục còn tham chiếu, giữ nhãn lịch sử');

$peer = getenv('OURBUDGET_TEST_API_PEER');
if ($peer !== false && $peer !== $base && preg_match('#^http://127\.0\.0\.1:\d+$#D', $peer)) {
    $pdo->beginTransaction();
    $lock = $pdo->prepare("SELECT users_id FROM public.users
        WHERE users_sessions_hash = decode(?, 'hex') FOR NO KEY UPDATE");
    $lock->execute([hash('sha256', $owner)]);
    $first = openPost($base, 'wallets', $owner, ['name' => 'Ví song song 1'] + $walletInput);
    $secondRequest = openPost($peer, 'wallets', $owner, ['name' => 'Ví song song 2'] + $walletInput);
    $waiters = 0;
    for ($attempt = 0; $attempt < 40 && $waiters < 2; $attempt++) {
        usleep(50000);
        $pdo->query('SELECT pg_stat_clear_snapshot()');
        $waiters = (int)$pdo->query("SELECT count(*) FROM pg_stat_activity
            WHERE datname = current_database() AND wait_event_type = 'Lock'
            AND query LIKE '%FOR NO KEY UPDATE%'")->fetchColumn();
    }
    $pdo->commit();
    $statuses = [fgets($first), fgets($secondRequest)];
    fclose($first);
    fclose($secondRequest);
    $active = array_filter(request('GET', 'wallets', 200, $owner)['data'], fn ($row) => $row['is_active']);
    expect($waiters === 2 && str_contains($statuses[0] ?: '', ' 201 ')
        && str_contains($statuses[1] ?: '', ' 201 ')
        && array_column($active, 'priority') === [0, 1, 2], 'Hai yêu cầu tạo ví chờ khóa đồng thời và vẫn giữ thứ tự 0, 1, 2');
}

$from = request('POST', 'wallets', 201, $other, ['name' => 'Nguồn chuyển', 'opening_balance' => '75000'] + $walletInput)['data']['id'];
$to = request('POST', 'wallets', 201, $other, ['name' => 'Đích chuyển', 'opening_balance' => '10000'] + $walletInput)['data']['id'];
$third = request('POST', 'wallets', 201, $other, ['name' => 'Ví thứ ba'] + $walletInput)['data']['id'];
request('PATCH', 'wallets', 200, $other, ['id' => $third, 'priority' => 1]);
$ordered = request('GET', 'wallets?sync=snapshot', 200, $other)['data']['items'];
expect(array_column($ordered, 'id') === [$from, $third, $to], 'Đưa ví cuối vào giữa và đồng bộ thứ tự');
request('PATCH', 'wallets', 422, $other, ['id' => $third, 'priority' => 3]);
request('PATCH', 'wallets', 422, $other, ['id' => $third, 'priority' => -1]);
request('DELETE', 'wallets', 200, $other, ['id' => $third]);
$transfer = ['wallet_id' => $from, 'destination_wallet_id' => $to, 'amount' => '20000',
    'occurred_at' => '2026-11-28T12:00:00+07:00'];
$transferKey = 'transfer-' . $from;
request('POST', 'transfers', 422, $other, $transfer);
request('POST', 'transfers', 422, $other, array_replace($transfer, ['destination_wallet_id' => $from]), $transferKey);
request('POST', 'transfers', 422, $other, array_replace($transfer, ['destination_wallet_id' => $second]), $transferKey);
request('POST', 'transfers', 422, $other, array_replace($transfer, ['amount' => '-10']), $transferKey);
$createdTransfer = request('POST', 'transfers', 201, $other, $transfer, $transferKey)['data'];
$replayed = request('POST', 'transfers', 201, $other, $transfer, $transferKey)['data'];
request('POST', 'transfers', 409, $other, array_replace($transfer, ['amount' => '10000']), $transferKey);
$history = request('GET', 'transactions?type=transfer&wallet_id=' . $to, 200, $other)['data'];
expect($createdTransfer['wallet_current_balance'] === '55000'
    && $createdTransfer['destination_wallet_current_balance'] === '30000'
    && $replayed['id'] === $createdTransfer['id'] && count($history) === 1
    && $history[0]['destination_wallet_name'] === 'Đích chuyển',
    'Chuyển 20.000 đ: ví nguồn còn 55.000 đ, ví đích có 30.000 đ và phát lại chỉ có một giao dịch');

$pdo->exec("ALTER TABLE public.transactions ADD CONSTRAINT transfer_test_reject_note
    CHECK (transactions_note <> 'transfer-force-rollback') NOT VALID");
try {
    request('POST', 'transfers', 500, $other, $transfer + ['note' => 'transfer-force-rollback'], 'rollback-' . $transferKey);
} finally {
    $pdo->exec('ALTER TABLE public.transactions DROP CONSTRAINT transfer_test_reject_note');
}
$balances = request('GET', 'wallets', 200, $other)['data'];
expect(array_column($balances, 'current_balance') === ['55000', '30000'],
    'Lỗi chèn giao dịch chuyển hoàn tác thay đổi ở cả hai ví');
$unfundedTransfer = request('POST', 'transfers', 422, $other,
    array_replace($transfer, ['amount' => '55001']), 'unfunded-' . $transferKey);
expect($unfundedTransfer['error']['code'] === 'insufficient_balance'
    && request('GET', 'wallets', 200, $other)['data'] === $balances,
    'Chuyển vượt số dư giữ nguyên số dư cả hai ví');

$reportPath = 'reports?start_date=2026-11-16&end_date=2026-11-29';
request('GET', $reportPath, 401);
request('GET', 'reports?start_date=2026-02-30&end_date=2026-03-01', 422, $owner);
request('GET', 'reports?start_date=2026-11-29&end_date=2026-11-16', 422, $owner);
request('GET', 'reports?start_date=2025-01-01&end_date=2026-11-29', 422, $owner);
$report = request('GET', $reportPath . '&wallet_id=' . $wallet, 200, $owner)['data'];
expect($report['has_transactions'] && $report['income'] === '10000' && $report['expense'] === '25000'
    && count($report['categories']) === 1 && $report['categories'][0]['id'] === $category
    && $report['categories'][0]['expense'] === $report['expense']
    && array_column($report['weeks'], 'week_start') === ['2026-11-16', '2026-11-23']
    && array_column($report['weeks'], 'income') === ['0', '10000']
    && array_column($report['weeks'], 'expense') === ['0', '25000'],
    'Báo cáo khớp tổng, danh mục, tuần bắt đầu thứ Hai và điền số 0.');
$day = request('GET', 'reports?start_date=2026-11-28&end_date=2026-11-28', 200, $owner)['data'];
expect($day['income'] === '0' && $day['expense'] === '25000', 'Lọc ngày phát sinh thu chi theo giờ Việt Nam.');
$empty = request('GET', $reportPath . '&wallet_id=' . $second, 200, $owner)['data'];
$onlyTransfer = request('GET', $reportPath, 200, $other)['data'];
$foreign = request('GET', $reportPath . '&wallet_id=' . $wallet, 200, $other)['data'];
expect(!$empty['has_transactions'] && $onlyTransfer === $empty && $foreign === $empty,
    'Loại chuyển ví, cô lập tài khoản và trả kỳ trống khi bộ lọc không khớp.');

$budgetCategory = request('POST', 'categories', 201, $owner, ['type' => 'expense', 'name' => 'Ngân sách thử'])['data']['id'];
$budgetInput = [
    'amount_limit' => '500000', 'period' => 'MONTH',
    'start_date' => '2026-11-01', 'end_date' => '2026-11-30',
    'category_id' => $budgetCategory,
];
$budget = request('POST', 'budgets', 201, $owner, $budgetInput)['data'];
request('POST', 'budgets', 422, $owner, array_replace($budgetInput, ['amount_limit' => '0']));
request('POST', 'budgets', 422, $owner, array_replace($budgetInput, ['period' => 'DAY']));
request('POST', 'budgets', 422, $owner, array_replace($budgetInput, ['end_date' => '2026-02-30']));
request('POST', 'budgets', 422, $owner, array_replace($budgetInput, ['end_date' => '2026-10-31']));
request('DELETE', 'budgets', 404, $other, ['id' => $budget['id']]);
$budgets = request('GET', 'budgets', 200, $owner)['data'];
$created = array_values(array_filter($budgets, fn($row) => $row['id'] === $budget['id']));
expect(count($created) === 1 && $created[0]['amount_limit'] === '500000'
    && $created[0]['category_id'] === $budgetCategory && $created[0]['name'] === 'Ngân sách thử',
    'Tạo ngân sách tháng, trả đúng hạn mức và danh mục; từ chối hạn mức, kỳ và ngày sai.');
request('DELETE', 'budgets', 200, $owner, ['id' => $budget['id']]);
$afterDelete = request('GET', 'budgets', 200, $owner)['data'];
expect(!array_filter($afterDelete, fn($row) => $row['id'] === $budget['id']),
    'Xóa ngân sách của chính tài khoản, không xóa được của tài khoản khác.');

if ($peer !== false && $peer !== $base && preg_match('#^http://127\.0\.0\.1:\d+$#D', $peer)) {
    $concurrentCategory = request('GET', 'categories?type=expense', 200, $other)['data'][0]['id'];
    $pdo->beginTransaction();
    $lock = $pdo->prepare('SELECT wallets_id FROM public.wallets WHERE wallets_id = ? FOR UPDATE');
    $lock->execute([$from]);
    $debit = array_replace($expense, ['wallet_id' => $from, 'category_id' => $concurrentCategory, 'amount' => '-40000']);
    $requests = [
        openPost($base, 'transactions', $other, $debit, 'concurrent-a-' . $from),
        openPost($peer, 'transactions', $other, $debit, 'concurrent-b-' . $from),
    ];
    $waiters = 0;
    for ($attempt = 0; $attempt < 40 && $waiters < 2; $attempt++) {
        usleep(50000);
        $pdo->query('SELECT pg_stat_clear_snapshot()');
        $waiters = (int)$pdo->query("SELECT count(*) FROM pg_stat_activity
            WHERE datname = current_database() AND wait_event_type = 'Lock'
            AND query LIKE 'SELECT wallets_id, wallets_name FROM public.wallets%'")->fetchColumn();
    }
    $pdo->commit();
    $statuses = [];
    foreach ($requests as $socket) {
        $statuses[] = (int)explode(' ', fgets($socket) ?: ' ')[1];
        fclose($socket);
    }
    sort($statuses);
    $balanceById = array_column(request('GET', 'wallets', 200, $other)['data'], 'current_balance', 'id');
    expect($waiters === 2 && $statuses === [201, 422] && $balanceById[$from] === '15000',
        'Hai khoản chi đồng thời cùng ví: chỉ một khoản được ghi khi số dư chỉ đủ cho một khoản');
}
