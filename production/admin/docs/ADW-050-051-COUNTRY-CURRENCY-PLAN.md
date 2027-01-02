# ADW-048, ADW-050, ADW-051 — Countries, currencies and the Masters menu

Written 2027-01-02. **Built, not deployed.** Checked locally: `database/validate.sh`, Admin tests, typecheck, build and API drift check, and a browser run. Backend tests pass except two in `a09-scanner-execution.test.mjs`, which this work does not touch.

## Countries (ADW-050)

- Owner-only, versioned, audited: add a country, edit name and phone code, activate or deactivate. No delete.
- ISO alpha-2 and alpha-3 codes cannot change after creation. Names are unique ignoring case.
- Deactivating stops new picks. Saved records keep pointing at the country.
- Blocking stays with the existing country restrictions. The list only shows which restrictions are in force.
- The reference seed `001_reference.sql` holds all 249 assigned ISO 3166-1 codes. Run it again on an existing database; it adds only missing rows. Phone codes are not ISO data and are left to the owner.

## Currencies (ADW-051)

- Reference list: ISO 4217 code, name, symbol, decimal places, active. Owner-only, versioned, audited. No delete.
- USD is seeded, and cannot be deactivated or given other than two decimals.
- No amount, rate or transaction reads this list. Money stays in USD exact cents.

## Masters menu (ADW-048)

Countries and Currencies join Products, Units and Ports in the Masters menu. Categories, restrictions and prohibited goods stay on the Masters page.

## Work

1. `265_country_currency_masters.sql` with a smoke test. 260–264 are claimed by other work.
2. Backend: `GET` and `POST /api/v1/staff/master-data/countries` and `/currencies`.
3. Admin: a Countries page and a Currencies page.

Not included: exchange rates, a second money currency, deployment and live migration.
