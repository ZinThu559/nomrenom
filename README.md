# NomReNom

Near-expiry and imperfect-pack snacks from partner stores in Bình Thạnh, Ho Chi Minh City. Customers reserve online, check the item at the store counter, and pay there — no delivery.

Static site (HTML, CSS, vanilla JS) deployed on Vercel, with Supabase for auth and data.

## Structure

```
index.html          Home
boxes.html          Catalog: search, filters, sort
box_details.html    Product page
cart.html           Bag
checkout.html       Pickup slot + reservation
track.html          Pickup pass / order lookup (code + email)
login.html          Sign in (Supabase Auth)
register.html       Create account (Supabase Auth)
how_it_works.html   Pickup flow, condition grades, FAQ
about.html, reviews.html, contact.html
admin.html          Operations view — data access enforced by RLS, not by the URL

assets/css/app.css  Design system (single stylesheet, no framework)
assets/js/api.js    Supabase client — the ONLY place the anon key lives
assets/js/app.js    App shell (header/footer/tab bar), cart, helpers
assets/js/data.js   Catalog data
assets/img/nommy*.svg  Mascot

supabase/migrations/   SQL to run in the Supabase SQL editor
scripts/check.sh       Static security + link checks (runs in CI)
```

## Run locally

```bash
python3 -m http.server 8000
```

Open http://localhost:8000.

## Security model

- The anon key in `assets/js/api.js` is public by design. It is safe **only** with Row Level Security on — run `supabase/migrations/20261201_lockdown_rls.sql` once.
- Accounts use Supabase Auth. Passwords are never stored in our tables.
- Public pages can insert reservations, waitlist sign-ups, reviews and partner leads, read published reviews, and look up one order by code **and** email (`get_reservation`). They cannot list customers or orders.
- `admin.html` requires a signed-in user whose `public.users.role = 'admin'`; the database refuses everyone else.
- The Google Sheets sync scripts need `SUPABASE_SERVICE_ROLE_KEY` from the environment. Never commit that key.
