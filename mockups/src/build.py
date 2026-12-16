#!/usr/bin/env python3
"""Builds mockups.html from scene.json (meter text and colors produced by the
real add-on code via dump.lua). All art is original CSS/SVG plus SIL OFL fonts.
No Blizzard textures, icons or fonts."""
import html
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "node_modules", "@fontsource")
d = json.load(open(os.path.join(HERE, "scene.json")))
LO, HI = d["edges"]
SMAX = d["scaleMax"]
MELEE = d["melee"]


def E(s):
    return html.escape(str(s), quote=False)


def font(family, pkg, weight=400):
    path = os.path.join(FONTS, pkg, "files", f"{pkg}-latin-{weight}-normal.woff2")
    return f"@font-face{{font-family:'{family}';src:url('file://{path}') format('woff2');font-weight:{weight};}}"


def css_rgb(c, a=1):
    return f"rgba({int(c[0]*255)},{int(c[1]*255)},{int(c[2]*255)},{a})"


RED, YEL, GRN = (1, .16, .12), (1, .82, .08), (.32, 1, .3)

RETICLE = """<svg viewBox='0 0 64 64' class='ico'>
 <defs><radialGradient id='rb' cx='.5' cy='.5' r='.7'><stop offset='0' stop-color='#2c3a22'/><stop offset='1' stop-color='#0b0f08'/></radialGradient></defs>
 <rect width='64' height='64' fill='url(#rb)'/>
 <circle cx='32' cy='32' r='19' fill='none' stroke='#e9dcb5' stroke-width='3'/>
 <circle cx='32' cy='32' r='9' fill='none' stroke='#e9dcb5' stroke-width='2'/>
 <circle cx='32' cy='32' r='2.6' fill='#ff4a2a'/>
 <path d='M32 4v14M32 46v14M4 32h14M46 32h14' stroke='#e9dcb5' stroke-width='3' stroke-linecap='round'/>
</svg>"""

PAW = """<svg viewBox='0 0 20 20' class='paw'><g fill='#e9dcb5'><ellipse cx='10' cy='13' rx='4.6' ry='3.8'/>
<circle cx='4.3' cy='8.6' r='2'/><circle cx='8' cy='5.2' r='2'/><circle cx='12' cy='5.2' r='2'/><circle cx='15.7' cy='8.6' r='2'/></g></svg>"""


def x(yd):
    yd = max(0, min(SMAX, yd))
    return yd / SMAX * 246


def meter(s, scale=1.0, cls=""):
    c = s["color"]
    col = css_rgb(c)
    segs = [(0, MELEE, (0.28, .62, 1), "MELEE"), (MELEE, LO, RED, "DEAD"), (LO, LO + 3, YEL, "CLOSE"),
            (LO + 3, HI - 5, GRN, "SWEET"), (HI - 5, HI, YEL, "EDGE"), (HI, SMAX, RED, "FAR")]
    zone = {"SWEET SPOT": "SWEET", "TOO CLOSE": "CLOSE", "MAX RANGE": "EDGE", "OUT OF RANGE": "FAR"}.get(
        s["label"], "DEAD" if s["label"].startswith("DEAD") else ("MELEE" if s["label"].startswith("MELEE") else ""))
    bar = ""
    for a, b, rgb, z in segs:
        op = 1 if z == zone else .45
        bar += f"<i class='seg' style='left:{x(a):.1f}px;width:{x(b)-x(a):.1f}px;background:{css_rgb(rgb, .32)};opacity:{op}'></i>"
    mn = s["min"] if s["min"] != "null" else None
    mx = s["max"] if s["max"] != "null" else None
    if mn is not None:
        mn = float(mn)
        mxv = float(mx) if mx is not None else SMAX
        bar += f"<i class='span' style='left:{x(mn):.1f}px;width:{max(2, x(mxv)-x(mn)):.1f}px;background:{css_rgb(c, .35)}'></i>"
        ex = x(s["est"])
        bar += f"<i class='mglow' style='left:{ex-8:.1f}px;background:linear-gradient(90deg,{css_rgb(c,0)},{css_rgb(c,.9)},{css_rgb(c,0)})'></i>"
        bar += f"<i class='mark' style='left:{ex-1.5:.1f}px'></i>"
    bar += f"<b class='tick' style='left:{x(LO)-10:.1f}px'>{LO}</b><b class='tick' style='left:{x(HI)-10:.1f}px'>{HI}</b>"
    pet = ""
    if s.get("pet"):
        pet = f"<div class='pet' style='color:{css_rgb(s['petColor'])}'>{PAW}{E(s['pet'])}</div>"
    return f"""<div class='meter {cls}' style='transform:scale({scale});--c:{col}'>
  <div class='glow' style='background:linear-gradient(180deg,{css_rgb(c,.28)},{css_rgb(c,0)})'></div>
  <div class='ring'>{RETICLE}</div>
  <div class='num' style='color:{col}'>{E(s['num'])}<span class='yd'>yd</span></div>
  <div class='lab' style='color:{col}'>{E(s['label'])}</div>
  {pet}
  <div class='bar'>{bar}</div>
</div>"""


