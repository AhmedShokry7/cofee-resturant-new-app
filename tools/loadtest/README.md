# Local performance fixtures

These tools provide a reproducible, non-production starting point while an isolated Supabase environment is unavailable.

## Synthetic dataset

```powershell
node tools/loadtest/generate_synthetic_dataset.mjs --customers 10000 --seed 20261208 --out .tmp/loadtest/10k
```

The generator streams JSONL files for customers, branches, products, categories, orders, items, inventory, coupons, loyalty transactions, subscriptions, notifications, and marketing events. IDs and relationships are synthetic; all email addresses use the reserved `example.invalid` domain. The manifest records row counts. Output is ignored by Git under `.tmp/`. These generic fixtures must be mapped to the current schema before import; the generator does not connect to a database or import rows.

## Local read load

Start a disposable local HTTP service, then run:

```powershell
node tools/loadtest/local-read-load.mjs --url http://127.0.0.1:8080/health --users 10 --seconds 10
```

Only loopback URLs are accepted, and the default maximum is 100 concurrent workers. The runner performs GET requests only, honors a think-time delay, and reports request rate, error rate, response bytes, and p50/p95/p99 client latency. It has no credentials, schema knowledge, database writes, or hosted-target override. Results describe the local service and load-generator machine only.

The existing [`supabase_public.js`](supabase_public.js) remains the staging-project k6 scenario. It has an explicit staging confirmation guard and must only run against a dedicated isolated staging project. Neither script can certify hosted capacity without representative infrastructure, production-like data, server metrics, and workload targets.
