#!/usr/bin/env node
// Prints SQL that upserts the catalog from assets/js/data.js into public.food_boxes.
// Checkout prices and stock come from the database, so run this (and apply the output
// in the Supabase SQL editor or `supabase db query --linked -f`) whenever data.js changes.
const fs = require('fs');
const path = require('path');
global.window = {};
eval(fs.readFileSync(path.join(__dirname, '..', 'assets/js/data.js'), 'utf8'));
const d = window.NOMRENOM_DATA;
const q = (v) => (v == null ? 'null' : "'" + String(v).replace(/'/g, "''") + "'");
const n = (v) => { if (!Number.isFinite(Number(v))) throw new Error('Bad number: ' + v); return Number(v); };

let out = '-- Catalog: database prices are the source of truth for checkout.\n';
out += '-- Generated from assets/js/data.js by scripts/catalog-to-sql.js. Keep both in sync.\n';
out += 'insert into public.food_boxes (id, bakery_id, category_id, name, slug, box_type, condition_grade, price, original_value, expiry_date, description, image_url, available_qty, is_active)\nvalues\n';
out += d.snacks.map((s) => '  (' + [
    n(s.id), n(s.bakery_id), '(select id from public.categories where id = ' + n(s.category_id || 0) + ')',
    q(s.name), q(s.slug), q(s.box_type), q(s.condition_grade), n(s.price), n(s.original_value),
    q(s.expiry_date) + '::date', q(s.description), q(s.image_url), n(s.available_qty), 1
].join(', ') + ')').join(',\n');
out += '\non conflict (id) do update set bakery_id = excluded.bakery_id, category_id = excluded.category_id, name = excluded.name, slug = excluded.slug,\n';
out += '  box_type = excluded.box_type, condition_grade = excluded.condition_grade, price = excluded.price, original_value = excluded.original_value,\n';
out += '  expiry_date = excluded.expiry_date, description = excluded.description, image_url = excluded.image_url, available_qty = excluded.available_qty, is_active = 1;\n';
out += 'update public.food_boxes set is_active = 0 where id not in (' + d.snacks.map((s) => n(s.id)).join(', ') + ');\n';
out += "select setval(pg_get_serial_sequence('public.food_boxes', 'id'), greatest((select max(id) from public.food_boxes), 1));\n";
process.stdout.write(out);
