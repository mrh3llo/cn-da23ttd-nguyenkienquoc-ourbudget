<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/FinanceDirectory.php';

$settings = config();
if ($settings['db_host'] !== '127.0.0.1' || !str_ends_with($settings['db_name'], '_test')) {
    fwrite(STDERR, "Cần cơ sở dữ liệu thử cục bộ kết thúc bằng _test.\n");
    exit(77);
}
$pdo = database($settings);
$api = new FinanceDirectory($pdo);
function check(bool $ok, string $message): void
{
    if (!$ok) throw new RuntimeException($message);
    echo "Đạt: $message\n";
}
function rejects(int $status, callable $operation): bool
{
    try {
        $operation();
    } catch (ApiError $error) {
        return $error->status === $status;
    }
    return false;
}

$email = bin2hex(random_bytes(8)) . '@example.test';
$user = $pdo->prepare("INSERT INTO public.users (users_name, users_email) VALUES ('Kiểm thử', ?) RETURNING users_id");
$user->execute([$email]);
$owner = (int)$user->fetchColumn();
$user->execute(['other-' . $email]);
$other = (int)$user->fetchColumn();
$today = new DateTimeImmutable('today', new DateTimeZone('Asia/Ho_Chi_Minh'));
$input = ['amount_limit' => '10000'];
foreach ([
    'daily' => [$today, $today],
    'weekly' => [$today->modify('monday this week'), $today->modify('sunday this week')],
    'monthly' => [$today->modify('first day of this month'), $today->modify('last day of this month')],
] as $type => [$start, $end]) {
    $row = $api->createBudget($owner, $input + ['period_type' => $type, 'start_date' => 'sai']);
    check($row['period_type'] === $type && $row['is_current'] === true
        && $row['start_date'] === $start->format('Y-m-d') && $row['end_date'] === $end->format('Y-m-d'),
        "Ngày đầu và cuối của kỳ $type theo giờ Việt Nam");
}
$custom = ['period_type' => 'custom', 'start_date' => '2026-02-01', 'end_date' => '2026-02-28'];
$row = $api->createBudget($owner, $input + $custom);
$id = $row['id'];
$wallet = $pdo->query("INSERT INTO public.wallets (users_id, walletcates_id, wallets_name)
    VALUES ($owner, (SELECT min(walletcates_id) FROM public.wallet_categories), 'Ví thử') RETURNING wallets_id")->fetchColumn();
$category = $pdo->query("SELECT outcome_id FROM public.outcome_categories WHERE is_active AND users_id IS NULL LIMIT 1")->fetchColumn();
$tx = $pdo->prepare("INSERT INTO public.transactions (users_id, wallets_id, outcome_id, transactions_amount, transactions_occured_at)
    VALUES (?, ?, ?, ?, ?)");
foreach ([['2026-01-31 23:59:59', -8000], ['2026-02-01 00:00:00', -2600],
          ['2026-02-28 23:59:59', -7400], ['2026-03-01 00:00:00', -8000]] as [$at, $amount]) {
    $tx->execute([$owner, $wallet, $category, $amount, $at]);
}
$row = $api->budget($owner, $id);
check($row['spent'] === '10000' && $row['usage_percentage'] === '100', 'Tính đúng hai biên ngày và tỷ lệ theo hạn mức');
check($api->updateBudget($owner, $id, ['amount_limit' => '20000'])['usage_percentage'] === '50',
    'Sửa hạn mức giữ nguyên kỳ và tính lại tỷ lệ');
check($api->updateBudget($owner, $id, ['period_type' => 'weekly'])['period_type'] === 'weekly',
    'Đổi kỳ từ tùy chọn sang tuần');
check(rejects(404, fn () => $api->budget($other, $id))
    && rejects(404, fn () => $api->updateBudget($other, $id, $input)), 'Cách ly chi tiết và cập nhật theo tài khoản');
foreach ([['period_type' => 'unknown'], ['period_type' => 'custom'],
          ['end_date' => '2026-02-30'] + $custom, ['end_date' => '2026-01-31'] + $custom] as $bad) {
    check(rejects(422, fn () => $api->createBudget($owner, $input + $bad)), 'Từ chối kỳ hoặc ngày không hợp lệ');
}
$legacy = $api->createBudget($owner, $input + ['period' => 'YEAR', 'start_date' => '2025-01-01', 'end_date' => '2025-12-31']);
check($legacy['period_type'] === 'custom' && $legacy['start_date'] === '2025-01-01',
    'API cũ vẫn ghi được kỳ năm và giữ khoảng ngày');
