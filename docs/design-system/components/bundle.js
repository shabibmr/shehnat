/* @ds-bundle: {"format":4,"namespace":"Shehnat","components":[{"name":"Button"},{"name":"StatusChip"},{"name":"KpiCard"},{"name":"MoneyRow"},{"name":"ShipmentCard"},{"name":"Timeline"},{"name":"EmptyState"}]} */
(function () {
  var React = window.React, h = React.createElement;
  function cx() { var a = []; for (var i = 0; i < arguments.length; i++) if (arguments[i]) a.push(arguments[i]); return a.join(' '); }

  var GLYPHS = {
    dash: [['path', { d: 'M4 8h8' }]],
    clock: [['circle', { cx: 8, cy: 8, r: 6 }], ['path', { d: 'M8 5v3.2l2 1.3' }]],
    check: [['path', { d: 'M3.5 8.5l3 3 6-7' }]],
    arrow: [['path', { d: 'M3 8h10M9.5 4.5L13 8l-3.5 3.5' }]],
    x: [['path', { d: 'M4 4l8 8M12 4l-8 8' }]],
    inbox: [['path', { d: 'M2 9l1.7-5.2A1 1 0 0 1 4.6 3h6.8a1 1 0 0 1 .9.8L14 9v3a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V9zM2 9h3.5l1 1.5h3L11 9H14' }]]
  };
  function Icon(p) {
    var size = p.size || 16;
    return h('svg', { width: size, height: size, viewBox: '0 0 16 16', fill: 'none', stroke: 'currentColor', strokeWidth: 1.75, strokeLinecap: 'round', strokeLinejoin: 'round', 'aria-hidden': true },
      GLYPHS[p.name].map(function (g, i) { return h(g[0], Object.assign({ key: i }, g[1])); }));
  }

  function Button(p) {
    var v = p.variant || 'primary';
    return h('button', { type: p.type || 'button', className: cx('sh-btn', 'sh-btn-' + v, p.className), disabled: p.disabled, onClick: p.onClick }, p.children);
  }

  var STATES = {
    'Draft': ['neutral', 'dash'], 'Pending': ['attention', 'clock'], 'In Review': ['attention', 'clock'],
    'Approved': ['positive', 'check'], 'Funded': ['positive', 'check'], 'In Transit': ['progress', 'arrow'],
    'Completed': ['positive', 'check'], 'Settled': ['positive', 'check'], 'Failed': ['negative', 'x'], 'Cancelled': ['neutral', 'x']
  };
  function StatusChip(p) {
    var s = STATES[p.status] || ['neutral', 'dash'];
    return h('span', { className: cx('sh-chip', 'sh-tone-' + s[0], p.className) }, h(Icon, { name: s[1] }), p.status);
  }

  function KpiCard(p) {
    var meta = [];
    if (p.asOf) meta.push('As of ' + p.asOf);
    if (p.source) meta.push('Source: ' + p.source);
    return h('section', { className: cx('sh-card', p.className), 'aria-label': p.label },
      h('div', { className: 'sh-label' }, p.label),
      h('div', { className: 'sh-kpi-value sh-num' }, p.currency ? h('span', { className: 'sh-kpi-cur' }, p.currency) : null, p.value),
      meta.length ? h('div', { className: 'sh-kpi-meta' }, meta.join(' · ')) : null);
  }

  function MoneyRow(p) {
    var kind = p.kind || 'line';
    return h('div', { className: cx('sh-money', 'sh-money-' + kind, p.className) },
      h('div', { className: 'sh-money-l' }, h('span', null, p.label), p.source ? h('span', { className: 'sh-money-src' }, p.source) : null),
      h('span', { className: 'sh-money-amt sh-num' }, kind === 'deduction' ? '−' : '', p.currency ? p.currency + ' ' : '', p.amount));
  }

  function ShipmentCard(p) {
    var t = (p.terms || []);
    return h('article', { className: cx('sh-card', p.className) },
      h('div', { className: 'sh-ship-head' },
        h('h3', { className: 'sh-ship-title' }, p.commodity),
        h(StatusChip, { status: p.status })),
      h('div', { className: 'sh-ship-route' }, p.origin, h(Icon, { name: 'arrow' }), p.destination),
      h('dl', { className: 'sh-ship-grid' },
        h('div', null, h('dt', null, 'Target amount'), h('dd', { className: 'sh-num' }, (p.currency ? p.currency + ' ' : '') + p.targetAmount)),
        h('div', null, h('dt', null, 'Participation'), h('dd', null, p.participation || 'Not participating')),
        t.map(function (x, i) { return h('div', { key: i }, h('dt', null, x.label), h('dd', { className: 'sh-num' }, x.value)); })),
      p.reference ? h('div', { className: 'sh-ship-foot' }, 'Reference ' + p.reference) : null);
  }

  var STEP_LABEL = { done: 'Completed', current: 'In progress', upcoming: 'Upcoming' };
  function Timeline(p) {
    return h('ol', { className: cx('sh-tl', p.className) }, (p.steps || []).map(function (s, i) {
      var st = s.state || 'upcoming';
      return h('li', { key: i, className: 'sh-tl-' + st, 'aria-current': st === 'current' ? 'step' : undefined },
        h('span', { className: 'sh-tl-mark' }, st === 'done' ? h(Icon, { name: 'check', size: 14 }) : null),
        h('div', { className: 'sh-tl-title' }, s.title),
        h('div', { className: 'sh-tl-meta' }, STEP_LABEL[st] + (s.date ? ' · ' + s.date : '')),
        s.detail ? h('div', { className: 'sh-tl-detail' }, s.detail) : null);
    }));
  }

  function EmptyState(p) {
    return h('div', { className: cx('sh-empty', p.className) },
      h(Icon, { name: 'inbox', size: 32 }),
      h('h3', { className: 'sh-empty-title' }, p.title),
      p.body ? h('p', { className: 'sh-empty-body' }, p.body) : null,
      p.action || null);
  }

  window.Shehnat = { Button: Button, StatusChip: StatusChip, KpiCard: KpiCard, MoneyRow: MoneyRow, ShipmentCard: ShipmentCard, Timeline: Timeline, EmptyState: EmptyState };
})();
