# Backend Database References

## Query optimization

### Ugly OR conditions

`OR` condition might lead to inefficient query plans and slow performance so **MUST** avoid using it if possible. Consider replacing with:

- `IN` clause: in case of multiple equality checks on the same column.
- `UNION` operator: in case of multiple conditions on different columns.

```sql
-- Bad: using OR
SELECT * FROM users WHERE status = 'active' OR status = 'pending' OR status = 'suspended';

-- Good: use IN
SELECT * FROM users WHERE status IN ('active', 'pending', 'suspended');

-- Bad: using OR
SELECT u.id, o.id FROM users u
JOIN orders o ON u.id = o.user_id
WHERE o.status = 'active' or u.id = 1;

-- Good: using OR with UNION
SELECT u.id, o.id FROM users u
JOIN orders o ON u.id = o.user_id
WHERE o.status = 'active'
UNION
SELECT u.id, o.id FROM users u
JOIN orders o ON u.id = o.user_id
WHERE u.id = 1;
```

### N+1 queries

Never query inside a loop over a collection. One query per item turns one request into N+1 round trips and is the most common backend latency bug.

Instead: fetch all related rows in a single query, then group them in memory.

```javascript
// Bad: N+1 — one extra query per order
const orders = await db.query("SELECT * FROM orders WHERE user_id = ?", [
  userId,
]);
for (const order of orders) {
  order.items = await db.query("SELECT * FROM order_items WHERE order_id = ?", [
    order.id,
  ]);
}

// Good: one query with IN, then group in memory
const orders = await db.query("SELECT * FROM orders WHERE user_id = ?", [
  userId,
]);
const orderIds = orders.map((o) => o.id);
const items = orderIds.length
  ? await db.query("SELECT * FROM order_items WHERE order_id IN (?)", [
      orderIds,
    ])
  : [];
const itemsByOrder = new Map();
for (const item of items) {
  if (!itemsByOrder.has(item.order_id)) itemsByOrder.set(item.order_id, []);
  itemsByOrder.get(item.order_id).push(item);
}
for (const order of orders) order.items = itemsByOrder.get(order.id) ?? [];
```

Rules:

- **No `await` on a DB call inside a loop or `.map()`** over a result set. Batch first (`IN`, `JOIN`, `WHERE x = ANY(...)`), then map in memory.
- **ORMs**: use eager loading (`include` / `relations` / `preload` / `select_related` / `joinedload`) in the same query, not a lazy accessor per row.
- **GraphQL / per-field resolvers**: batch with a DataLoader so N resolvers produce 1 query.
- **Batch-instead-of-loop writes**: use one multi-row `INSERT ... VALUES (...), (...)` or a transaction with a prepared statement, not one insert per item.
- **Chunk large `IN` lists** (e.g. 1000 ids per query) to keep parameter counts and plans sane.
- **Verify**: log or count queries for the endpoint (e.g. query counter, `EXPLAIN`, APM trace). Query count must stay constant as the result set grows.

Exceptions: loops with a bounded, small, config-driven size, or where each iteration depends on the previous result. Comment why when you keep one.

## Transactions

When multiple database operations must succeed or fail together, wrap them in a transaction. This prevents inconsistent state (e.g., an order created but inventory not decremented).

```javascript
const connection = await db.getConnection();
try {
  await connection.beginTransaction();

  await connection.execute(
    "INSERT INTO orders (user_id, product_id, qty, total) VALUES (?, ?, ?, ?)",
    [userId, productId, quantity, totalPrice],
  );

  await connection.execute(
    "UPDATE inventory SET stock = stock - ? WHERE product_id = ? AND stock >= ?",
    [quantity, productId, quantity],
  );

  await connection.commit();
} catch (error) {
  await connection.rollback();
  throw error;
} finally {
  connection.release();
}
```
