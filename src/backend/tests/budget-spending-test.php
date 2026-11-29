<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/FinanceDirectory.php';

$settings = config();
if ($settings['db_host'] !== '127.0.0.1' || !str_ends_with($settings['db_name'], '_test')) {
    echo "Chưa chạy: cần PostgreSQL _test trên localhost.\n";
    exit(77);
}

function checkBudget(bool $ok, string $name): void
{
    if (!$ok) throw new RuntimeException($name);
    echo "PASS: {$name}\n";
}

$pdo = database($settings);
$directory = new FinanceDirectory($pdo);
$pdo->beginTransaction();
try {
    $account = $pdo->prepare(
        "INSERT INTO public.users (users_name, users_email) VALUES ('Kiểm thử', ?) RETURNING users_id"
    );
    $account->execute([bin2hex(random_bytes(8)) . '@example.test']);
    $user = (int)$account->fetchColumn();
    $account->execute([bin2hex(random_bytes(8)) . '@example.test']);
    $other = (int)$account->fetchColumn();
    $wallet = $pdo->prepare(
        "INSERT INTO public.wallets (users_id, walletcates_id, wallets_name, wallets_priority)
         VALUES (?, (SELECT min(walletcates_id) FROM public.wallet_categories), 'Ví thử', ?) RETURNING wallets_id"
    );
    $wallet->execute([$user, 0]);
    $from = $wallet->fetchColumn();
    $wallet->execute([$user, 1]);
    $to = $wallet->fetchColumn();
    $wallet->execute([$other, 0]);
    $foreignWallet = $wallet->fetchColumn();
    $categories = $pdo->query('SELECT outcome_id FROM public.outcome_categories WHERE users_id IS NULL ORDER BY outcome_id LIMIT 2')
        ->fetchAll(PDO::FETCH_COLUMN);
    $income = $pdo->query('SELECT min(income_id) FROM public.income_categories')->fetchColumn();
    $otherCategory = $pdo->prepare(
        "INSERT INTO public.outcome_categories (users_id, outcome_name) VALUES (?, 'Riêng') RETURNING outcome_id"
    );
    $otherCategory->execute([$other]);
    $foreignCategory = $otherCategory->fetchColumn();
    $insert = $pdo->prepare(
        'INSERT INTO public.budgets (users_id, outcome_id, income_id, budgets_amount_limit, budgets_period, budgets_start, budgets_end)
         VALUES (?, ?, ?, 100000, ?, ?, ?) RETURNING budgets_id::text'
    );
    $today = new DateTimeImmutable('today', new DateTimeZone('Asia/Ho_Chi_Minh'));
    $start = $today->format('Y-m-d');
    $end = $today->modify('+6 days')->format('Y-m-d');
    $insert->execute([$user, $categories[0], null, 'WEEK', $start, $end]);
    $categoryBudget = $insert->fetchColumn();
    $insert->execute([$user, null, null, 'WEEK', $start, $end]);
    $totalBudget = $insert->fetchColumn();
    $insert->execute([$user, null, null, 'MONTH', $start, $today->modify('+29 days')->format('Y-m-d')]);
    $longBudget = $insert->fetchColumn();
    $insert->execute([$other, null, null, 'WEEK', $start, $end]);
    $otherBudget = $insert->fetchColumn();
    $insert->execute([$user, null, $income, 'WEEK', $start, $end]);
    $insert->execute([$user, $foreignCategory, null, 'WEEK', $start, $end]);

    $transaction = $pdo->prepare(
        'INSERT INTO public.transactions (users_id, wallets_id, destination_wallet_id, income_id,
            outcome_id, transactions_amount, transactions_occured_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)'
    );
    $transaction->execute([$user, $from, null, null, $categories[0], '-100', $today->modify('-1 day')->format('Y-m-d') . ' 23:59:59.999999']);
    $transaction->execute([$user, $from, null, null, $categories[0], '-80000', $start . ' 00:00:00']);
    $transaction->execute([$user, $from, null, null, $categories[1], '-21000', $end . ' 23:59:59.999999']);
    $transaction->execute([$user, $from, null, null, $categories[0], '-2000', $today->modify('+7 days')->format('Y-m-d') . ' 00:00:00']);
    $transaction->execute([$user, $from, $to, null, null, '20000', $start . ' 12:00:00']);
    $transaction->execute([$user, $from, null, $income, null, '50000', $start . ' 12:00:00']);
    $transaction->execute([$other, $foreignWallet, null, null, $categories[0], '-42', $start . ' 12:00:00']);

    [$rows, $meta] = $directory->budgets($user, ['page_size' => '1']);
    checkBudget($meta['has_more'] && $rows[0]['id'] === $totalBudget && $rows[0]['is_current'] === true,
        'Ngân sách tổng đang hiệu lực và kết thúc sớm được ưu tiên khi phân trang.');
    [$rows] = $directory->budgets($user, []);
    checkBudget(array_column($rows, 'id') === [$totalBudget, $longBudget, $categoryBudget]
        && array_column($rows, 'spent') === ['101000', '103000', '80000'],
        'Đúng ranh giới ngày, phạm vi danh mục, loại khoản thu và chuyển ví.');
    [$rows] = $directory->budgets($other, []);
    checkBudget(array_column($rows, 'id') === [$otherBudget] && $rows[0]['spent'] === '42',
        'Cô lập ngân sách và khoản chi theo tài khoản.');
} finally {
    $pdo->rollBack();
}
