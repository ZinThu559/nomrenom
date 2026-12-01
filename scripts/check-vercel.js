// Validates vercel.json route patterns with the same matcher Vercel uses (path-to-regexp v6),
// so an invalid "source" fails CI instead of the deployment.
const { pathToRegexp } = require('path-to-regexp');
const cfg = require('../vercel.json');
const sources = [...(cfg.headers || []), ...(cfg.rewrites || []), ...(cfg.redirects || [])].map((r) => r.source);
let bad = 0;
for (const s of sources) {
    try { pathToRegexp(s); } catch (e) { bad++; console.log('::error::vercel.json source "' + s + '": ' + e.message); }
}
if (bad) process.exit(1);
console.log('vercel.json: ' + sources.length + ' route patterns valid.');
