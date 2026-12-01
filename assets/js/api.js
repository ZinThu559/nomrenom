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
            user: { id: u.id, email: u.email, name: meta.full_name || '', phone: meta.phone || '' }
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
        const error = res.ok ? null : ((data && (data.msg || data.message || data.error_description || data.error)) || 'Request failed (' + res.status + ')');
        return { ok: res.ok, status: res.status, data, error };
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

        token: validToken
    };

    const db = {
        async insert(table, row) {
            const token = await validToken();
            return request('/rest/v1/' + table, { method: 'POST', body: row, token, headers: { Prefer: 'return=minimal' } });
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

    window.NRNApi = { auth, db };
})();
