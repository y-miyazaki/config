# storefront

Small HTTP API for customer accounts, orders and invoices.

## Run

```sh
go run .
```

## Endpoints

| Method | Path        | Body fields                         |
| ------ | ----------- | ----------------------------------- |
| POST   | `/users`    | `email`, `name`                     |
| POST   | `/orders`   | `customer_email`, `sku`, `quantity` |
| POST   | `/invoices` | `billing_email`, `order_id`         |

The team board front end lives in `web/`; its login flow is in the [session notes](web/docs/sessions.md).

Report bugs at https://github.com/<owner>/<repo>/issues.
