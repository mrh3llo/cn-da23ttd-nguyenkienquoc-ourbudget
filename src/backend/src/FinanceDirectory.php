<?php
declare(strict_types=1);

final class FinanceDirectory
{
    public function __construct(private PDO $pdo) {}

    public function wallets(int $userId, array $query): array
    {
        $sql = 'SELECT w.wallets_id::text AS id, w.wallets_name AS name,
                    w.walletcates_id::text AS category_id, c.walletcates_name AS category_name,
                    w.wallets_opening_balance::text AS opening_balance,
                    w.wallets_current_balance::text AS current_balance,
                    w.wallets_priority AS priority, (w.wallets_is_active = 1) AS is_active
             FROM public.wallets w
             JOIN public.wallet_categories c USING (walletcates_id)
             WHERE w.users_id = :owner
             ORDER BY w.wallets_is_active DESC, w.wallets_priority, w.wallets_id';
        $params = ['owner' => $userId];
        $sync = $query['sync'] ?? null;
        if ($sync === 'summary' || $sync === 'snapshot') {
            $stmt = $this->pdo->prepare($sql);
            $stmt->execute($params);
            return [$this->directorySnapshot($stmt->fetchAll(PDO::FETCH_ASSOC), $sync), []];
        }
        return $this->page($sql, $params, $query);
    }

    private function categoryPrefix(mixed $type): string
    {
        return match ($type) {
            'income' => 'income',
            'expense' => 'outcome',
            default => throw new ApiError(422, 'validation_failed', 'Chọn loại danh mục thu hoặc chi.'),
        };
    }

