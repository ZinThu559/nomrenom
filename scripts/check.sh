#!/usr/bin/env bash
# Static checks for the NomReNom frontend. Run locally or in CI.
set -euo pipefail
cd "$(dirname "$0")/.."
fail=0
err() { echo "::error::$*"; fail=1; }

# 1. No service_role or other privileged JWTs anywhere in the repo.
while IFS= read -r tok; do
  payload=$(echo "$tok" | cut -d. -f2 | tr '_-' '/+')
  while [ $(( ${#payload} % 4 )) -ne 0 ]; do payload="$payload="; done
  role=$(echo "$payload" | base64 -d 2>/dev/null | grep -o '"role":"[a-z_]*"' || true)
  [ "$role" = '"role":"anon"' ] || err "Non-anon JWT committed: role=$role"
done < <(git ls-files -z | xargs -0 grep -hoE 'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+' 2>/dev/null | sort -u)

# 2. The anon key lives in exactly one file.
n=$(git ls-files -z '*.html' '*.js' | xargs -0 grep -l 'eyJhbGciOi' 2>/dev/null | wc -l | tr -d ' ')
[ "$n" -le 1 ] || err "Supabase key appears in $n frontend files; keep it only in assets/js/api.js"

# 3. Passwords never go to our own tables, and no hardcoded bypass passwords.
git ls-files -z '*.html' '*.js' | xargs -0 grep -n 'password_hash' && err "Frontend references password_hash"
git ls-files -z '*.html' '*.js' | xargs -0 grep -nE "password === '[^']+'" && err "Hardcoded password comparison"

# 4. Frontend must not read the reservations/users tables directly.
git ls-files -z '*.html' '*.js' | xargs -0 grep -nE "select\('(users|reservations)'" | grep -v admin.html && err "Public page reads a private table"

# 5. Every local href/src in HTML points to a file that exists.
for f in $(git ls-files '*.html'); do
  for ref in $(grep -oE '(href|src)="[A-Za-z0-9_./-]+\.(html|css|js|svg|png|jpe?g|webp|txt)' "$f" | sed -E 's/^(href|src)="//' | sort -u); do
    [ -e "$ref" ] || err "$f → missing $ref"
  done
done

[ $fail -eq 0 ] && echo "All checks passed."
exit $fail
