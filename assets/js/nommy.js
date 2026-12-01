/**
 * Nommy — interactive mascot.
 * Any <img src=".../nommy.svg"> on the page is upgraded to a live inline SVG:
 * eyes follow the pointer, random blinks, squish on hover, happy hop + crumbs on click.
 * Respects prefers-reduced-motion (static, eyes centred).
 */
(function () {
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let uid = 0;

    function markup(id) {
        return '<svg viewBox="0 0 200 200" class="nommy-svg" aria-hidden="true">' +
            '<defs><mask id="' + id + '" maskUnits="userSpaceOnUse" x="0" y="0" width="200" height="200">' +
                '<rect width="200" height="200" fill="#fff"/><circle cx="170" cy="58" r="20" fill="#000"/><circle cx="180" cy="88" r="17" fill="#000"/>' +
            '</mask></defs>' +
            '<g class="n-shadow"><ellipse cx="100" cy="192" rx="56" ry="5" fill="#000" opacity=".08"/></g>' +
            '<g class="n-body"><g transform="rotate(-10 100 100)">' +
                '<g mask="url(#' + id + ')">' +
                    '<circle cx="100" cy="102" r="80" fill="#D99A52"/>' +
                    '<circle cx="58" cy="62" r="7" fill="#8A5226"/><circle cx="52" cy="134" r="8" fill="#8A5226"/>' +
                    '<circle cx="104" cy="160" r="6" fill="#8A5226"/><circle cx="150" cy="140" r="7" fill="#8A5226"/>' +
                '</g>' +
                '<g class="n-eyes">' +
                    '<g class="n-eye"><circle cx="86" cy="96" r="14" fill="#fff"/><circle class="n-pupil" cx="86" cy="96" r="6.5" fill="#2B1A0E"/></g>' +
                    '<g class="n-eye"><circle cx="124" cy="96" r="14" fill="#fff"/><circle class="n-pupil" cx="124" cy="96" r="6.5" fill="#2B1A0E"/></g>' +
                '</g>' +
                '<path class="n-happy" d="M74 100q12-15 24 0M112 100q12-15 24 0" stroke="#fff" stroke-width="7" stroke-linecap="round" fill="none"/>' +
            '</g></g>' +
        '</svg>';
    }

    function mount(img) {
        const wrap = document.createElement('span');
        wrap.className = 'nommy-live ' + (img.className || '');
        wrap.setAttribute('role', 'img');
        wrap.setAttribute('aria-label', img.alt || 'Nommy, the NomReNom mascot');
        wrap.tabIndex = 0;
        const w = img.getAttribute('width'), h = img.getAttribute('height');
        if (w) wrap.style.width = /^\d+$/.test(w) ? w + 'px' : w;
        if (h && !img.style.height) wrap.style.aspectRatio = '1 / 1';
        if (img.style.cssText) wrap.style.cssText += ';' + img.style.cssText;
        wrap.innerHTML = markup('nb' + (++uid));
        img.replaceWith(wrap);

        const svg = wrap.firstChild;
        const pupils = svg.querySelectorAll('.n-pupil');
        const home = [[86, 96], [124, 96]];
        const MAX = 6.5;
        let target = [0, 0], cur = [0, 0], raf = 0, lastMove = Date.now();

        function setTarget(x, y) {
            const r = svg.getBoundingClientRect();
            if (!r.width) return;
            // eye-line centre in screen space (≈ 52% x, 48% y of the box)
            const cx = r.left + r.width * 0.52, cy = r.top + r.height * 0.47;
            const dx = x - cx, dy = y - cy;
            const dist = Math.hypot(dx, dy) || 1;
            const reach = Math.min(1, dist / (r.width * 1.6));
            // counter the -10° tilt of the face so the gaze lines up with the cursor
            const a = Math.atan2(dy, dx) + (10 * Math.PI / 180);
            target = [Math.cos(a) * MAX * reach, Math.sin(a) * MAX * reach];
            lastMove = Date.now();
            if (!raf) raf = requestAnimationFrame(tick);
        }
        function tick() {
            cur[0] += (target[0] - cur[0]) * 0.18;
            cur[1] += (target[1] - cur[1]) * 0.18;
            pupils.forEach((p, i) => { p.setAttribute('cx', (home[i][0] + cur[0]).toFixed(2)); p.setAttribute('cy', (home[i][1] + cur[1]).toFixed(2)); });
            raf = Math.abs(target[0] - cur[0]) + Math.abs(target[1] - cur[1]) > 0.05 ? requestAnimationFrame(tick) : 0;
        }

        if (!reduce) {
            window.addEventListener('pointermove', (e) => setTarget(e.clientX, e.clientY), { passive: true });
            window.addEventListener('touchstart', (e) => { const t = e.touches[0]; if (t) setTarget(t.clientX, t.clientY); }, { passive: true });

            // idle: glance around now and then
            setInterval(() => {
                if (Date.now() - lastMove < 4000 || document.hidden) return;
                const a = Math.random() * Math.PI * 2, m = MAX * (0.4 + Math.random() * 0.5);
                target = [Math.cos(a) * m, Math.sin(a) * m];
                if (!raf) raf = requestAnimationFrame(tick);
            }, 2200);

            // natural blinking (occasionally a double blink)
            (function blink() {
                setTimeout(() => {
                    if (!wrap.classList.contains('happy')) {
                        wrap.classList.add('blink');
                        setTimeout(() => wrap.classList.remove('blink'), 140);
                        if (Math.random() < 0.2) setTimeout(() => { wrap.classList.add('blink'); setTimeout(() => wrap.classList.remove('blink'), 120); }, 260);
                    }
                    blink();
                }, 2600 + Math.random() * 3800);
            })();
        }

        let happyTimer;
        function delight() {
            wrap.classList.remove('hop'); void wrap.offsetWidth;
            wrap.classList.add('happy', 'hop');
            clearTimeout(happyTimer);
            happyTimer = setTimeout(() => wrap.classList.remove('happy', 'hop'), 1100);
            if (reduce) return;
            // crumbs fall from the bite
            const r = wrap.getBoundingClientRect();
            for (let i = 0; i < 5; i++) {
                const c = document.createElement('i');
                c.className = 'nommy-crumb';
                const s = 4 + Math.random() * 4;
                c.style.cssText = 'width:' + s + 'px;height:' + s + 'px;left:' + (r.width * (0.78 + Math.random() * 0.12)) + 'px;top:' + (r.height * (0.3 + Math.random() * 0.15)) + 'px;' +
                    '--dx:' + (Math.random() * 40 - 6).toFixed(0) + 'px;--dy:' + (r.height * (0.45 + Math.random() * 0.3)).toFixed(0) + 'px;--rot:' + (Math.random() * 360).toFixed(0) + 'deg;animation-delay:' + (i * 40) + 'ms';
                wrap.appendChild(c);
                setTimeout(() => c.remove(), 1100);
            }
        }
        // Ambient loop: the happy moment plays every 3s while Nommy is on screen.
        // Paused when off-screen, when the tab is hidden, or right after a click.
        let visible = false, lastDelight = 0;
        const runDelight = () => { lastDelight = Date.now(); delight(); };
        if (!reduce) {
            new IntersectionObserver((entries) => { visible = entries[0].isIntersecting; }, { threshold: 0.4 }).observe(wrap);
            setInterval(() => {
                if (visible && !document.hidden && Date.now() - lastDelight >= 2900) runDelight();
            }, 3000);
        }
        wrap.addEventListener('click', runDelight);
        wrap.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); runDelight(); } });
    }

    function init() { document.querySelectorAll('img[src*="assets/img/nommy.svg"]').forEach(mount); }
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
