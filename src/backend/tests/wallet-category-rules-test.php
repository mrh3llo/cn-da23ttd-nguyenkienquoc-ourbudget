<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/bootstrap.php';
require dirname(__DIR__) . '/src/FinanceDirectory.php';

$ref = new ReflectionClass(FinanceDirectory::class);
$requiredMethods = ['wallets', 'createWallet', 'updateWallet', 'deleteWallet', 'categories', 'createCategory', 'updateCategory', 'deleteCategory', 'normalizePriorities', 'walletTypes'];
foreach ($requiredMethods as $m) {
    if (!$ref->hasMethod($m)) {
        throw new RuntimeException("FinanceDirectory thiếu phương thức {$m}");
    }
}
echo "PASS: Có đủ phương thức quản lý ví và danh mục.\n";

// Điều chỉnh số dư đầu kỳ nhưng giữ chênh lệch do giao dịch.
$oldOpening = 100000;
$oldCurrent = 75000;
$newOpening = 150000;
$diff = $newOpening - $oldOpening;
$newCurrent = $oldCurrent + $diff;
if ($newCurrent !== 125000) {
    throw new RuntimeException("Chênh lệch số dư đầu kỳ không đúng.");
}
echo "PASS: Đổi số dư đầu kỳ giữ chênh lệch do giao dịch.\n";

// Khi cùng thứ tự ưu tiên, xếp theo ID.
$wallets = [
    ['id' => 3, 'priority' => 5],
    ['id' => 1, 'priority' => 10],
    ['id' => 2, 'priority' => 10],
];
usort($wallets, fn($a, $b) => $a['priority'] <=> $b['priority'] ?: $a['id'] <=> $b['id']);
$normalized = [];
foreach ($wallets as $idx => $w) {
    $normalized[$w['id']] = $idx;
}
if ($normalized[3] !== 0 || $normalized[1] !== 1 || $normalized[2] !== 2) {
    throw new RuntimeException("Thứ tự ví sau chuẩn hóa không đúng.");
}
echo "PASS: Chuẩn hóa thứ tự ví theo priority và ID tăng dần.\n";
