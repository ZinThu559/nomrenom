/**
 * NomReNom — Supabase client (REST + Auth).
 *
 * The anon key below is a *public* key by design. It is only safe because the
 * database is protected by Row Level Security — see supabase/migrations.
 * Never put a service_role key in this file or anywhere in the frontend.
 */
(function () {
    const SUPABASE_URL = 'https://mguszjsjiqkpoqebzivv.supabase.co';
    const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1ndXN6anNqaXFrcG9xZWJ6aXZ2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQ0MDAwMDcsImV4cCI6MjEwOTk3NjAwN30.YnX9b_wxLVqyQ7WH2rQ3Wyhosi_oT4oSv3_qEEBZ0Ro';
    const SESSION_KEY = 'nrn_session_v2';

    // Old builds stored the full DB user row (including the password) here.
    try { localStorage.removeItem('nomrenom_user_v1'); } catch (e) { /* ignore */ }

    function readSession() {
        try { return JSON.parse(localStorage.getItem(SESSION_KEY)); } catch (e) { return null; }
    }
    function writeSession(s) {
        try {
            if (s) localStorage.setItem(SESSION_KEY, JSON.stringify(s));
            else localStorage.removeItem(SESSION_KEY);
        } catch (e) { /* storage unavailable */ }
        document.dispatchEvent(new CustomEvent('nrn:auth'));
    }
    function toSession(data) {
        if (!data || !data.access_token) return null;
        const u = data.user || {};
        const meta = u.user_metadata || {};
        return {
            access_token: data.access_token,
            refresh_token: data.refresh_token,
            expires_at: data.expires_at || Math.floor(Date.now() / 1000) + (data.expires_in || 3600),
            user: { id: u.id, email: u.email, name: meta.full_name || meta.name || '', phone: meta.phone || '', avatar: meta.avatar_url || '' }
        };
    }

    async function request(path, { method = 'GET', body, token, headers = {} } = {}) {
        let res;
        try {
            res = await fetch(SUPABASE_URL + path, {
                method,
                headers: Object.assign({
                    apikey: SUPABASE_ANON_KEY,
                    Authorization: 'Bearer ' + (token || SUPABASE_ANON_KEY),
                    'Content-Type': 'application/json'
                }, headers),
                body: body ? JSON.stringify(body) : undefined
            });
        } catch (e) {
            return { ok: false, status: 0, data: null, error: 'Network error. Check your connection and try again.' };
        }
        let data = null;
        const text = await res.text();
        if (text) { try { data = JSON.parse(text); } catch (e) { data = text; } }
        let error = res.ok ? null : ((data && (data.msg || data.message || data.error_description || data.error)) || 'Request failed (' + res.status + ')');
        const code = data && typeof data === 'object' ? data.code : null;
        if (!res.ok) {
            // Signed-in account no longer valid (expired, revoked or deleted): drop the stale session.
            if (code === '28000' || (res.status === 401 && /jwt|token|expired|sub claim/i.test(String(error)))) {
                if (readSession()) writeSession(null);
                error = 'Your session has expired. Please sign in again.';
            } else if (/violates|constraint|duplicate key|null value|relation |column |syntax error|does not exist|operator|cannot cast|invalid input syntax/i.test(String(error))) {
                // Never show database internals to customers.
                console.warn('Server error', code, error);
                error = 'Something went wrong on our side. Please try again in a moment.';
            }
        }
        return { ok: res.ok, status: res.status, data, error, code };
    }

    async function validToken() {
        const s = readSession();
        if (!s) return null;
        if (s.expires_at - 60 > Date.now() / 1000) return s.access_token;
        const r = await request('/auth/v1/token?grant_type=refresh_token', { method: 'POST', body: { refresh_token: s.refresh_token } });
        if (!r.ok) { writeSession(null); return null; }
        const next = toSession(r.data);
        writeSession(next);
        return next && next.access_token;
    }

    const auth = {
        current() { const s = readSession(); return s ? s.user : null; },

        async signUp({ name, email, phone, password }) {
            const r = await request('/auth/v1/signup', {
                method: 'POST',
                body: { email: email.trim().toLowerCase(), password, data: { full_name: name.trim(), phone: (phone || '').trim() } }
            });
            if (!r.ok) {
                const msg = /registered|exists/i.test(r.error) ? 'An account with this email already exists. Sign in instead.' : r.error;
                return { ok: false, error: msg };
            }
            const session = toSession(r.data);
            if (session) { writeSession(session); return { ok: true, needsConfirmation: false }; }
            return { ok: true, needsConfirmation: true };
        },

        async signIn(email, password) {
            const r = await request('/auth/v1/token?grant_type=password', {
                method: 'POST', body: { email: email.trim().toLowerCase(), password }
            });
            if (!r.ok) {
                const msg = /confirm/i.test(r.error) ? 'Please confirm your email first — check your inbox.' : 'Email or password is incorrect.';
                return { ok: false, error: msg };
            }
            writeSession(toSession(r.data));
            return { ok: true };
        },

        async signOut() {
            const s = readSession();
            if (s) request('/auth/v1/logout', { method: 'POST', token: s.access_token });
            writeSession(null);
        },

        async resetPassword(email) {
            const r = await request('/auth/v1/recover', { method: 'POST', body: { email: email.trim().toLowerCase() } });
            return { ok: r.ok, error: r.error };
        },

        // Google sign-in (OAuth 2.0 + PKCE). Redirects to Google, then back to /login.html,
        // where completeOAuth() exchanges the one-time code for a session.
        async signInWithGoogle(next) {
            const verifier = b64url(crypto.getRandomValues(new Uint8Array(48)));
            const challenge = b64url(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))));
            try {
                sessionStorage.setItem('nrn_pkce', verifier);
                sessionStorage.setItem('nrn_oauth_next', safeNext(next));
            } catch (e) { /* ignore */ }
            const redirect = location.origin + location.pathname.replace(/[^/]*$/, '') + 'login.html';
            location.href = SUPABASE_URL + '/auth/v1/authorize?provider=google' +
                '&redirect_to=' + encodeURIComponent(redirect) +
                '&code_challenge=' + challenge + '&code_challenge_method=s256';
        },

        // Call on the login page. Returns {ok, next} when an OAuth code was present, or null.
        async completeOAuth() {
            const params = new URLSearchParams(location.search);
            const hashErr = new URLSearchParams(location.hash.slice(1)).get('error_description');
            const err = params.get('error_description') || hashErr;
            const code = params.get('code');
            if (!code && !err) return null;
            history.replaceState(null, '', location.pathname);
            if (err) return { ok: false, error: 'Google sign-in was cancelled or failed. Please try again.' };
            let verifier = null, next = 'index.html';
            try { verifier = sessionStorage.getItem('nrn_pkce'); next = sessionStorage.getItem('nrn_oauth_next') || next; sessionStorage.removeItem('nrn_pkce'); } catch (e) { /* ignore */ }
            if (!verifier) return { ok: false, error: 'Sign-in expired. Please try again.' };
            const r = await request('/auth/v1/token?grant_type=pkce', { method: 'POST', body: { auth_code: code, code_verifier: verifier } });
            if (!r.ok) return { ok: false, error: 'Google sign-in failed. Please try again.' };
            writeSession(toSession(r.data));
            return { ok: true, next };
        },

        token: validToken
    };

    function b64url(bytes) {
        let bin = '';
        bytes.forEach((b) => { bin += String.fromCharCode(b); });
        return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    }
    // Only allow same-site relative destinations after sign-in.
    function safeNext(next) {
        const n = String(next || 'index.html');
        return /^[a-z0-9_\-]+(\.html)?([?#][^:]*)?$/i.test(n) ? n : 'index.html';
    }

    const db = {
        async insert(table, row) {
            const token = await validToken();
            return request('/rest/v1/' + table, { method: 'POST', body: row, token, headers: { Prefer: 'return=minimal' } });
        },
        // Insert or update by primary key (used for admin settings).
        async upsert(table, row) {
            const token = await validToken();
            return request('/rest/v1/' + table, { method: 'POST', body: row, token, headers: { Prefer: 'resolution=merge-duplicates,return=representation' } });
        },
        async select(table, query) {
            const token = await validToken();
            return request('/rest/v1/' + table + (query ? '?' + query : ''), { token });
        },
        async rpc(fn, args) {
            const token = await validToken();
            return request('/rest/v1/rpc/' + fn, { method: 'POST', body: args || {}, token });
        }
    };

    const SLIP_BUCKET = 'payment-slips';
    const SLIP_TYPES = ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif'];
    const SLIP_MAX = 5 * 1024 * 1024;

    const storage = {
        SLIP_TYPES, SLIP_MAX,

        // Uploads a payment slip to payment-slips/<uid>/<code>/<timestamp>.<ext> and returns its path.
        async uploadSlip(code, file) {
            if (!file) return { ok: false, error: 'Choose a photo of your transfer slip.' };
            if (!SLIP_TYPES.includes(file.type)) return { ok: false, error: 'Please upload a JPG, PNG, WEBP or HEIC image.' };
            if (file.size > SLIP_MAX) return { ok: false, error: 'That image is larger than 5 MB. Please upload a smaller one.' };
            const token = await validToken();
            const user = auth.current();
            if (!token || !user) return { ok: false, error: 'Please sign in again to upload your slip.' };
            const ext = ({ 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp', 'image/heic': 'heic', 'image/heif': 'heif' })[file.type];
            const path = user.id + '/' + String(code).toUpperCase() + '/' + Date.now() + '.' + ext;
            let res;
            try {
                res = await fetch(SUPABASE_URL + '/storage/v1/object/' + SLIP_BUCKET + '/' + path, {
                    method: 'POST',
                    headers: { apikey: SUPABASE_ANON_KEY, Authorization: 'Bearer ' + token, 'Content-Type': file.type, 'x-upsert': 'false' },
                    body: file
                });
            } catch (e) { return { ok: false, error: 'Network error. Check your connection and try again.' }; }
            if (!res.ok) return { ok: false, error: 'Upload failed. Please try again.' };
            return { ok: true, path };
        },

        // Short-lived link to view a slip (owner or admin only; enforced by storage policies).
        async slipUrl(path, seconds) {
            const token = await validToken();
            const r = await request('/storage/v1/object/sign/' + SLIP_BUCKET + '/' + path, { method: 'POST', token, body: { expiresIn: seconds || 300 } });
            if (!r.ok || !r.data || !r.data.signedURL) return null;
            return SUPABASE_URL + '/storage/v1' + r.data.signedURL;
        }
    };

    window.NRNApi = { auth, db, storage };
})();
