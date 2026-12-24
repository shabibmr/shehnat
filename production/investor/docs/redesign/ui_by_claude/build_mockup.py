# Writes the Home proposal mockups from the real artwork, fonts and captures.
#   python3 build_mockup.py
from pathlib import Path

A = '../../../assets/redesign'
F = '../../../../packages/shehnat_ui/assets/fonts'

def icon(d, c='currentColor', s=22):
    return (f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" '
            f'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{d}</svg>')

REFRESH = icon('<path d="M20 11a8 8 0 1 0-2.3 5.7"/><path d="M20 4v7h-7"/>')
BELL = icon('<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z"/><path d="M10 21h4"/>')
EYE = icon('<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12z"/><circle cx="12" cy="12" r="2.5"/>')
CHEV = icon('<path d="M9 6l6 6-6 6"/>', s=18)
RISK = icon('<path d="M12 4 2.8 20h18.4z"/><path d="M12 10v4M12 17.2v.1"/>', s=16)

HEADER = f'''<header><div><div class="brand">SHEHNAT</div><h1>Hi, Demo</h1></div>
<div class="act"><span>{REFRESH}</span><span class="bell">{BELL}<b>1</b></span></div></header>'''

def wallet(active):
    return f'''<section class="wallet">
<div class="wtop"><span class="gold">Available · USD</span><span class="open">Open wallet {CHEV}</span><span class="gold">{EYE}</span></div>
<div class="bal"><strong>$50,000.00</strong><img src="{A}/wallet.webp" alt=""></div>
<dl><div><dt>In active shipments</dt><dd>{active}</dd></div>
<div><dt>Posted settlement summary</dt><dd class="words">No posted settlements {CHEV}</dd></div></dl>
<div class="btns"><span class="add">Add funds</span><span class="wd">Withdraw</span></div></section>'''

EMPTY = '''<section class="panel"><div class="ph"><h2>Your shipments</h2><a>View all holdings</a></div>
<div class="kv"><span>Recorded contributions</span><b>$0.00</b></div><p class="muted">No recorded holdings.</p></section>'''

def stages(done):
    return ''.join(f'<i class="{"on" if i < done else ""}"></i>' for i in range(7))

HELD = f'''<section class="panel"><div class="ph"><h2>Your shipments</h2><a>View all holdings</a></div>
<div class="kv"><span>Recorded contributions</span><b>$500.00</b></div>
<div class="hold"><div><div class="hn">Black tea to United Arab Emirates</div><div class="stages">{stages(2)}</div>
<div class="muted">Goods purchased</div></div>{CHEV}</div></section>'''

def card(name, cat, art, share, days, frm, to, funded, deal, qty):
    return f'''<article>
<div class="top"><div><h3>{name}</h3><div class="muted">{cat}</div></div><figure><img src="{A}/{art}.webp" alt=""></figure></div>
<div class="route"><div class="line"><i></i><img src="{A}/ship.webp" alt=""><i></i></div>
<div class="ends"><div><small>From</small>{frm}</div><div><small>To</small>{to}</div></div></div>
<div class="figs"><div><b>{share}</b><span>Investor profit share</span></div>
<div><b>$100.00</b><span>Minimum contribution</span></div>
<div><b>{days} days</b><span>Planned, after full funding</span></div></div>
<div class="fund"><div><b>Funding open</b><span>{funded}% funded</span></div><div class="bar"><i style="width:{funded}%"></i></div></div>
<div class="terms"><div class="kv"><span>Deal Amount (total planned trade cost)</span><b>USD {deal}</b></div>
<div class="kv"><span>Quantity</span><b>{qty}</b></div>
<div class="risk"><span>{RISK} Capital is at risk.</span><a>View opportunity {CHEV}</a></div></div></article>'''

TEA = card('Black tea to United Arab Emirates', 'Coffee and tea', 'coffee', '33%', 31, 'Kenya', 'United Arab Emirates', 84, '176,400.00', '72 MT')
SUGAR = card('Refined sugar to Egypt', 'Pulses and processed foods', 'ship', '35%', 81, 'Brazil', 'Egypt', 69, '108,000.00', '216 MT')
RICE = card('Vietnamese jasmine rice to Malaysia', 'Rice and grains', 'rice', '40%', 36, 'Vietnam', 'Malaysia', 52, '288,000.00', '384 MT')

OPPS = f'''<h2 class="sec">Explore opportunities</h2><div class="rail">{TEA}{SUGAR}</div>
<div class="dots"><i class="on"></i><i></i><i></i></div><a class="all">View all opportunities</a>'''