FONTFACES = "".join([font("Cinzel", "cinzel", 900), font("Cinzel", "cinzel", 700), font("Belleza", "belleza", 400),
                     font("Oswald", "oswald", 700)])

CSS = FONTFACES + """
*{box-sizing:border-box;margin:0;padding:0}
body{background:#0c0c0c;font-family:Belleza,sans-serif;color:#fff;padding:30px}
.shot{position:relative;overflow:hidden;margin-bottom:40px}
.meter{position:absolute;width:270px;height:104px;transform-origin:top left;
  background:linear-gradient(180deg,rgba(5,5,8,.84),rgba(20,20,26,.74));border:2px solid var(--c);
  box-shadow:0 0 22px -4px var(--c),0 8px 22px rgba(0,0,0,.6)}
.meter .glow{position:absolute;left:0;top:0;right:0;height:64px}
.meter .ring{position:absolute;left:12px;top:12px;width:46px;height:46px;border:2px solid var(--c);margin:-2px}
.meter .ico{width:42px;height:42px;display:block}
.meter .num{position:absolute;left:66px;top:6px;font-size:38px;line-height:44px;font-weight:700;letter-spacing:.5px;
  -webkit-text-stroke:3px #000;paint-order:stroke fill;text-shadow:0 2px 3px #000}
.meter .yd{font-size:14px;color:#d9d9d9;margin-left:4px;-webkit-text-stroke:1.5px #000;paint-order:stroke fill}
.meter .lab{position:absolute;left:67px;top:50px;font-size:12px;letter-spacing:.6px;-webkit-text-stroke:1.5px #000;paint-order:stroke fill}
.meter .pet{position:absolute;right:12px;top:10px;font-size:11px;display:flex;gap:4px;align-items:center;-webkit-text-stroke:1.2px #000;paint-order:stroke fill}
.meter .paw{width:14px;height:14px}
.meter .bar{position:absolute;left:12px;bottom:16px;width:246px;height:12px;background:rgba(0,0,0,.6)}
.meter .bar i,.meter .bar b{position:absolute;top:0;height:12px}
.meter .bar .mark{width:3px;height:22px;top:-5px;background:#fff;box-shadow:0 0 6px #fff}
.meter .bar .mglow{width:16px;height:22px;top:-5px}
.meter .bar .chev{top:-19px;font-size:12px;width:12px;text-align:center;-webkit-text-stroke:1.2px #000;paint-order:stroke fill;font-family:Oswald}
.meter .bar .tick{top:13px;font-size:9px;width:20px;text-align:center;color:#ccc;font-weight:400;-webkit-text-stroke:1px #000;paint-order:stroke fill}
/* original painted dusk scene, no game art */
.scene{background:
  radial-gradient(ellipse at 70% 18%,rgba(255,196,120,.55),rgba(255,140,60,0) 40%),
  linear-gradient(180deg,#24314f 0%,#5b4a6b 38%,#c07a52 62%,#3a2a22 63%,#1f1a14 100%)}
.hills{position:absolute;left:0;right:0;bottom:0;height:52%}
.title{position:absolute;font-family:Cinzel;font-weight:900;color:#f3e6c0;letter-spacing:4px;text-shadow:0 4px 18px rgba(0,0,0,.8),0 0 2px #000}
.tag{position:absolute;font-family:Belleza;color:#f3e6c0;text-shadow:0 2px 8px #000}
.cap{position:absolute;font-family:Cinzel;font-weight:700;color:#f3e6c0;text-align:center;text-shadow:0 2px 8px #000}
.edgefx{position:absolute;inset:0;box-shadow:inset 0 0 120px 40px rgba(255,13,5,.75);pointer-events:none}
.chat{position:absolute;background:rgba(0,0,0,.55);padding:14px 18px;font-size:19px;line-height:28px;border-radius:3px;font-family:Belleza}
.chat .who{color:#9be15d}
.slim{position:absolute;width:220px;height:28px;line-height:28px;text-align:center;font-size:14px;color:#fff;
  -webkit-text-stroke:1.5px #000;paint-order:stroke fill;box-shadow:0 6px 14px rgba(0,0,0,.5)}
.portraitbox{position:absolute;left:90px;top:230px;width:260px;height:90px}
.pimg{position:absolute;left:0;top:0;width:86px;height:86px;border-radius:50%;background:radial-gradient(circle at 40% 35%,#6a5a4a,#1a1410);border:3px solid #b8962e}
.pnum{position:absolute;left:0;top:58px;width:86px;text-align:center;font-size:20px;font-weight:700;-webkit-text-stroke:3px #000;paint-order:stroke fill}
.pname{position:absolute;left:96px;top:20px;width:160px;height:22px;background:linear-gradient(90deg,#3a0d0a,#1a0505);color:#ffd27a;font-size:15px;padding-left:8px;line-height:22px;border:1px solid #6b5420}
.note{position:absolute;font-size:13px;color:rgba(255,255,255,.55)}
"""

