/**
 * NomReNom — shared app shell, cart store and UI helpers.
 * Requires: data.js (NOMRENOM_DATA) and api.js (NRNApi) loaded first.
 */
(function () {
    const DATA = window.NOMRENOM_DATA;

    /* ---------------- helpers ---------------- */
    const esc = (v) => String(v == null ? '' : v)
        .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
    const vnd = (n) => new Intl.NumberFormat('vi-VN').format(Math.round(Number(n) || 0)) + '₫';
    const pctOff = (was, now) => (was > now ? Math.round((1 - now / was) * 100) : 0);
    const qs = (k) => new URLSearchParams(location.search).get(k);
    const $ = (sel, root) => (root || document).querySelector(sel);
    const $$ = (sel, root) => Array.from((root || document).querySelectorAll(sel));
    const daysUntil = (iso) => Math.ceil((new Date(iso + 'T23:59:59') - new Date()) / 86400000);

    /* ------------- icons (1.75px stroke, 24 grid) ------------- */
    const P = {
        search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
        bag: '<path d="M6 7h12l1 13H5L6 7Z"/><path d="M9 7a3 3 0 0 1 6 0"/>',
        user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
        home: '<path d="M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1v-9.5Z"/>',
        grid: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
        receipt: '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2V3Z"/><path d="M9 8h6M9 12h6"/>',
        plus: '<path d="M12 5v14M5 12h14"/>',
        minus: '<path d="M5 12h14"/>',
        check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
        x: '<path d="M6 6l12 12M18 6 6 18"/>',
        pin: '<path d="M12 21s7-6.2 7-11.5a7 7 0 0 0-14 0C5 14.8 12 21 12 21Z"/><circle cx="12" cy="9.5" r="2.5"/>',
        clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
        arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
        back: '<path d="M19 12H5M11 6l-6 6 6 6"/>',
        star: '<path d="m12 3 2.8 5.7 6.2.9-4.5 4.4 1 6.2L12 17.3 6.5 20.2l1-6.2L3 9.6l6.2-.9L12 3Z" fill="currentColor" stroke="none"/>',
        logout: '<path d="M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10"/>',
        trash: '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
        phone: '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2Z"/>',
        shield: '<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6l-8-3Z"/><path d="m9 12 2 2 4-4"/>',
        eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>',
        filter: '<path d="M4 6h16M7 12h10M10 18h4"/>',
        menu: '<path d="M4 7h16M4 12h16M4 17h16"/>'
    };
    const icon = (name, cls) => '<svg class="' + (cls || '') + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + (P[name] || '') + '</svg>';

    // Original NomReNom mark: white basket on a green rounded square.
    const BRAND_MARK = '<span class="brand-mark" aria-hidden="true"><svg viewBox="0 0 16 16" fill="currentColor"><path d="M5.929 1.757a.5.5 0 1 0-.858-.514L2.217 6H.5a.5.5 0 0 0-.5.5v1a.5.5 0 0 0 .5.5h.623l1.844 6.456A.75.75 0 0 0 3.69 15h8.622a.75.75 0 0 0 .722-.544L14.877 8h.623a.5.5 0 0 0 .5-.5v-1a.5.5 0 0 0-.5-.5h-1.717L10.93 1.243a.5.5 0 1 0-.858.514L12.617 6H3.383zM4 10a1 1 0 0 1 2 0v2a1 1 0 1 1-2 0zm3 0a1 1 0 0 1 2 0v2a1 1 0 1 1-2 0zm4-1a1 1 0 0 1 1 1v2a1 1 0 1 1-2 0v-2a1 1 0 0 1 1-1"/></svg></span>';

    /* ---------------- cart store ---------------- */
    const CART_KEY = 'nomrenom_cart_v1';
    const ORDERS_KEY = 'nomrenom_reservations_v1';
    const read = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) || d; } catch (e) { return d; } };
    const write = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) { /* ignore */ } };
    const snack = (id) => DATA.snacks.find((s) => s.id === Number(id));
    const store = (id) => DATA.stores.find((s) => s.id === Number(id));

    const cart = {
        items() {
            // Re-hydrate from catalog so prices can't be edited in localStorage.
            return read(CART_KEY, []).map((i) => {
                const s = snack(i.id);
                if (!s) return null;
                const qty = Math.max(1, Math.min(Number(i.qty) || 1, s.available_qty));
                return { ...s, qty };
            }).filter(Boolean);
        },
        save(items) {
            write(CART_KEY, items.map((i) => ({ id: i.id, qty: i.qty })));
            renderBadges();
            document.dispatchEvent(new CustomEvent('nrn:cart'));
        },
        add(id, qty) {
            const s = snack(id);
            if (!s) return;
            const items = cart.items();
            const hit = items.find((i) => i.id === s.id);
            if (hit) hit.qty = Math.min(hit.qty + (qty || 1), s.available_qty);
            else items.push({ ...s, qty: Math.min(qty || 1, s.available_qty) });
            cart.save(items);
            toast('Added to Cart!', s.name, { href: 'cart.html', label: 'View Cart' });
        },
        setQty(id, qty) {
            let items = cart.items();
            if (qty <= 0) items = items.filter((i) => i.id !== Number(id));
            else items.forEach((i) => { if (i.id === Number(id)) i.qty = Math.min(qty, i.available_qty); });
            cart.save(items);
        },
        remove(id) { cart.setQty(id, 0); },
        clear() { write(CART_KEY, []); renderBadges(); },
        count() { return cart.items().reduce((n, i) => n + i.qty, 0); },
        totals() {
            const items = cart.items();
            const subtotal = items.reduce((n, i) => n + i.price * i.qty, 0);
            const retail = items.reduce((n, i) => n + i.original_value * i.qty, 0);
            return { subtotal, retail, saved: retail - subtotal };
        }
    };

    const orders = {
        all() { return read(ORDERS_KEY, []); },
        save(o) { const l = orders.all().filter((x) => x.code !== o.code); l.unshift(o); write(ORDERS_KEY, l.slice(0, 30)); },
        find(code) { return orders.all().find((o) => o.code.toUpperCase() === String(code || '').trim().toUpperCase()); },
        newCode() {
            const a = new Uint32Array(1); crypto.getRandomValues(a);
            const d = new Date();
            const ymd = d.getFullYear().toString().slice(2) + String(d.getMonth() + 1).padStart(2, '0') + String(d.getDate()).padStart(2, '0');
            return 'NRN-' + ymd + '-' + a[0].toString(36).toUpperCase().slice(0, 5).padStart(5, '0');
        }
    };

    /* ---------------- toast ---------------- */
    function toast(title, text, action) {
        let region = $('.toast-region');
        if (!region) {
            region = document.createElement('div');
            region.className = 'toast-region';
            region.setAttribute('role', 'status');
            region.setAttribute('aria-live', 'polite');
            document.body.appendChild(region);
        }
        const el = document.createElement('div');
        el.className = 'toast';
        el.innerHTML = '<div class="toast-text"><strong>' + esc(title) + '</strong>' + (text ? '<span>' + esc(text) + '</span>' : '') + '</div>' +
            (action ? '<a href="' + esc(action.href) + '">' + esc(action.label) + '</a>' : '');
        region.appendChild(el);
        while (region.children.length > 2) region.firstChild.remove();
        setTimeout(() => { el.classList.add('leaving'); setTimeout(() => el.remove(), 220); }, 3200);
    }

    /* ---------------- product card ---------------- */
    // Original condition-badge wording.
    const GRADE_LABEL = {
        dented_box: 'Dented Packaging',
        crumbled_biscuits: 'Crumbled Product',
        melted_reset: 'Melted Product',
        near_expiry: 'Near-Expiry',
        unsealed_packaging: 'Unsealed Packaging'
    };

    function productCard(s) {
        const off = pctOff(s.original_value, s.price);
        const grade = s.condition_grade in GRADE_LABEL ? s.condition_grade : 'near_expiry';
        return '<article class="product">' +
            '<div class="product-media">' +
                '<img src="' + esc(s.image_url) + '" alt="' + esc(s.name) + '" loading="lazy" width="400" height="300">' +
                '<span class="tag tag-' + grade + ' product-grade">' + esc(GRADE_LABEL[grade]) + '</span>' +
                (off ? '<span class="tag tag-deal product-off">-' + off + '%</span>' : '') +
                '<span class="product-exp">Exp: ' + esc(s.expiry_date) + '</span>' +
            '</div>' +
            '<div class="product-body">' +
                '<div class="product-store"><span>' + esc(s.store_name) + ' • ' + esc(s.district) + '</span></div>' +
                '<h3 class="product-name"><a href="box_details.html?id=' + s.id + '">' + esc(s.name) + '</a></h3>' +
                '<p class="product-desc">' + esc(s.description) + '</p>' +
                '<div class="product-foot">' +
                    '<div><div class="price">' + vnd(s.price) + '</div><div><span class="price-was">' + vnd(s.original_value) + '</span>' + (off ? ' <span class="price-off">-' + off + '%</span>' : '') + '</div></div>' +
                    '<div class="product-actions">' +
                        '<button class="btn btn-secondary btn-sm" type="button" data-add="' + s.id + '" aria-label="Add ' + esc(s.name) + ' to cart">Add</button>' +
                        '<a class="btn btn-primary btn-sm" href="box_details.html?id=' + s.id + '">Reserve</a>' +
                    '</div>' +
                '</div>' +
            '</div>' +
        '</article>';
    }
    const shortStore = (name) => String(name || '').split('–')[0].trim();

    function conditionTag(grade, label) {
        return '<span class="tag tag-' + esc(grade) + '">' + esc(label) + '</span>';
    }

    /* ---------------- shell ---------------- */
    const NAV = [
        { href: 'boxes.html', label: 'Browse Snacks' },
        { href: 'how_it_works.html', label: 'How It Works' },
        { href: 'track.html', label: 'Track Pickup' },
        { href: 'reviews.html', label: 'Reviews' }
    ];
    const page = (location.pathname.split('/').pop() || 'index.html').replace(/^$/, 'index.html');
    const isPage = (href) => page === href || page + '.html' === href || (page === '' && href === 'index.html');
    const current = (href) => (isPage(href) ? ' aria-current="page"' : '');

    function header() {
        const user = NRNApi.auth.current();
        const initials = user ? (user.name || user.email).trim().split(/\s+/).map((w) => w[0]).slice(0, 2).join('').toUpperCase() : '';
        const account = user
            ? '<details class="account-menu"><summary class="icon-btn" aria-label="Account"><span class="avatar">' + esc(initials) + '</span></summary>' +
                '<div class="menu-panel"><div class="menu-head"><strong>' + esc(user.name || 'Your account') + '</strong><span>' + esc(user.email) + '</span></div>' +
                '<a href="admin.html" data-admin-only hidden>' + icon('shield') + 'Admin dashboard</a>' +
                '<a href="track.html">' + icon('receipt') + 'Track Pickups</a>' +
                '<a href="cart.html">' + icon('bag') + 'My Cart</a>' +
                '<button type="button" data-signout>' + icon('logout') + 'Log Out</button></div></details>'
            : '<a class="btn btn-secondary btn-sm hide-mobile" href="login.html">Sign In</a><a class="icon-btn hide-desktop" href="login.html" aria-label="Sign In">' + icon('user') + '</a>';
        const msgs = [
            ['Bình Thạnh District Pilot • Store Pickup', 'how_it_works.html'],
            ['40%–50% Off Surplus Food', 'boxes.html'],
            ['Join Waitlist (50% Off)', 'index.html#waitlist'],
            ['Inspect at Counter • Zero Shipping • Full Money-Back Guarantee', 'how_it_works.html#refunds']
        ];
        const run = msgs.map((m) => '<a href="' + m[1] + '">' + m[0] + '</a><svg class="sep" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M5.929 1.757a.5.5 0 1 0-.858-.514L2.217 6H.5a.5.5 0 0 0-.5.5v1a.5.5 0 0 0 .5.5h.623l1.844 6.456A.75.75 0 0 0 3.69 15h8.622a.75.75 0 0 0 .722-.544L14.877 8h.623a.5.5 0 0 0 .5-.5v-1a.5.5 0 0 0-.5-.5h-1.717L10.93 1.243a.5.5 0 1 0-.858.514L12.617 6H3.383zM4 10a1 1 0 0 1 2 0v2a1 1 0 1 1-2 0zm3 0a1 1 0 0 1 2 0v2a1 1 0 1 1-2 0zm4-1a1 1 0 0 1 1 1v2a1 1 0 1 1-2 0v-2a1 1 0 0 1 1-1"/></svg>').join('');
        return '<a class="skip-link" href="#main">Skip to content</a>' +
            '<div class="announce" role="region" aria-label="Announcements"><div class="announce-track"><div class="announce-run">' + run + '</div><div class="announce-run" aria-hidden="true">' + run.replace(/<a /g, '<a tabindex="-1" ') + '</div></div></div>' +
            '<header class="site-header"><div class="container">' +
                '<a class="brand" href="index.html" aria-label="NomReNom home">' + BRAND_MARK + '<span>NomReNom</span></a>' +
                '<nav class="nav-links" aria-label="Main">' + NAV.map((n) => '<a href="' + n.href + '"' + current(n.href) + '>' + n.label + '</a>').join('') + '</nav>' +
                '<div class="nav-actions">' +
                    
                    '<a class="icon-btn" href="cart.html" aria-label="Cart">' + icon('bag') + '<span class="count-badge" data-cart-count hidden></span></a>' +
                    '<a class="btn btn-secondary btn-sm hide-mobile" href="admin.html" data-admin-only hidden>' + icon('shield') + 'Admin</a>' +
                    account +
                    '<a class="btn btn-primary btn-sm hide-mobile" href="boxes.html">Reserve Snacks</a>' +
                '</div>' +
            '</div></header>';
    }

    function tabbar() {
        const t = (href, ic, label, badge) => '<a href="' + href + '"' + current(href) + '>' + icon(ic) + label + (badge ? '<span class="count-badge" data-cart-count hidden></span>' : '') + '</a>';
        return '<nav class="tabbar" aria-label="Quick">' + t('index.html', 'home', 'Home') + t('boxes.html', 'grid', 'Browse') + t('cart.html', 'bag', 'Cart', true) + t('track.html', 'receipt', 'Track') + t(NRNApi.auth.current() ? 'track.html#orders' : 'login.html', 'user', 'Account') + '</nav>';
    }

    function footer() {
        const col = (title, links) => '<div class="footer-col"><h4>' + title + '</h4><ul>' + links.map((l) => '<li><a href="' + l[0] + '">' + l[1] + '</a></li>').join('') + '</ul></div>';
        return '<footer class="site-footer"><div class="container">' +
            '<div class="footer-top">' +
                '<div class="footer-brand">' +
                    '<a class="brand" href="index.html">' + BRAND_MARK + '<span>NomReNom</span></a>' +
                    '<p>A pickup marketplace for near-expiry and damaged snacks (dented packs, crumbled biscuits, melted-and-set chocolate). Reserve by VietQR, inspect at partner store counters, and take home with zero shipping!</p>' +
                    '<p class="footer-motto">"Inspect at Counter • Zero Shipping • Full Money-Back Guarantee"</p>' +
                    '<div class="footer-social">' +
                    '<a href="#" aria-label="Facebook" title="Facebook"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14 8.5V7c0-.8.5-1 1-1h2V3h-2.8C11.3 3 10.5 5 10.5 6.9v1.6H8V12h2.5v9H14v-9h2.6l.4-3.5H14Z" fill="currentColor" stroke="none"/></svg></a>' +
                    '<a href="#" aria-label="Instagram" title="Instagram"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3.5" y="3.5" width="17" height="17" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.2" cy="6.8" r="1" fill="currentColor" stroke="none"/></svg></a>' +
                    '<a href="#" aria-label="TikTok" title="TikTok"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14 3v11.5a3.5 3.5 0 1 1-3.5-3.5"/><path d="M14 3c.4 2.8 2.2 4.5 5 4.8"/></svg></a>' +
                    '</div>' +
                '</div>' +
                '<div class="footer-cols">' +
                    col('Quick Menu', [['boxes.html', 'Snacks Marketplace'], ['cart.html', 'Shopping Cart'], ['track.html', 'Live Order Tracking'], ['how_it_works.html', 'How It Works'], ['about.html', 'About Us'], ['reviews.html', 'Customer Reviews']]) +
                    col('Policies &amp; Trust', [['how_it_works.html#safety', 'Food Safety Standards'], ['how_it_works.html#refunds', 'Instant Refund Policy'], ['about.html', 'Team 4 University Pilot'], ['contact.html', 'List Your Store']]) +
                    '<div class="footer-col"><h4>Customer Support</h4><ul class="footer-contact">' +
                        '<li>' + icon('pin') + '<span>Ho Chi Minh City, Vietnam</span></li>' +
                        '<li><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3.5 6.5 8.5 6 8.5-6"/></svg><a href="mailto:support@nomrenom.vn">support@nomrenom.vn</a></li>' +
                        '<li>' + icon('phone') + '<span>0901 234 567 <small>(8:00 AM – 9:30 PM Daily)</small></span></li>' +
                    '</ul></div>' +
                '</div>' +
            '</div>' +
            '<div class="footer-base"><span>© 2026 NomReNom – Near-Expiry &amp; Imperfect Snack Marketplace. All Rights Reserved.</span></div>' +
        '</div></footer>';
    }

    function renderBadges() {
        const n = cart.count();
        $$('[data-cart-count]').forEach((b) => { b.textContent = n > 99 ? '99+' : n; b.hidden = n === 0; });
    }

    // Pages that need an account. Checkout must be signed in (like any real store);
    // the database enforces the same rule via RLS, this just gives a clean redirect.
    const AUTH_PAGES = ['checkout.html', 'checkout'];
    function guard() {
        if (!AUTH_PAGES.includes(page) || NRNApi.auth.current()) return false;
        location.replace('login.html?next=' + encodeURIComponent('checkout.html'));
        return true;
    }

    const redirecting = guard();

    // Admin entry points: shown only when the database confirms the signed-in account is an admin.
    // The links are a convenience; /admin and every admin action are enforced by RLS server-side.
    async function showAdminLinks() {
        const user = NRNApi.auth.current();
        if (!user) return;
        const key = 'nrn_is_admin:' + user.id;
        let isAdmin = null;
        try { isAdmin = sessionStorage.getItem(key); } catch (e) { /* ignore */ }
        if (isAdmin === null) {
            const r = await NRNApi.db.rpc('is_admin');
            isAdmin = r.ok && r.data === true ? '1' : '0';
            try { sessionStorage.setItem(key, isAdmin); } catch (e) { /* ignore */ }
        }
        if (isAdmin === '1') document.querySelectorAll('[data-admin-only]').forEach((el) => { el.hidden = false; });
    }

    function mountShell() {
        if (redirecting) return;
        if (document.body.hasAttribute('data-no-shell')) return;
        const top = $('#app-header');
        if (top) top.outerHTML = header();
        const foot = $('#app-footer');
        if (foot) foot.outerHTML = footer() + tabbar();
        renderBadges();
        showAdminLinks();
        const h = $('.site-header');
        if (h) {
            const onScroll = () => h.classList.toggle('scrolled', window.scrollY > 4);
            onScroll(); window.addEventListener('scroll', onScroll, { passive: true });
        }
    }

    document.addEventListener('click', (e) => {
        const add = e.target.closest('[data-add]');
        if (add) {
            e.preventDefault();
            cart.add(add.getAttribute('data-add'), 1);
            const label = add.innerHTML;
            add.classList.add('added');
            add.innerHTML = add.classList.contains('btn') ? 'Added!' : icon('check');
            setTimeout(() => { add.classList.remove('added'); add.innerHTML = label; }, 1200);
            return;
        }
        if (e.target.closest('[data-signout]')) {
            NRNApi.auth.signOut().then(() => { location.href = 'index.html'; });
            return;
        }
        const open = $('.account-menu[open]');
        if (open && !e.target.closest('.account-menu')) open.removeAttribute('open');
    });

    function busy(btn, on, label) {
        if (on) {
            btn.dataset.label = btn.innerHTML;
            btn.setAttribute('aria-busy', 'true');
            btn.innerHTML = '<span class="spinner"></span>' + esc(label || 'Please wait');
        } else {
            btn.removeAttribute('aria-busy');
            if (btn.dataset.label) btn.innerHTML = btn.dataset.label;
        }
    }
    function showAlert(el, type, msg) {
        el.className = 'alert alert-' + type;
        el.textContent = msg;
        el.hidden = false;
    }

    /* ---------------- reviews ---------------- */
    // Real reviews come from verified pickups (public_reviews()). Until there are
    // REVIEW_SAMPLE_UNTIL of them, clearly labelled sample reviews fill the page.
    const REVIEW_SAMPLE_UNTIL = 10;
    // Presentation demo: the Vercel preview for the `demo` branch (…-git-demo-….vercel.app)
    // shows sample reviews without the Sample tag and is kept out of search engines.
    // The live store always tags sample reviews.
    const DEMO = /-git-demo-/.test(location.hostname);
    if (DEMO) {
        const m = document.createElement('meta');
        m.name = 'robots'; m.content = 'noindex, nofollow';
        document.head.appendChild(m);
    }
    function relTime(iso) {
        const d = new Date(iso);
        if (isNaN(d)) return '';
        const days = Math.floor((Date.now() - d) / 86400000);
        if (days < 1) return 'Today';
        if (days === 1) return 'Yesterday';
        if (days < 30) return days + ' days ago';
        return d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
    }
    async function loadReviews() {
        let real = [];
        const r = await NRNApi.db.rpc('public_reviews');
        if (r.ok && Array.isArray(r.data)) {
            real = r.data.filter((x) => x && x.comment).map((x) => ({
                name: x.customer_name || 'Student',
                rating: Math.max(1, Math.min(5, Math.round(Number(x.rating) || 0))),
                comment: x.comment, snack: x.snack_name || '', store: x.store_name || '',
                when: relTime(x.created_at), verified: !!x.verified, sample: false
            }));
        }
        const showSamples = real.length < REVIEW_SAMPLE_UNTIL;
        const samples = showSamples ? (DATA.sampleReviews || []).map((s) => ({
            name: s.customer_name + (s.school ? ' · ' + s.school : ''), rating: s.rating, comment: s.comment,
            snack: s.snack_name, store: s.store_name, when: s.when, verified: false, sample: true
        })) : [];
        const avg = real.length ? real.reduce((n, x) => n + x.rating, 0) / real.length : 0;
        return { real, samples, showSamples, avg, count: real.length, ok: r.ok };
    }
    function reviewStars(n) {
        return '<span class="stars" aria-label="' + n + ' out of 5 stars">' +
            [1, 2, 3, 4, 5].map((i) => '<span class="' + (i <= n ? '' : 'off') + '">' + icon('star') + '</span>').join('') + '</span>';
    }
    function reviewCard(r) {
        const tag = r.sample ? (DEMO ? '' : '<span class="rv-tag rv-sample">Sample</span>')
            : r.verified ? '<span class="rv-tag rv-verified">' + icon('check') + 'Verified pickup</span>' : '';
        return '<article class="rv-card' + (r.sample && !DEMO ? ' is-sample' : '') + '">' +
            '<div class="rv-top">' + reviewStars(r.rating) + tag + '</div>' +
            '<blockquote>' + esc(r.comment) + '</blockquote>' +
            '<footer><span class="rv-ini" aria-hidden="true">' + esc((String(r.name).trim()[0] || '?').toUpperCase()) + '</span>' +
            '<div class="rv-who"><strong>' + esc(r.name) + '</strong><span>' +
                esc([r.snack, r.when].filter(Boolean).join(' • ')) + '</span></div></footer>' +
        '</article>';
    }

    window.NRN = { DATA, esc, vnd, pctOff, qs, $, $$, icon, daysUntil, cart, orders, snack, store, toast, productCard, conditionTag, shortStore, busy, showAlert, loadReviews, reviewCard, reviewStars, relTime, REVIEW_SAMPLE_UNTIL };

    // Interactive mascot (upgrades every <img src="assets/img/nommy.svg">).
    if (!redirecting) {
        const ns = document.createElement('script');
        ns.src = 'assets/js/nommy.js?v=2';
        ns.defer = true;
        document.head.appendChild(ns);
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', mountShell);
    else mountShell();
})();
