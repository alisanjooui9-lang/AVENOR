# AVENOR — Website & Store Builder

AVENOR is being developed as a multi-tenant website builder plus a digital-services studio.

## Included in this implementation
- Eight distinct visual template systems: NOIR, POP, BOTANICA, GRID, ATLAS, FUTURE, TABLE, FRAME.
- Supabase Auth dashboard (email/password).
- Multi-site accounts with unique slugs.
- Online categories and products.
- Visual editor for homepage headline, introduction, about section, footer, and brand colors.
- Product image uploads to a public Storage bucket with per-user upload-folder policies.
- Draft/published status.
- Public cart and checkout with server-side price calculation, stock validation, and stock reservation.
- Owner order dashboard with line items and status updates.
- Cloudflare Worker storefront renderer at `/s/:slug`.
- PostgreSQL RLS policies for owner isolation and published public content.

## Setup required (one-time)
1. Create/select a Supabase project in an organization you control.
2. Open Supabase SQL Editor and run `supabase/avenor_schema.sql`.
3. Open `dashboard.html`. AVENOR's Supabase project URL and publishable key are preconfigured; no manual database key entry is needed.
4. Deploy the complete `worker/index.js` file as a Cloudflare Worker. Name it `avenor-publisher` if that name is available.
5. The Worker also has the same public Supabase configuration built in. Optional environment variables `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` can override the defaults; they are not required.
6. Attach a domain or use the Worker hostname. Public store URL format: `https://YOUR-WORKER-HOST/s/your-shop-slug`.

## Important
- Never put a Supabase service_role or secret key in this repository or browser.
- Public checkout is enabled for cash-on-delivery / store coordination. The Worker calls the `avenor_create_order` database function, which calculates totals on the server, validates stock, creates order items, and reduces inventory atomically.
- Online card payments are not enabled. They require a supported payment provider, a merchant account, and server-side credentials; never put payment secrets in GitHub Pages or browser code.
- GitHub Pages alone cannot provide authenticated server-side publishing. The Cloudflare Worker is the public renderer.
- The Worker serves published storefronts and handles public order submissions. Dashboard CRUD uses Supabase Auth + RLS directly.
- Configure Supabase Auth email redirect URLs for your GitHub Pages URL and your Worker/custom domain if needed.
- The Supabase project and Cloudflare Worker are not automatically provisioned by committing these files. Deployment requires selecting your Supabase organization/project and configuring the Worker variables.


## AVENOR 3.0 subscription system

- One subscription is attached to each account, shared by every website owned by that account.
- New accounts receive a seven-day trial from the database trigger. The trial clock is server-side.
- After expiry, public storefronts return a locked page and new site creation/publication and checkout are blocked. Existing site and product data are retained.
- Free can be activated after the trial. Pro, Business, and Enterprise currently create plan activation requests only; no payment provider or live charging is connected.
- The dashboard includes profile editing and account plan status. The Worker validates access using `avenor_site_access`.
- Before accepting real payments, configure a payment provider with an adult account holder/guardian and implement signed webhook verification; never trust a browser success redirect.