HILLS = """<svg class='hills' viewBox='0 0 1600 470' preserveAspectRatio='none'>
<path d='M0 150 C 200 90, 380 160, 560 120 S 900 60, 1120 130 S 1450 90, 1600 120 V470 H0Z' fill='#2b2733'/>
<path d='M0 230 C 260 170, 420 250, 700 200 S 1150 150, 1350 220 S 1550 200, 1600 210 V470 H0Z' fill='#1c1b20'/>
<g fill='#0f0f12'>
 <path d='M120 260 l22 -90 l22 90z'/><path d='M150 262 l30 -120 l30 120z'/><path d='M1380 250 l26 -110 l26 110z'/>
 <path d='M1420 255 l20 -80 l20 80z'/><path d='M1460 250 l30 -130 l30 130z'/>
</g>
<path d='M0 330 C 300 290, 600 340, 900 310 S 1400 300, 1600 320 V470 H0Z' fill='#0a0a0c'/>
</svg>"""


def hero():
    s = d["sweet"]
    return f"""<div class='shot scene' id='hero' style='width:1600px;height:900px'>
{HILLS}
<div class='title' style='left:90px;top:120px;font-size:112px'>BULLSEYE</div>
<div class='tag' style='left:96px;top:260px;font-size:34px'>The live range meter for hunters.</div>
<div class='tag' style='left:96px;top:312px;font-size:24px;opacity:.85'>Yardage to your target, red to yellow to green. Built for WoW Forever.</div>
{meter(s, 2.2, '')}
<style>#hero .meter{{left:840px;top:470px}}</style>
<div class='note' style='right:20px;bottom:12px'>Mockup rendered from the add-on's own output. Background is original art.</div>
</div>"""