ACTIVITY = f'''<section class="panel"><div class="ph"><h2>Recent account activity</h2></div>
<div class="ev"><div>Inbox notification delivered<div class="muted">12 Dec, 2:30 PM</div></div>{CHEV}</div>
<div class="ev"><div>Wallet entry posted<div class="muted">11 Dec, 2:30 PM</div></div><b>$50,000.00</b>{CHEV}</div>
<a class="all">Open wallet history</a><a class="all">Open notification inbox</a></section>'''

CSS = f'''
@font-face{{font-family:Inter;src:url({F}/Inter.ttf)}}@font-face{{font-family:Manrope;src:url({F}/Manrope.ttf)}}
*{{box-sizing:border-box;margin:0;padding:0}}
body{{font:14px/20px Inter;color:#202923;background:#F7F8F5;font-variant-numeric:tabular-nums}}
h1,h2,h3,.brand,.bal strong,.figs b{{font-family:Manrope}}
.muted{{color:#58655D;font-size:13px;line-height:18px}} a{{color:#06503A;font-weight:600}}
svg{{vertical-align:middle;flex:none}}
.demo{{background:#043B2B;color:#F7F8F5;text-align:center;font-size:12px;line-height:24px}}
main{{padding:0 16px;display:flex;flex-direction:column;gap:16px}}
header{{display:flex;justify-content:space-between;align-items:center;padding:12px 0 0}}
.brand{{font-size:13px;font-weight:700;color:#06503A}} h1{{font-size:24px;line-height:32px}}
.act{{display:flex}} .act>span{{width:48px;height:48px;display:grid;place-items:center;position:relative}}
.bell b{{position:absolute;top:8px;right:8px;background:#B33A36;color:#fff;font-size:10px;line-height:16px;width:16px;border-radius:8px;text-align:center}}
.wallet{{background:#043B2B;color:#fff;border-radius:20px;padding:12px 20px 20px}}
.wtop{{display:flex;align-items:center;gap:8px;min-height:44px;font-weight:600}} .gold{{color:#BD9E41}}
.wtop .gold:first-child{{flex:1}} .open{{color:#E7EDE8;font-size:13px;margin-right:8px}}
.bal{{display:flex;justify-content:space-between;align-items:center}}
.bal strong{{font-size:40px;line-height:48px;font-weight:700}} .bal img{{width:72px;height:72px;object-fit:contain}}
dl{{margin:8px 0 16px;border-top:1px solid rgba(189,158,65,.55)}}
dl div{{display:flex;justify-content:space-between;align-items:center;gap:12px;min-height:40px;border-bottom:1px solid rgba(231,237,232,.14)}}
dl div:last-child{{border:0}} dt{{color:#E7EDE8;font-size:13px}} dd{{font-weight:600;text-align:right;font-size:16px}} dd.words{{font-size:13px;white-space:nowrap}}
.btns{{display:grid;grid-template-columns:1fr 1fr;gap:8px}}
.btns span{{height:48px;border-radius:8px;display:grid;place-items:center;font-weight:600}}
.add{{background:#BD9E41;color:#202923}} .wd{{border:1px solid #BD9E41;color:#BD9E41}}
.panel,article{{background:#fff;border:1px solid #DCE3DD;border-radius:12px;padding:16px}}
h2{{font-size:18px;line-height:28px}} .ph{{display:flex;justify-content:space-between;align-items:center;margin-bottom:8px}}
.ph a{{font-size:13px}}
.kv{{display:flex;justify-content:space-between;gap:12px;align-items:baseline}} .kv span{{color:#58655D;font-size:13px}} .kv b{{text-align:right;white-space:nowrap}}
.hold{{display:flex;align-items:center;gap:8px;border-top:1px solid #DCE3DD;margin-top:12px;padding-top:12px}}
.hold>div{{flex:1}} .hn{{font-weight:600}} .stages{{display:flex;gap:4px;margin:8px 0 4px}}
.stages i{{flex:1;height:4px;border-radius:2px;background:#E7EDE8}} .stages i.on{{background:#06503A}}
.sec{{margin-bottom:-4px}}
.rail{{display:flex;gap:12px;overflow:hidden;margin-right:-16px;align-items:stretch}}
.rail article{{flex:0 0 326px}}
article{{display:flex;flex-direction:column;gap:16px}}
.top{{display:flex;gap:12px;justify-content:space-between}} h3{{font-size:18px;line-height:24px;margin-bottom:4px}}
figure{{flex:0 0 88px;height:80px;background:#E7EDE8;border-radius:8px;display:grid;place-items:center}} figure img{{width:76px;height:72px;object-fit:contain}}
.line{{display:flex;align-items:center;gap:8px}} .line i{{flex:1;border-top:2px dashed #BD9E41}} .line img{{width:36px;height:28px;object-fit:contain}}
.ends{{display:flex;justify-content:space-between;gap:16px;font-weight:600}} .ends div:last-child{{text-align:right}}
.ends small{{display:block;font-weight:400;color:#58655D;font-size:12px}}
.figs{{display:grid;grid-template-columns:repeat(3,1fr);border-block:1px solid #DCE3DD;padding:12px 0;gap:8px}}
.figs b{{display:block;font-size:20px;line-height:28px;color:#043B2B}} .figs span{{display:block;font-size:12px;line-height:16px;color:#58655D}}
.fund>div:first-child{{display:flex;justify-content:space-between;margin-bottom:8px}} .fund span{{font-weight:600}}
.bar{{height:8px;border-radius:4px;background:#E7EDE8;overflow:hidden}} .bar i{{display:block;height:8px;background:#06503A}}
.terms{{display:flex;flex-direction:column;gap:8px}}
.risk{{display:flex;justify-content:space-between;align-items:center;min-height:44px;border-top:1px solid #DCE3DD;font-size:13px}}
.risk span{{color:#86520E;font-weight:600}} .risk span svg{{margin-right:4px}}
.dots{{display:flex;justify-content:center;gap:6px;margin-top:-4px}} .dots i{{width:6px;height:6px;border-radius:3px;background:#DCE3DD}} .dots i.on{{width:18px;background:#06503A}}
.all{{display:block;text-align:center;min-height:44px;line-height:44px;margin-top:-8px}}
.ev{{display:flex;align-items:center;gap:12px;min-height:56px;border-top:1px solid #DCE3DD}} .ev>div{{flex:1}} .ev+.all{{margin-top:0}}
.phone{{width:390px;position:relative;background:#F7F8F5;overflow:hidden}}
.fold{{height:844px}} .full{{padding-bottom:100px}}
.nav{{position:absolute;left:0;bottom:0;width:390px;height:80px;background:url(before/demo-phone.png) 0 -764px}}
.board{{display:flex;gap:48px;padding:32px;background:#C9CEC9;align-items:flex-start;width:max-content}}
.board h4{{font:600 18px/28px Manrope;margin-bottom:12px}}
.desk{{display:grid;grid-template-columns:200px 440px 1fr;gap:24px;width:1440px;min-height:1100px;padding-right:32px}}
.side{{background:#fff url(before/normal-desktop.png) 0 0;height:240px}}
.col{{display:flex;flex-direction:column;gap:16px;padding-bottom:32px}}
.grid{{display:grid;grid-template-columns:1fr 1fr;gap:16px}} .col .sec{{padding-top:20px;margin:0}}
'''