    public function categories(int $userId, array $query): array
    {
        $type = $query['type'] ?? null;
        $prefix = $this->categoryPrefix($type);
        $activeOnly = ($query['include_inactive'] ?? null) === '1' ? '' : 'is_active AND ';
        $sync = $query['sync'] ?? null;
        if ($sync === 'summary' || $sync === 'snapshot') {
            $stmt = $this->pdo->prepare(
                "SELECT count(*) AS count, md5(COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.sort_id)::text, '[]')) AS version"
                . ($sync === 'snapshot' ? ", COALESCE(jsonb_agg(to_jsonb(c) - 'sort_id' ORDER BY c.sort_id), '[]') AS items" : '')
                . " FROM (
                    SELECT {$prefix}_id AS sort_id, {$prefix}_id::text AS id,
                           {$prefix}_name AS name, {$prefix}_icon AS icon,
                           (users_id IS NULL) AS is_system
                    FROM public.{$prefix}_categories
                    WHERE {$activeOnly}(users_id IS NULL OR users_id = :owner)
                ) c"
            );
            $stmt->execute(['owner' => $userId]);
            $row = $stmt->fetch();
            $data = ['count' => (int)$row['count'], 'version' => $row['version']];
            if ($sync === 'snapshot') {
                $data['items'] = json_decode($row['items'], true, flags: JSON_THROW_ON_ERROR);
            }
            return [$data, []];
        }
        return $this->page(
            "SELECT {$prefix}_id::text AS id, {$prefix}_name AS name, {$prefix}_icon AS icon,
                    CAST(:type AS text) AS type, (users_id IS NULL) AS is_system
             FROM public.{$prefix}_categories
             WHERE {$activeOnly}(users_id IS NULL OR users_id = :owner) ORDER BY {$prefix}_id",
            ['type' => $type, 'owner' => $userId],
            $query
        );
    }

    public function walletTypes(array $query = []): array
    {
        $items = $this->pdo->query(
            'SELECT walletcates_id::text AS id, walletcates_name AS name
             FROM public.wallet_categories ORDER BY walletcates_id'
        )->fetchAll(PDO::FETCH_ASSOC);
        return $this->directorySnapshot($items, $query['sync'] ?? null);
    }

    private function directorySnapshot(array $items, mixed $sync): array
    {
        if ($sync !== 'summary' && $sync !== 'snapshot') {
            return ['items' => $items];
        }
        $data = [
            'count' => count($items),
            'version' => hash('sha256', json_encode($items, JSON_THROW_ON_ERROR)),
        ];
        if ($sync === 'snapshot') {
            $data['items'] = $items;
        }
        return $data;
    }

    public function createWallet(int $userId, array $input): array
    {
        $name = $this->name($input, 100);
        $type = $input['category_id'] ?? null;
        $balance = $input['opening_balance'] ?? null;
        if (!is_string($type) || !preg_match('/^[1-9][0-9]{0,18}$/D', $type)
            || filter_var($type, FILTER_VALIDATE_INT) === false
            || !is_string($balance) || !preg_match('/^-?(0|[1-9][0-9]{0,18})$/D', $balance)
            || filter_var($balance, FILTER_VALIDATE_INT) === false) {
            throw new ApiError(422, 'validation_failed', 'Loại ví hoặc số dư đầu kỳ không hợp lệ.');
        }
        $this->pdo->beginTransaction();
        try {
            // Serialize priority assignment, including when the account has no wallets.
            $this->lockWalletOrder($userId);
            $this->normalizePriorities($userId);
            $category = $this->pdo->prepare('SELECT 1 FROM public.wallet_categories WHERE walletcates_id = ? FOR KEY SHARE');
            $category->execute([$type]);
            if (!$category->fetchColumn()) {
                throw new ApiError(422, 'validation_failed', 'Loại ví không tồn tại.');
            }
            $next = $this->pdo->prepare(
                'SELECT COALESCE(MAX(wallets_priority) + 1, 0)
                 FROM public.wallets WHERE users_id = ? AND wallets_is_active = 1'
            );
            $next->execute([$userId]);
            $priority = (int)$next->fetchColumn();
            if ($priority > 32767) {
                throw new ApiError(409, 'conflict', 'Đã đạt giới hạn thứ tự ví.');
            }
            $insert = $this->pdo->prepare(
                'INSERT INTO public.wallets (users_id, walletcates_id, wallets_name,
                    wallets_opening_balance, wallets_current_balance, wallets_priority)
                 VALUES (?, ?, ?, ?, ?, ?) RETURNING wallets_id::text'
            );
            $insert->execute([$userId, $type, $name, $balance, $balance, $priority]);
            $id = $insert->fetchColumn();
            $this->pdo->commit();
            return ['id' => $id];
        } catch (Throwable $error) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $error;
        }
    }

    public function createCategory(int $userId, array $input): array
    {
        $prefix = $this->categoryPrefix($input['type'] ?? null);
        $name = $this->name($input, 150);
        $insert = $this->pdo->prepare(
            "INSERT INTO public.{$prefix}_categories ({$prefix}_name, users_id)
             VALUES (?, ?) RETURNING {$prefix}_id::text"
        );
        $insert->execute([$name, $userId]);
        return ['id' => $insert->fetchColumn()];
    }

    private function lockWalletOrder(int $userId): void
    {
        $stmt = $this->pdo->prepare('SELECT users_id FROM public.users WHERE users_id = ? FOR NO KEY UPDATE');
        $stmt->execute([$userId]);
        $this->pdo->exec('SET CONSTRAINTS public.wallets_active_priority_unique DEFERRED');
    }

    private function normalizePriorities(int $userId, ?int $walletId = null, int $priority = 0): void
    {
        $stmt = $this->pdo->prepare(
            'WITH active AS (
                 SELECT wallets_id, wallets_priority, wallets_id IS NOT DISTINCT FROM CAST(? AS integer) AS selected
                 FROM public.wallets WHERE users_id = ? AND wallets_is_active = 1
             ), ranked AS (
                 SELECT wallets_id, selected,
                     row_number() OVER (PARTITION BY selected ORDER BY wallets_priority, wallets_id) - 1 AS position
                 FROM active
             ), ordered AS (
                 SELECT wallets_id, CASE WHEN selected THEN CAST(? AS integer)
                     WHEN position >= ? THEN position + 1 ELSE position END AS priority
                 FROM ranked
             )
             UPDATE public.wallets w SET wallets_priority = o.priority
             FROM ordered o WHERE w.wallets_id = o.wallets_id AND w.wallets_priority <> o.priority'
        );
        $stmt->execute([$walletId, $userId, $priority, $walletId === null ? null : $priority]);
    }

    public function updateWallet(int $userId, array $input): array
    {
        $walletId = $input['id'] ?? null;
        if (!is_string($walletId) && !is_int($walletId)) {
            throw new ApiError(422, 'validation_failed', 'Thiếu định danh nguồn tiền.');
        }
        $walletIdStr = (string)$walletId;
        if (!preg_match('/^[1-9][0-9]{0,18}$/D', $walletIdStr)) {
            throw new ApiError(422, 'validation_failed', 'Định danh nguồn tiền không hợp lệ.');
        }
        $wId = (int)$walletIdStr;

        $this->pdo->beginTransaction();
        try {
            $this->lockWalletOrder($userId);
            $wStmt = $this->pdo->prepare(
                'SELECT w.wallets_id, w.wallets_name, w.walletcates_id, w.wallets_opening_balance,
                        w.wallets_current_balance, w.wallets_priority, w.wallets_is_active
                 FROM public.wallets w
                 WHERE w.wallets_id = ? AND w.users_id = ?
                 FOR UPDATE'
            );
            $wStmt->execute([$wId, $userId]);
            $wallet = $wStmt->fetch(PDO::FETCH_ASSOC);
            if (!$wallet) {
                throw new ApiError(404, 'not_found', 'Nguồn tiền không tồn tại.');
            }

            $fieldsToUpdate = [];
            $params = [];

            if (isset($input['name'])) {
                $name = $this->name($input, 100);
                $fieldsToUpdate[] = 'wallets_name = ?';
                $params[] = $name;
            }

            if (isset($input['category_id'])) {
                $type = (string)$input['category_id'];
                if (!preg_match('/^[1-9][0-9]{0,18}$/D', $type)) {
                    throw new ApiError(422, 'validation_failed', 'Loại nguồn tiền không hợp lệ.');
                }
                $cStmt = $this->pdo->prepare('SELECT 1 FROM public.wallet_categories WHERE walletcates_id = ? FOR KEY SHARE');
                $cStmt->execute([$type]);
                if (!$cStmt->fetchColumn()) {
                    throw new ApiError(422, 'validation_failed', 'Loại nguồn tiền không tồn tại.');
                }
                $fieldsToUpdate[] = 'walletcates_id = ?';
                $params[] = (int)$type;
            }

            if (isset($input['opening_balance'])) {
                $bal = (string)$input['opening_balance'];
                if (!preg_match('/^-?(0|[1-9][0-9]{0,18})$/D', $bal) || filter_var($bal, FILTER_VALIDATE_INT) === false) {
                    throw new ApiError(422, 'validation_failed', 'Số dư đầu kỳ không hợp lệ.');
                }
                $fieldsToUpdate[] = 'wallets_opening_balance = ?';
                $params[] = $bal;
                $fieldsToUpdate[] = 'wallets_current_balance = wallets_current_balance::numeric + CAST(? AS numeric) - wallets_opening_balance';
                $params[] = $bal;
            }

            $statusChanged = false;
            if (isset($input['is_active'])) {
                $isActive = $input['is_active'] ? 1 : 0;
                $fieldsToUpdate[] = 'wallets_is_active = ?';
                $params[] = $isActive;
                $statusChanged = true;
            }

            if (!empty($fieldsToUpdate)) {
                $params[] = $wId;
                $params[] = $userId;
                $upd = $this->pdo->prepare(
                    'UPDATE public.wallets SET ' . implode(', ', $fieldsToUpdate) . ' WHERE wallets_id = ? AND users_id = ?'
                );
                $upd->execute($params);
            }

            if (!empty($input['is_default'])) {
                $act = $this->pdo->prepare('UPDATE public.wallets SET wallets_is_active = 1 WHERE wallets_id = ? AND users_id = ?');
                $act->execute([$wId, $userId]);

                $this->normalizePriorities($userId, $wId);
            } elseif (array_key_exists('priority', $input)) {
                $priority = $input['priority'];
                $count = $this->pdo->prepare('SELECT count(*) FROM public.wallets WHERE users_id = ? AND wallets_is_active = 1');
                $count->execute([$userId]);
                if (!is_int($priority) || $priority < 0 || $priority >= (int)$count->fetchColumn()
                    || (int)($isActive ?? $wallet['wallets_is_active']) !== 1) {
                    throw new ApiError(422, 'validation_failed', 'Chọn vị trí hợp lệ cho ví đang hoạt động.');
                }
                $this->normalizePriorities($userId, $wId, $priority);
            } elseif ($statusChanged) {
                $this->normalizePriorities($userId);
            }

            $this->pdo->commit();

            $resStmt = $this->pdo->prepare(
                'SELECT w.wallets_id::text AS id, w.wallets_name AS name,
                        w.walletcates_id::text AS category_id, c.walletcates_name AS category_name,
                        w.wallets_opening_balance::text AS opening_balance,
                        w.wallets_current_balance::text AS current_balance,
                        w.wallets_priority AS priority, (w.wallets_is_active = 1) AS is_active
                 FROM public.wallets w
                 JOIN public.wallet_categories c USING (walletcates_id)
                 WHERE w.wallets_id = ? AND w.users_id = ?'
            );
            $resStmt->execute([$wId, $userId]);
            return $resStmt->fetch(PDO::FETCH_ASSOC);
        } catch (Throwable $e) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $e;
        }
    }

    public function deleteWallet(int $userId, mixed $walletId): array
    {
        if (!is_string($walletId) && !is_int($walletId)) {
            throw new ApiError(422, 'validation_failed', 'Thiếu định danh nguồn tiền.');
        }
        $walletIdStr = (string)$walletId;
        if (!preg_match('/^[1-9][0-9]{0,18}$/D', $walletIdStr)) {
            throw new ApiError(422, 'validation_failed', 'Định danh nguồn tiền không hợp lệ.');
        }
        $wId = (int)$walletIdStr;

        $this->pdo->beginTransaction();
        try {
            $this->lockWalletOrder($userId);
            $wStmt = $this->pdo->prepare(
                'SELECT wallets_id, wallets_priority, wallets_is_active
                 FROM public.wallets
                 WHERE wallets_id = ? AND users_id = ?
                 FOR UPDATE'
            );
            $wStmt->execute([$wId, $userId]);
            $wallet = $wStmt->fetch(PDO::FETCH_ASSOC);
            if (!$wallet) {
                throw new ApiError(404, 'not_found', 'Nguồn tiền không tồn tại.');
            }

            $txStmt = $this->pdo->prepare(
                'SELECT COUNT(*) FROM public.transactions WHERE wallets_id = ? OR destination_wallet_id = ?'
            );
            $txStmt->execute([$wId, $wId]);
            $hasTx = (int)$txStmt->fetchColumn() > 0;

            if ($hasTx) {
                $deact = $this->pdo->prepare(
                    'UPDATE public.wallets SET wallets_is_active = 0 WHERE wallets_id = ? AND users_id = ?'
                );
                $deact->execute([$wId, $userId]);
                $this->normalizePriorities($userId);
                $this->pdo->commit();
                return ['deleted' => true, 'deactivated' => true, 'id' => $walletIdStr];
            }

            $del = $this->pdo->prepare('DELETE FROM public.wallets WHERE wallets_id = ? AND users_id = ?');
            $del->execute([$wId, $userId]);
            $this->normalizePriorities($userId);
            $this->pdo->commit();
            return ['deleted' => true, 'deactivated' => false, 'id' => $walletIdStr];
        } catch (Throwable $e) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $e;
        }
    }

    public function updateCategory(int $userId, array $input): array
    {
        $catId = $input['id'] ?? null;
        if (!is_string($catId) && !is_int($catId)) {
            throw new ApiError(422, 'validation_failed', 'Thiếu định danh danh mục.');
        }
        $catIdStr = (string)$catId;
        if (!preg_match('/^[1-9][0-9]{0,18}$/D', $catIdStr)) {
            throw new ApiError(422, 'validation_failed', 'Định danh danh mục không hợp lệ.');
        }
        $prefix = $this->categoryPrefix($input['type'] ?? null);
        $name = $this->name($input, 150);

        $stmt = $this->pdo->prepare("SELECT users_id FROM public.{$prefix}_categories WHERE {$prefix}_id = ?");
        $stmt->execute([(int)$catIdStr]);
        $owner = $stmt->fetchColumn();
        if ($owner === false) {
            throw new ApiError(404, 'not_found', 'Danh mục không tồn tại.');
        }
        if ($owner === null) {
            throw new ApiError(403, 'forbidden', 'Không thể sửa danh mục hệ thống.');
        }
        if ((int)$owner !== $userId) {
            throw new ApiError(404, 'not_found', 'Danh mục không tồn tại.');
        }

        $icon = isset($input['icon']) && is_string($input['icon']) ? trim($input['icon']) : null;
        if ($icon !== null && (strlen($icon) > 150 || str_contains($icon, "\0"))) {
            throw new ApiError(422, 'validation_failed', 'Biểu tượng không hợp lệ.');
        }

        if ($icon !== null) {
            $upd = $this->pdo->prepare("UPDATE public.{$prefix}_categories SET {$prefix}_name = ?, {$prefix}_icon = ? WHERE {$prefix}_id = ? AND users_id = ?");
            $upd->execute([$name, $icon, (int)$catIdStr, $userId]);
        } else {
            $upd = $this->pdo->prepare("UPDATE public.{$prefix}_categories SET {$prefix}_name = ? WHERE {$prefix}_id = ? AND users_id = ?");
            $upd->execute([$name, (int)$catIdStr, $userId]);
        }

        return ['id' => $catIdStr, 'name' => $name, 'type' => $input['type'], 'is_system' => false];
    }

    public function deleteCategory(int $userId, array $input): array
    {
        $id = $this->positiveInteger($input['id'] ?? null, PHP_INT_MAX, 'id');
        $prefix = $this->categoryPrefix($input['type'] ?? null);

        $this->pdo->beginTransaction();
        try {
            $stmt = $this->pdo->prepare(
                "SELECT users_id FROM public.{$prefix}_categories
                 WHERE {$prefix}_id = ? AND is_active FOR UPDATE"
            );
            $stmt->execute([$id]);
            $owner = $stmt->fetchColumn();
            if ($owner === false || ($owner !== null && (int)$owner !== $userId)) {
                throw new ApiError(404, 'not_found', 'Danh mục không tồn tại.');
            }
            if ($owner === null) {
                throw new ApiError(403, 'forbidden', 'Không thể xóa danh mục hệ thống.');
            }

            $references = $this->pdo->prepare(
                "SELECT EXISTS (SELECT 1 FROM public.transactions WHERE {$prefix}_id = ?)
                      OR EXISTS (SELECT 1 FROM public.budgets WHERE {$prefix}_id = ?)"
            );
            $references->execute([$id, $id]);
            $referenced = (bool)$references->fetchColumn();
            $sql = $referenced
                ? "UPDATE public.{$prefix}_categories SET is_active = false"
                : "DELETE FROM public.{$prefix}_categories";
            $stmt = $this->pdo->prepare($sql . " WHERE {$prefix}_id = ? AND users_id = ?");
            $stmt->execute([$id, $userId]);
            $this->pdo->commit();
            return ['deleted' => true, 'deactivated' => $referenced, 'id' => (string)$id];
        } catch (Throwable $error) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $error;
        }
    }

    public function transactions(int $userId, array $query): array
    {
        $params = ['owner' => $userId];
        $where = ['t.users_id = :owner'];

        if (isset($query['wallet_id'])) {
            $wId = $this->positiveInteger($query['wallet_id'], PHP_INT_MAX, 'wallet_id');
            $where[] = '(t.wallets_id = :w_id OR t.destination_wallet_id = :w_id)';
            $params['w_id'] = $wId;
        }

        $type = $query['type'] ?? null;
        if ($type === 'income') {
            $where[] = 't.income_id IS NOT NULL';
        } elseif ($type === 'expense') {
            $where[] = 't.outcome_id IS NOT NULL';
        } elseif ($type === 'transfer') {
            $where[] = 't.destination_wallet_id IS NOT NULL';
        }

        if ($type !== null && !in_array($type, ['income', 'expense', 'transfer'], true)) {
            throw new ApiError(422, 'validation_failed', 'Loại giao dịch không hợp lệ.');
        }
        if (isset($query['category_id'])) {
            $prefix = $this->categoryPrefix($type);
            $where[] = "t.{$prefix}_id = :category_id";
            $params['category_id'] = $this->positiveInteger($query['category_id'], PHP_INT_MAX, 'category_id');
        }

        foreach (['start_date' => '>= CAST(:start_date AS date)', 'end_date' => "< CAST(:end_date AS date) + INTERVAL '1 day'"] as $field => $condition) {
            if (!isset($query[$field])) {
                continue;
            }
            $date = $query[$field];
            if (!is_string($date) || !preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D', $date, $parts)
                || !checkdate((int)$parts[2], (int)$parts[3], (int)$parts[1])) {
                throw new ApiError(422, 'validation_failed', 'Ngày lọc không hợp lệ.');
            }
            $where[] = 't.transactions_occured_at ' . $condition;
            $params[$field] = $date;
        }
        if (isset($params['start_date'], $params['end_date']) && $params['start_date'] > $params['end_date']) {
            throw new ApiError(422, 'validation_failed', 'Khoảng ngày không hợp lệ.');
        }

        if (isset($query['search'])) {
            if (!is_string($query['search']) || str_contains($query['search'], "\0")) {
                throw new ApiError(422, 'validation_failed', 'Từ khóa tìm kiếm không hợp lệ.');
            }
            $search = trim($query['search']);
            if ($search !== '') {
                $where[] = '(t.transactions_note ILIKE :search OR i.income_name ILIKE :search OR o.outcome_name ILIKE :search)';
                $params['search'] = '%' . $search . '%';
            }
        }

        $sortColumn = ($query['sort'] ?? null) === 'created_at'
            ? 'transactions_created_time' : 'transactions_occured_at';
        $sql = 'SELECT t.transactions_id::text AS id,
                       t.wallets_id::text AS wallet_id,
                       w.wallets_name AS wallet_name,
                       t.destination_wallet_id::text AS destination_wallet_id,
                       dw.wallets_name AS destination_wallet_name,
                       COALESCE(i.income_name, o.outcome_name, \'Chuyển ví\') AS category,
                       COALESCE(t.income_id::text, t.outcome_id::text) AS category_id,
                       CASE WHEN t.income_id IS NOT NULL THEN \'income\'
                            WHEN t.outcome_id IS NOT NULL THEN \'expense\' ELSE \'transfer\' END AS type,
                       t.transactions_amount::text AS amount,
                       COALESCE(t.transactions_note, \'\') AS note,
                       to_char(t.transactions_occured_at, \'YYYY-MM-DD"T"HH24:MI:SS+07:00\') AS occurred_at,
                       to_char(t.transactions_created_time, \'YYYY-MM-DD"T"HH24:MI:SS+07:00\') AS created_at
                FROM public.transactions t
                JOIN public.wallets w ON w.wallets_id = t.wallets_id
                LEFT JOIN public.wallets dw ON dw.wallets_id = t.destination_wallet_id
                LEFT JOIN public.income_categories i ON i.income_id = t.income_id
                LEFT JOIN public.outcome_categories o ON o.outcome_id = t.outcome_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY t.' . $sortColumn . ' DESC, t.transactions_id DESC';

        return $this->page($sql, $params, $query);
    }

    public function report(int $userId, array $query): array
    {
        $params = ['owner' => $userId];
        foreach (['start_date', 'end_date'] as $field) {
            $date = $query[$field] ?? null;
            if (!is_string($date) || !preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D', $date, $parts)
                || !checkdate((int)$parts[2], (int)$parts[3], (int)$parts[1])) {
                throw new ApiError(422, 'validation_failed', 'Ngày báo cáo không hợp lệ.');
            }
            $params[$field] = $date;
        }
        $start = new DateTimeImmutable($params['start_date']);
        $end = new DateTimeImmutable($params['end_date']);
        if ($end < $start || $start->diff($end)->days > 365) {
            throw new ApiError(422, 'validation_failed', 'Chọn kỳ báo cáo tối đa 366 ngày.');
        }
        $walletFilter = '';
        if (isset($query['wallet_id'])) {
            $params['wallet_id'] = $this->positiveInteger($query['wallet_id'], 2147483647, 'wallet_id');
            $walletFilter = 'AND t.wallets_id = :wallet_id';
        }
        $stmt = $this->pdo->prepare(
            "WITH period AS (
                 SELECT CAST(:start_date AS date) AS starts, CAST(:end_date AS date) AS ends
             ), entries AS (
                 SELECT t.outcome_id, t.transactions_occured_at,
                        GREATEST(t.transactions_amount::numeric, 0) AS income,
                        GREATEST(-(t.transactions_amount::numeric), 0) AS expense
                 FROM public.transactions t CROSS JOIN period p
                 WHERE t.users_id = :owner AND t.destination_wallet_id IS NULL
                     AND t.transactions_occured_at >= p.starts::timestamp
                     AND t.transactions_occured_at < p.ends::timestamp + INTERVAL '1 day'
                     {$walletFilter}
             ), category_totals AS (
                 SELECT outcome_id, SUM(expense) AS expense FROM entries
                 WHERE outcome_id IS NOT NULL GROUP BY outcome_id
             ), weekly_totals AS (
                 SELECT date_trunc('week', transactions_occured_at) AS monday,
                        SUM(income) AS income, SUM(expense) AS expense
                 FROM entries GROUP BY 1
             )
             SELECT jsonb_build_object(
                 'income', COALESCE(SUM(income), 0)::text,
                 'expense', COALESCE(SUM(expense), 0)::text,
                 'has_transactions', COUNT(*) > 0,
                 'categories', COALESCE((
                     SELECT jsonb_agg(jsonb_build_object(
                         'id', c.outcome_id::text, 'name', c.outcome_name, 'expense', totals.expense::text
                     ) ORDER BY totals.expense DESC, c.outcome_id)
                     FROM category_totals totals JOIN public.outcome_categories c USING (outcome_id)
                 ), '[]'::jsonb),
                 'weeks', (
                     SELECT jsonb_agg(jsonb_build_object(
                         'week_start', to_char(week.monday, 'YYYY-MM-DD'),
                         'income', COALESCE(totals.income, 0)::text,
                         'expense', COALESCE(totals.expense, 0)::text
                     ) ORDER BY week.monday)
                     FROM period p CROSS JOIN LATERAL generate_series(
                         date_trunc('week', p.starts::timestamp),
                         date_trunc('week', p.ends::timestamp), INTERVAL '1 week'
                     ) week(monday)
                     LEFT JOIN weekly_totals totals USING (monday)
                 )
             ) FROM entries"
        );
        $stmt->execute($params);
        return json_decode($stmt->fetchColumn(), true, flags: JSON_THROW_ON_ERROR);
    }

    public function budgets(int $userId, array $query): array
    {
        return $this->page(
            $this->budgetSelect() . ' ORDER BY is_current DESC, (b.outcome_id IS NULL) DESC,
                 b.end_date ASC, b.start_date DESC, b.budgets_id ASC',
            ['owner' => $userId],
            $query
        );
    }

    public function budget(int $userId, mixed $id): array
    {
        $id = $this->positiveInteger(is_int($id) ? (string)$id : $id, 2147483647, 'id');
        $stmt = $this->pdo->prepare($this->budgetSelect() . ' AND b.budgets_id = :id');
        $stmt->execute(['owner' => $userId, 'id' => $id]);
        return $stmt->fetch() ?: throw new ApiError(404, 'not_found', 'Ngân sách không tồn tại.');
    }

    private function budgetSelect(): string
    {
        return "SELECT b.budgets_id::text AS id, b.outcome_id::text AS category_id,
                    COALESCE(c.outcome_name, 'Tổng chi tiêu') AS name,
                    b.budgets_period AS period, b.period_type,
                    to_char(b.start_date, 'YYYY-MM-DD') AS start_date,
                    to_char(b.end_date, 'YYYY-MM-DD') AS end_date,
                    b.budgets_amount_limit::text AS amount_limit,
                    usage.spent::text AS spent,
                    div(usage.spent * 100, b.budgets_amount_limit)::text AS usage_percentage,
                    (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
                        BETWEEN b.start_date AND b.end_date AS is_current
             FROM public.budgets b
             LEFT JOIN public.outcome_categories c ON c.outcome_id = b.outcome_id
                 AND (c.users_id IS NULL OR c.users_id = b.users_id)
             CROSS JOIN LATERAL (
                 SELECT COALESCE(SUM(-(t.transactions_amount::numeric)), 0) AS spent
                 FROM public.transactions t
                 WHERE t.users_id = b.users_id AND t.outcome_id IS NOT NULL
                     AND t.destination_wallet_id IS NULL AND t.transactions_amount < 0
                     AND t.transactions_occured_at >= b.start_date::timestamp
                     AND t.transactions_occured_at < b.end_date::timestamp + INTERVAL '1 day'
                     AND (b.outcome_id IS NULL OR t.outcome_id = b.outcome_id)
             ) usage
             WHERE b.users_id = :owner AND b.income_id IS NULL
                 AND (b.outcome_id IS NULL OR c.outcome_id IS NOT NULL)";
    }

    public function createBudget(int $userId, array $input): array
    {
        $values = $this->budgetValues($userId, $input);
        $stmt = $this->pdo->prepare(
            'INSERT INTO public.budgets (users_id, outcome_id, budgets_amount_limit,
                budgets_period, period_type, budgets_start, budgets_end)
             VALUES (?, ?, ?, ?, ?, ?, ?) RETURNING budgets_id::text'
        );
        $stmt->execute([$userId, ...$values]);
        return $this->budget($userId, $stmt->fetchColumn());
    }

    public function updateBudget(int $userId, mixed $id, array $input): array
    {
        $id = $this->positiveInteger(is_int($id) ? (string)$id : $id, 2147483647, 'id');
        $this->pdo->beginTransaction();
        try {
            $lock = $this->pdo->prepare('SELECT 1 FROM public.budgets
                WHERE budgets_id = ? AND users_id = ? AND income_id IS NULL FOR UPDATE');
            $lock->execute([$id, $userId]);
            if (!$lock->fetchColumn()) {
                throw new ApiError(404, 'not_found', 'Ngân sách không tồn tại.');
            }
            $current = $this->budget($userId, $id);
            $keepRange = !array_key_exists('period_type', $input) && !array_key_exists('period', $input);
            $defaults = $current;
            if (!$keepRange) {
                unset($defaults['period_type'], $defaults['start_date'], $defaults['end_date']);
            } elseif ($current['period_type'] !== 'custom') {
                unset($input['start_date'], $input['end_date']);
            }
            $values = $this->budgetValues($userId, $input + $defaults, $current, $keepRange);
            $stmt = $this->pdo->prepare(
                'UPDATE public.budgets SET outcome_id = ?, budgets_amount_limit = ?,
                    budgets_period = ?, period_type = ?, budgets_start = ?, budgets_end = ?
                 WHERE budgets_id = ? AND users_id = ?'
            );
            $stmt->execute([...$values, $id, $userId]);
            $result = $this->budget($userId, $id);
            $this->pdo->commit();
            return $result;
        } catch (Throwable $error) {
            $this->pdo->rollBack();
            throw $error;
        }
    }

    private function budgetValues(int $userId, array $input, ?array $current = null, bool $keepRange = false): array
    {
        $limit = $input['amount_limit'] ?? null;
        $legacy = $input['period'] ?? null;
        $start = $input['start_date'] ?? null;
        $end = $input['end_date'] ?? null;
        $category = $input['category_id'] ?? null;
        if (!is_string($limit) || !preg_match('/^[1-9][0-9]{0,18}$/D', $limit)) {
            throw new ApiError(422, 'validation_failed', 'Hạn mức phải là số nguyên dương có tối đa 19 chữ số.');
        }
        $legacyTypes = ['WEEK' => 'weekly', 'MONTH' => 'monthly', 'YEAR' => 'custom'];
        if (array_key_exists('period_type', $input)) {
            $period = $input['period_type'];
            if (!in_array($period, ['daily', 'weekly', 'monthly', 'custom'], true)) {
                throw new ApiError(422, 'validation_failed', 'Chọn kỳ ngân sách theo ngày, theo tuần, theo tháng hoặc tùy chọn.');
            }
            if (!$keepRange) $legacy = $period === 'weekly' ? 'WEEK' : 'MONTH';
        } else {
            if (!is_string($legacy) || !isset($legacyTypes[$legacy])) {
                throw new ApiError(422, 'validation_failed', 'Kỳ ngân sách không hợp lệ.');
            }
            $period = $legacyTypes[$legacy];
            $keepRange = true;
        }
        if ($period === 'custom' || $keepRange) {
            $isDate = fn (mixed $value): bool => is_string($value)
                && preg_match('/^([0-9]{4})-([0-9]{2})-([0-9]{2})$/D', $value, $m)
                && checkdate((int)$m[2], (int)$m[3], (int)$m[1]);
            if (!$isDate($start) || !$isDate($end)) {
                throw new ApiError(422, 'validation_failed', 'Nhập ngày bắt đầu và ngày kết thúc hợp lệ theo dạng YYYY-MM-DD.');
            }
            if ($end < $start) {
                throw new ApiError(422, 'validation_failed', 'Ngày kết thúc không được trước ngày bắt đầu.');
            }
        } else {
            $today = new DateTimeImmutable('today', new DateTimeZone('Asia/Ho_Chi_Minh'));
            [$first, $last] = match ($period) {
                'daily' => [$today, $today],
                'weekly' => [$today->modify('monday this week'), $today->modify('sunday this week')],
                'monthly' => [$today->modify('first day of this month'), $today->modify('last day of this month')],
            };
            $start = $first->format('Y-m-d');
            $end = $last->format('Y-m-d');
        }
        if ($category !== null && $category !== ($current['category_id'] ?? null)) {
            $this->positiveInteger($category, PHP_INT_MAX, 'category_id');
            $stmt = $this->pdo->prepare(
                'SELECT 1 FROM public.outcome_categories
                 WHERE outcome_id = ? AND is_active AND (users_id IS NULL OR users_id = ?)'
            );
            $stmt->execute([$category, $userId]);
            if (!$stmt->fetchColumn()) {
                throw new ApiError(422, 'validation_failed', 'Danh mục ngân sách không tồn tại.');
            }
        }
        return [$category, $limit, $legacy, $period, $start, $end];
    }

    public function deleteBudget(int $userId, mixed $budgetId): array
    {
        if (!is_string($budgetId) && !is_int($budgetId)) {
            throw new ApiError(422, 'validation_failed', 'Thiếu định danh ngân sách.');
        }
        $id = (string)$budgetId;
        if (!preg_match('/^[1-9][0-9]{0,18}$/D', $id)) {
            throw new ApiError(422, 'validation_failed', 'Định danh ngân sách không hợp lệ.');
        }
        $stmt = $this->pdo->prepare(
            'DELETE FROM public.budgets WHERE budgets_id = ? AND users_id = ?'
        );
        $stmt->execute([(int)$id, $userId]);
        if ($stmt->rowCount() === 0) {
            throw new ApiError(404, 'not_found', 'Ngân sách không tồn tại.');
        }
        return ['deleted' => true, 'id' => $id];
    }

    public function createTransaction(int $userId, array $input, ?string $idempotencyKey = null, bool $transfer = false): array
    {
        if (($transfer && $idempotencyKey === null)
            || ($idempotencyKey !== null && !preg_match('/^[ -~]{1,128}$/D', $idempotencyKey))) {
            throw new ApiError(422, 'validation_failed', 'Idempotency-Key không hợp lệ.');
        }

        $this->pdo->beginTransaction();
        try {
            if ($idempotencyKey !== null) {
                $lock = $this->pdo->prepare('SELECT pg_advisory_xact_lock(hashtextextended(?, 0))');
                $lock->execute(["ourbudget:transaction:{$userId}:{$idempotencyKey}"]);
                $canonical = $input;
                ksort($canonical);
                $requestHash = hash('sha256', ($transfer ? 'transfer:' : '') . json_encode($canonical, JSON_THROW_ON_ERROR));
                $stmt = $this->pdo->prepare(
                    'SELECT transactions_request_hash AS request_hash, transactions_create_response AS response
                     FROM public.transactions WHERE users_id = ? AND transactions_idempotency_key = ?'
                );
                $stmt->execute([$userId, $idempotencyKey]);
                $stored = $stmt->fetch(PDO::FETCH_ASSOC);
                if ($stored !== false) {
                    $response = $this->replayTransaction($userId, $stored, $requestHash);
                    $this->pdo->commit();
                    return $response;
                }

                // Preserve previously acknowledged keys during migration from local storage.
                $legacy = config()['runtime_directory'] . '/idempotency/'
                    . hash('sha256', $userId . ':' . $idempotencyKey) . '.json';
                if (!$transfer && is_file($legacy)) {
                    $stored = json_decode(file_get_contents($legacy) ?: '', true);
                    if (!isset($stored['request_hash'], $stored['response'])) {
                        throw new ApiError(503, 'service_unavailable', 'Chưa xác định được kết quả giao dịch cũ.');
                    }
                    $stored['response'] = json_encode($stored['response'], JSON_THROW_ON_ERROR);
                    $response = $this->replayTransaction(
                        $userId, $stored, hash('sha256', json_encode($input, JSON_THROW_ON_ERROR))
                    );
                    $this->storeTransactionResponse($userId, $idempotencyKey, $requestHash, $response);
                    $this->pdo->commit();
                    return $response;
                }
            }

            $walletId = $this->positiveInteger($input['wallet_id'] ?? null, PHP_INT_MAX, 'wallet_id');
            $amount = $input['amount'] ?? null;
            if (!is_string($amount) || !preg_match('/^-?[1-9][0-9]{0,18}$/D', $amount)
                || filter_var($amount, FILTER_VALIDATE_INT) === false) {
                throw new ApiError(422, 'validation_failed', 'Số tiền phải là chuỗi số nguyên khác 0.');
            }
            $type = $transfer ? 'transfer' : ($input['type'] ?? ($amount[0] === '-' ? 'expense' : 'income'));
            $prefix = $transfer ? null : $this->categoryPrefix($type);
            if (($amount[0] === '-') !== ($type === 'expense')) {
                throw new ApiError(422, 'validation_failed', 'Dấu số tiền không khớp loại giao dịch.');
            }
            $destination = $transfer
                ? $this->positiveInteger($input['destination_wallet_id'] ?? null, PHP_INT_MAX, 'destination_wallet_id')
                : null;
            if ($transfer && $destination === $walletId) {
                throw new ApiError(422, 'validation_failed', 'Chọn hai nguồn tiền khác nhau.');
            }
            $categoryId = !$transfer && isset($input['category_id'])
                ? $this->positiveInteger($input['category_id'], PHP_INT_MAX, 'category_id')
                : null;
            $category = $input['category'] ?? null;
            if (!$transfer && $categoryId === null && (!is_string($category) || trim($category) === '')) {
                throw new ApiError(422, 'validation_failed', 'Vui lòng chọn danh mục.');
            }

            $occurredAt = $input['occurred_at'] ?? null;
            $timezone = new DateTimeZone('Asia/Ho_Chi_Minh');
            try {
                if ($occurredAt !== null && (!is_string($occurredAt)
                    || !preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/D', $occurredAt))) {
                    throw new InvalidArgumentException();
                }
                $date = new DateTimeImmutable($occurredAt ?? 'now', $timezone);
                if (DateTimeImmutable::getLastErrors() !== false) {
                    throw new InvalidArgumentException();
                }
                $date = $date->setTimezone($timezone);
            } catch (Throwable) {
                throw new ApiError(422, 'validation_failed', 'Thời gian giao dịch không hợp lệ.');
            }
            $note = $input['note'] ?? '';
            if (!is_string($note) || preg_match_all('/./us', $note) > 500 || str_contains($note, "\0")) {
                throw new ApiError(422, 'validation_failed', 'Ghi chú tối đa 500 ký tự.');
            }
            $note = trim($note);

            $wallet = $this->pdo->prepare(
                'SELECT wallets_id, wallets_name FROM public.wallets WHERE wallets_id IN (?, ?) AND users_id = ?
                    AND wallets_is_active = 1 ORDER BY wallets_id FOR UPDATE'
            );
            $wallet->execute([$walletId, $destination ?? $walletId, $userId]);
            $walletNames = $wallet->fetchAll(PDO::FETCH_KEY_PAIR);
            if (count($walletNames) !== ($transfer ? 2 : 1)) {
                throw new ApiError(422, 'validation_failed', 'Nguồn tiền không tồn tại hoặc đã ngừng hoạt động.');
            }
            $walletName = $walletNames[$walletId];

            $chosen = ['id' => null, 'name' => 'Chuyển ví'];
            if (!$transfer) {
            $selector = $categoryId === null
                ? "lower({$prefix}_name) = lower(?)"
                : "{$prefix}_id = ?";
            $categoryStmt = $this->pdo->prepare(
                "SELECT {$prefix}_id::text AS id, {$prefix}_name AS name
                 FROM public.{$prefix}_categories
                 WHERE {$selector} AND is_active AND (users_id IS NULL OR users_id = ?)
                 ORDER BY users_id NULLS LAST, {$prefix}_id LIMIT 1 FOR SHARE"
            );
            $categoryStmt->execute([$categoryId ?? trim($category), $userId]);
            $chosen = $categoryStmt->fetch(PDO::FETCH_ASSOC);
            if ($chosen === false) {
                throw new ApiError(422, 'validation_failed', 'Danh mục không tồn tại hoặc đã ngừng hoạt động.');
            }
            }
            $balance = $this->pdo->prepare(
                'UPDATE public.wallets SET wallets_current_balance = wallets_current_balance + CAST(? AS bigint)
             WHERE wallets_id = ? AND users_id = ?
               AND (CAST(? AS bigint) >= 0 OR wallets_current_balance::numeric + CAST(? AS bigint) >= 0)
             RETURNING wallets_current_balance::text'
            );
        $delta = $transfer ? '-' . $amount : $amount;
        $balance->execute([$delta, $walletId, $userId, $delta, $delta]);
            $newBalance = $balance->fetchColumn();
        if ($newBalance === false) {
            throw new ApiError(422, 'insufficient_balance', 'Số dư ví không đủ.');
        }
            if ($transfer) {
            $balance->execute([$amount, $destination, $userId, $amount, $amount]);
                $destinationBalance = $balance->fetchColumn();
            }
            $transaction = $this->pdo->prepare(
                'INSERT INTO public.transactions (users_id, wallets_id, destination_wallet_id, income_id, outcome_id,
                        transactions_amount, transactions_occured_at, transactions_note)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?) RETURNING transactions_id::text'
            );
            $transaction->execute([
                $userId, $walletId, $destination,
                $type === 'income' ? $chosen['id'] : null,
                $type === 'expense' ? $chosen['id'] : null,
                $amount, $date->format('Y-m-d H:i:s'), $note,
            ]);
            $txId = $transaction->fetchColumn();
            $response = [
                'id' => $txId,
                'wallet_id' => (string)$walletId,
                'wallet_name' => $walletName,
                'type' => $type,
                'category' => $chosen['name'],
                'category_id' => $chosen['id'],
                'amount' => $amount,
                'occurred_at' => $date->format(DateTime::ATOM),
                'note' => $note,
                'wallet_current_balance' => $newBalance,
            ];
            if ($transfer) {
                $response['destination_wallet_id'] = (string)$destination;
                $response['destination_wallet_name'] = $walletNames[$destination];
                $response['destination_wallet_current_balance'] = $destinationBalance;
            }
            if ($idempotencyKey !== null) {
                $this->storeTransactionResponse($userId, $idempotencyKey, $requestHash, $response);
            }
            $this->pdo->commit();
        } catch (Throwable $error) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            if ($error instanceof PDOException && (string)$error->getCode() === '22003') {
                throw new ApiError(422, 'validation_failed', 'Số dư vượt giới hạn lưu trữ.');
            }
            throw $error;
        }

        if (!$transfer) try {
            MailQueue::enqueue($this->pdo, $userId, 'tx_' . $txId, 'transaction.created', [
                'transaction_id' => $txId,
                'amount' => $amount,
                'wallet_name' => $walletName,
                'category' => $chosen['name'],
            ]);
        } catch (Throwable) {}
        return $response;
    }

    private function replayTransaction(int $userId, array $stored, string $requestHash): array
    {
        if (!hash_equals($stored['request_hash'], $requestHash)) {
            throw new ApiError(409, 'conflict', 'Khóa Idempotency-Key đã được sử dụng với nội dung khác.');
        }
        $response = json_decode($stored['response'], true, flags: JSON_THROW_ON_ERROR);
        $stmt = $this->pdo->prepare(
            'SELECT wallets_id, wallets_current_balance::text FROM public.wallets
             WHERE wallets_id IN (?, ?) AND users_id = ?'
        );
        $stmt->execute([$response['wallet_id'], $response['destination_wallet_id'] ?? $response['wallet_id'], $userId]);
        $balances = $stmt->fetchAll(PDO::FETCH_KEY_PAIR);
        foreach (['wallet', 'destination_wallet'] as $field) {
            $id = $response[$field . '_id'] ?? null;
            if ($id !== null && isset($balances[$id])) {
                $response[$field . '_current_balance'] = $balances[$id];
            }
        }
        return $response;
    }

    private function storeTransactionResponse(int $userId, string $key, string $hash, array $response): void
    {
        $stmt = $this->pdo->prepare(
            'UPDATE public.transactions SET transactions_idempotency_key = ?, transactions_request_hash = ?,
                transactions_create_response = ?
             WHERE users_id = ? AND transactions_id = ?'
        );
        $stmt->execute([$key, $hash, json_encode($response, JSON_THROW_ON_ERROR), $userId, $response['id']]);
    }

    private function name(array $input, int $max): string
    {
        $name = is_string($input['name'] ?? null) ? trim($input['name']) : '';
        if ($name === '' || preg_match_all('/./us', $name) > $max || str_contains($name, "\0")) {
            throw new ApiError(422, 'validation_failed', "Tên phải có từ 1 đến {$max} ký tự.");
        }
        return $name;
    }

    private function page(string $sql, array $params, array $query): array
    {
        $page = $this->positiveInteger($query['page'] ?? '1', PHP_INT_MAX, 'page');
        $size = $this->positiveInteger($query['page_size'] ?? '20', 100, 'page_size');
        if ($page - 1 > intdiv(PHP_INT_MAX, $size)) {
            throw new ApiError(422, 'validation_failed', 'Giá trị page vượt giới hạn.');
        }
        $statement = $this->pdo->prepare($sql . ' LIMIT :limit OFFSET :offset');
        foreach ($params + ['limit' => $size + 1, 'offset' => ($page - 1) * $size] as $name => $value) {
            $statement->bindValue(':' . $name, $value, is_int($value) ? PDO::PARAM_INT : PDO::PARAM_STR);
        }
        $statement->execute();
        $rows = $statement->fetchAll(PDO::FETCH_ASSOC);
        $more = count($rows) > $size;
        if ($more) {
            array_pop($rows);
        }
        return [$rows, ['page' => $page, 'page_size' => $size, 'has_more' => $more]];
    }

    private function positiveInteger(mixed $value, int $max, string $field): int
    {
        if (is_string($value) && preg_match('/^[1-9][0-9]*$/D', $value)
            && ($number = filter_var($value, FILTER_VALIDATE_INT, ['options' => ['max_range' => $max]])) !== false) {
            return $number;
        }
        throw new ApiError(422, 'validation_failed', "Giá trị {$field} không hợp lệ.");
    }
}