def zones():
    keys = [("inmelee", "Melee"), ("dead", "Dead zone"), ("sweet", "Sweet spot"), ("edge", "Max range"), ("far2", "Out of range")]
    html_ = ["<div class='shot' id='zones' style='width:1600px;height:560px;background:linear-gradient(180deg,#1b1d24,#0e0f13)'>",
             "<div class='title' style='left:0;right:0;text-align:center;top:34px;font-size:46px'>RED. YELLOW. GREEN. SHOOT.</div>"]
    for i, (k, cap) in enumerate(keys):
        left = 40 + i * 310
        html_.append(f"<div style='position:absolute;left:{left}px;top:150px'>{meter(d[k], 1.0, '')}</div>")
        html_.append(f"<div class='cap' style='left:{left}px;width:270px;top:282px;font-size:22px'>{E(cap)}</div>")
    html_.append(f"<div class='tag' style='left:0;right:0;text-align:center;top:340px;font-size:20px;opacity:.8'>Zones follow your real Auto Shot range ({LO} to {HI} yards here), talents included.</div>")
    html_.append("<div class='cap' style='left:0;right:0;top:410px;font-size:20px;opacity:.9'>Prefer something tiny? /bullseye compact</div>")
    for i, k in enumerate(["inmelee", "dead", "sweet", "edge", "far2"]):
        sc = d[k]; c = sc["color"]
        lab = sc["label"].split("  ")[0]
        left = 65 + i * 310
        html_.append(f"<div class='slim' style='left:{left}px;top:460px;background:{css_rgb([c[0]*.55, c[1]*.55, c[2]*.55], .85)}'>{E(lab)}&nbsp;&nbsp;&nbsp;{E(sc['num'])} yd</div>")
    html_.append("</div>")
    return "\n".join(html_)


def dead():
    return f"""<div class='shot scene' id='deadzone' style='width:1600px;height:900px'>
{HILLS}
<div class='edgefx'></div>
<div class='title' style='left:0;right:0;text-align:center;top:150px;font-size:96px;color:#ff5a40'>STEP BACK!</div>
<div class='tag' style='left:0;right:0;text-align:center;top:270px;font-size:30px'>Inside {LO} yards your Auto Shot stops. Bullseye flashes the screen and sounds the alarm.</div>
{meter(d['dead'], 2.2, '')}
<style>#deadzone .meter{{left:503px;top:430px}}</style>
</div>"""


def report():
    rep = d["report"].replace("Bullseye: ", "")
    return f"""<div class='shot scene' id='report' style='width:1600px;height:900px'>
{HILLS}
<div class='title' style='left:90px;top:110px;font-size:64px'>HOW CLEAN WAS THAT FIGHT?</div>
<div class='tag' style='left:96px;top:200px;font-size:28px'>After every fight: your time in shooting range, dead zone slips, and your personal best.</div>
<div class='chat' style='left:90px;top:640px;width:1000px'><span class='who'>Bullseye</span>: <span style='color:#ffd02a'>{E(rep.split('%')[0])}%</span>{E('%'.join(rep.split('%')[1:]))}</div>
{meter(d['sweet'], 1.8, '')}
<style>#report .meter{{left:1050px;top:330px}}</style>
</div>"""