def page(name, body):
    Path(name).write_text(f'<!doctype html><meta charset="utf-8"><title>{name}</title><style>{CSS}</style>{body}')

def phone(cls, demo, holdings, active, extra=''):
    strip = '<div class="demo">Demo</div>' if demo else ''
    return (f'<div class="phone {cls}">{strip}<main>{HEADER}{wallet(active)}{holdings}{OPPS}{extra}</main>'
            '<div class="nav"></div></div>')

page('compare.html', f'''<div class="board">
<div><h4>Now: first screen</h4><img src="before/demo-phone.png" width="390"></div>
<div><h4>Proposed: first screen</h4>{phone("fold", True, EMPTY, "$0.00")}</div></div>''')
page('full.html', f'''<div class="board">
<div><h4>Proposed: nothing invested yet</h4>{phone("full", True, EMPTY, "$0.00", ACTIVITY)}</div>
<div><h4>Proposed: one shipment held</h4>{phone("full", False, HELD, "$500.00", ACTIVITY)}</div></div>''')
page('desktop.html', f'''<div class="desk"><div class="side"></div>
<div class="col">{HEADER}{wallet("$500.00")}{HELD}{ACTIVITY}</div>
<div class="col"><h2 class="sec">Explore opportunities</h2><div class="grid">{TEA}{SUGAR}{RICE}</div><a class="all">View all opportunities</a></div></div>''')
