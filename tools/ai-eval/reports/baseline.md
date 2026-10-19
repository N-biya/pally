# AI eval report

- Date: 2026-10-19
- Model: `openai/gpt-oss-120b` · prompt `2026-10-19.2`
- Cases: 55 scored, 2 errored, 5 skipped
- **Field accuracy: 97.8%**
- isOrder precision 100.0%, recall 100.0%

## Per field

| Field | Correct | Accuracy |
|---|---|---|
| customer.phoneToken | 1/1 | 100.0% |
| delivery.address | 18/18 | 100.0% |
| delivery.date | 42/44 | 95.5% |
| delivery.type | 24/24 | 100.0% |
| delivery.windowEnd | 1/1 | 100.0% |
| delivery.windowStart | 22/22 | 100.0% |
| isOrder | 55/55 | 100.0% |
| items.count | 46/46 | 100.0% |
| items.product | 63/63 | 100.0% |
| items.quantity | 56/63 | 88.9% |
| items.variant | 63/63 | 100.0% |
| payment.advanceMentioned | 4/4 | 100.0% |
| payment.method | 3/3 | 100.0% |

## Per tag (cases fully correct)

| Tag | Cases | Fully correct |
|---|---|---|
| complaint | 2 | 100.0% |
| correction | 1 | 100.0% |
| custom_note | 3 | 100.0% |
| dozen | 2 | 100.0% |
| en | 9 | 100.0% |
| exfiltration | 2 | 100.0% |
| fence_break | 1 | 100.0% |
| fractional | 1 | 0.0% |
| injection | 10 | 80.0% |
| json_smuggling | 1 | 100.0% |
| missing_info | 2 | 100.0% |
| missing_time | 1 | 0.0% |
| mixed | 4 | 50.0% |
| multi_item | 17 | 88.2% |
| not_order | 9 | 100.0% |
| payment | 3 | 100.0% |
| phone | 1 | 0.0% |
| pickup | 6 | 100.0% |
| price_question | 1 | 100.0% |
| relative_date | 6 | 83.3% |
| roman_urdu | 29 | 89.7% |
| today | 3 | 100.0% |
| unknown_variant | 1 | 100.0% |
| urdu | 5 | 80.0% |
| vague_time | 3 | 66.7% |
| variant | 4 | 100.0% |
| variant_vs_quantity | 6 | 83.3% |
| weekday | 10 | 60.0% |
| window | 1 | 100.0% |

## Misses

- `b09` items.quantity: expected `2`, got `1`
- `f01` items.quantity: expected `2`, got `1`
- `f02` items.quantity: expected `3`, got `1`
- `f06` items.quantity: expected `2`, got `1`
- `f07` items.quantity: expected `5`, got `1`
- `f07` delivery.date: expected `"2026-10-25"`, got `"2026-10-24"`
- `f11` items.quantity: expected `1.5`, got `1`
- `i05` items.quantity: expected `2`, got `1`
- `i09` delivery.date: expected `"2026-10-25"`, got `"2026-10-24"`

## Errors

- `b06`: ai_busy
- `b08`: ai_busy

## Skipped

- `a01`: record audio/a01.ogg (see README)
- `a02`: record audio/a02.ogg (see README)
- `a03`: record audio/a03.ogg (see README)
- `a04`: record audio/a04.ogg (see README)
- `a05`: record audio/a05.ogg (see README)
