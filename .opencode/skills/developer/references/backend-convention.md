# Backend Conventions

## Core Conventions

These conventions apply to ALL backend code. They override your defaults because they represent this project's standards, not general best practices.

### Structured Logging

Use a structured logger (e.g. `logger.info()`, `logger.error()`, `logger.warn()`), never `console.log` or `console.error`. Structured logs with metadata are essential for observability in production.

```javascript
// Correct
logger.error("Order creation failed", {
  error: error.message,
  user_id: userId,
  product_id: productId,
});

// Wrong
console.error("Order creation failed:", error);
console.log(error);
```

Never log error objects directly:

```javascript
// Wrong
logger.error(error);

// Correct
logger.error("An error occurred", {
  message: String(error), // or error.message
});
```

### Traceable Failures

Each function you write or change must leave enough logs to find the cause when it fails in production. Before you finish a function, ask yourself:

> "If this function fails in production, and I only have the logs, can I find which call failed, with which input, at which step, and why?"

If the answer is no, add logs until it is yes.

Check each of these:

- **Failure points**: Log each place that can fail (external call, DB query, queue publish, parse, validation reject). Log at the point of failure, with the step name. Do not only log at the top-level handler.
- **Identifiers**: Include the IDs that let someone find the record or request: `request_id` / `trace_id`, `user_id`, `company_id`, and the entity ID (`order_id`, `transaction_id`).
- **Context**: Include the inputs that changed the decision (status, amount, flag value, the branch taken). Do not include secrets or personal data. Follow [backend-security](./backend-security.md).
- **External calls**: For HTTP, DB, and third-party calls, log the target (service or endpoint), the status code or error code, and the duration when it is useful.
- **Silent paths**: Log early returns, skipped items, fallbacks, retries, and swallowed errors at `warn` or `info`. A failure that returns nothing and logs nothing is the hardest to trace.
- **Batch and loop work**: Log the item ID for each item that fails, and a summary at the end (total, succeeded, failed). One bad item must not hide the others.
- **Rethrow, do not duplicate**: If you catch, add context, and rethrow, log once at the layer that handles the error. Do not log the same error at each layer.
- **Message**: Use a fixed, searchable message (`'Payout transfer failed'`). Put variable data in the metadata, not in the message string.

```javascript
// Wrong: no step, no IDs, cannot trace which transfer failed
try {
  await bankClient.transfer(payload);
} catch (error) {
  logger.error("Error", { message: error.message });
  throw error;
}

// Correct
try {
  await bankClient.transfer(payload);
} catch (error) {
  logger.error("Payout transfer failed", {
    step: "bank_transfer",
    request_id: ctx.requestId,
    company_id: companyId,
    transaction_id: transactionId,
    bank_code: payload.bank_code,
    status_code: error.response?.status,
    message: error.message,
  });
  throw error;
}
```

### Input Validation

Use schema validation libraries (`zod`, `Joi`, or `class-validator`) instead of writing manual validation functions. Schema libraries provide consistent error formats, type coercion, and are easier to maintain.

```javascript
// Correct — use zod
const createOrderSchema = z.object({
  user_id: z.number().int().positive(),
  product_id: z.number().int().positive(),
  quantity: z.number().int().positive().max(1000),
});

// Wrong — manual validation
if (!userId || typeof userId !== 'number') { ... }
```