def plates():
    # enemies at different distances; text and colors come from the add-on's own output
    rows = [("Plainstrider", d["sweet"], 760, 430, 1.0, True), ("Prairie Wolf", d["dead"], 360, 560, 1.25, False),
            ("Kodo Calf", d["edge"], 1180, 360, .8, False), ("Swoop", d["far2"], 1380, 300, .7, False)]
    out = [f"<div class='shot scene' id='plates' style='width:1600px;height:900px'>{HILLS}",
           "<div class='title' style='left:90px;top:70px;font-size:60px'>YARDAGE ON THE ENEMY</div>",
           "<div class='tag' style='left:96px;top:150px;font-size:26px'>Every enemy nameplate shows its range, color coded. Your target gets the big number.</div>"]
    for name, sc, x0, y0, k, tgt in rows:
        c = css_rgb(sc["color"])
        txt = sc["num"] + (" yd" if tgt else "")
        fs = 30 if tgt else 20
        out.append(f"""<div style='position:absolute;left:{x0}px;top:{y0}px;transform:scale({k});transform-origin:top center;width:180px;margin-left:-90px;text-align:center'>
 <div style='font-size:{fs}px;color:{c};-webkit-text-stroke:{3 if tgt else 2}px #000;paint-order:stroke fill;font-weight:700'>{E(txt)}</div>
 <div style='font-size:14px;color:#ffd0c8;-webkit-text-stroke:1.5px #000;paint-order:stroke fill'>{E(name)}</div>
 <div style='margin:3px auto 0;width:150px;height:12px;background:#000;border:1px solid {"#fff" if tgt else "#222"}'><div style='width:78%;height:100%;background:#c0271b'></div></div>
 <svg viewBox='0 0 120 90' style='width:150px;margin-top:18px'><ellipse cx='60' cy='80' rx='46' ry='7' fill='rgba(0,0,0,.45)'/>
 <path d='M18 70 C 20 40, 45 26, 70 30 C 92 33, 104 48, 102 70 L 92 70 L 90 58 L 34 58 L 30 70 Z' fill='#191617'/>
 <path d='M96 40 l14 -10 l-4 16z' fill='#191617'/><circle cx='92' cy='44' r='2.2' fill='#e04030'/></svg>
</div>""")
    out.append("<div class='portraitbox'><div class='pimg'></div><div class='pnum' style='color:%s'>%s</div><div class='pname'>Plainstrider</div></div>" % (css_rgb(d["sweet"]["color"]), E(d["sweet"]["num"])))
    out.append("<div class='note' style='right:20px;bottom:12px'>Mockup rendered from the add-on's own output. Original art.</div></div>")
    return "\n".join(out)


def coach():
    rows = [("MOVE", .35, (0.32, 1, 0.3), "Early in the swing: move freely"),
            ("STAND STILL", .9, (1, .82, .08), "Last half second: hold still or the shot waits"),
            ("NOT SHOOTING  start Auto Shot!", 1, (1, .16, .12), "In range, but Auto Shot stopped: Bullseye shouts")]
    out = [f"<div class='shot scene' id='coach' style='width:1600px;height:900px'>{HILLS}",
           "<div class='title' style='left:90px;top:80px;font-size:64px'>SHOT COACH</div>",
           "<div class='tag' style='left:96px;top:165px;font-size:26px'>An Auto Shot timer that tells you when to move, when to stand still, and when you've stopped shooting.</div>"]
    for i, (txt, fill, c, cap) in enumerate(rows):
        y = 280 + i * 190
        out.append(f"<div style='position:absolute;left:150px;top:{y}px;width:{246*2.2}px;height:{14*2.2}px;background:rgba(0,0,0,.7)'>"
                   f"<div style='position:absolute;right:0;top:0;bottom:0;width:{0.5/3*100:.1f}%;background:rgba(255,209,20,.25)'></div>"
                   f"<div style='position:absolute;left:0;top:0;bottom:0;width:{fill*100:.0f}%;background:{css_rgb(c,.8)}'></div>"
                   f"<div style='position:absolute;inset:0;text-align:center;line-height:{14*2.2}px;font-size:{11*2.2:.0f}px;color:#fff;-webkit-text-stroke:2px #000;paint-order:stroke fill'>{E(txt)}</div></div>")
        out.append(f"<div class='tag' style='left:{150+246*2.2+40}px;top:{y-2}px;font-size:26px'>{E(cap)}</div>")
    out.append("<div class='note' style='right:20px;bottom:12px'>Mockup drawn to match the add-on's layout. Original art.</div></div>")
    return "\n".join(out)


page = f"<!doctype html><html><head><meta charset='utf-8'><style>{CSS}</style></head><body>{hero()}{zones()}{dead()}{report()}{plates()}{coach()}</body></html>"
open(os.path.join(HERE, "mockups.html"), "w").write(page)
print("wrote mockups.html")
