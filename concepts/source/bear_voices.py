#!/usr/bin/env python3
"""The bear's sounds as they are in the game, on one page to listen to:
python3 concepts/source/bear_voices.py screenshots/bear_voices.html"""
import base64
import os
import sys

FOLDER = os.path.join(os.path.dirname(__file__), "../../assets/audio/bear")
ROWS = (
    ("Growl", "While it circles you, and at the edge of the light. Swells, then breaks up.", "growl", 1),
    ("Roar", "When it rushes. Bursts out, then the mouth opens.", "roar", 3),
    ("Bark", "With each swipe.", "bark", 3),
    ("Breath", "When it's near.", "huff", 1),
    ("Hurt", "When a hit staggers it.", "hurt", 2),
    ("Dying", "", "dying", 1),
)


def main():
    rows = []
    for name, about, what, takes in ROWS:
        buttons = ""
        for k in range(1, takes + 1):
            clip = what + (str(k) if takes > 1 else "")
            with open(os.path.join(FOLDER, clip + ".wav"), "rb") as f:
                data = base64.b64encode(f.read()).decode()
            buttons += ('<button data-clip="%s" aria-label="%s %d">%d</button><audio id="%s" preload="auto" '
                        'src="data:audio/wav;base64,%s"></audio>' % (clip, name, k, k, clip, data))
        rows.append("<section><div><h2>%s</h2><p>%s</p></div><nav>%s</nav></section>" % (name, about, buttons))
    with open(sys.argv[1], "w") as f:
        f.write(PAGE.replace("ROWS", "\n".join(rows)))


PAGE = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Bear voice</title><style>
body{background:#0d1211;color:#c9cdbf;font:16px/1.5 system-ui,sans-serif;max-width:820px;margin:0 auto;padding:32px 20px}
h1{font-size:24px;margin:0}h2{font-size:17px;margin:0}p{margin:0;color:#8f9789}header{margin-bottom:24px}
section{display:grid;grid-template-columns:1fr auto;gap:16px;align-items:center;padding:16px 0;border-top:1px solid #26302b}
nav{display:flex;gap:8px}
button{background:#1d2823;color:inherit;border:1px solid #37463e;border-radius:6px;padding:10px 16px;font:inherit;cursor:pointer}
button:hover{background:#283730}button.on{background:#d9b25f;color:#0d1211;border-color:#d9b25f}
button:focus-visible{outline:2px solid #d9b25f;outline-offset:2px}
@media(max-width:640px){section{grid-template-columns:1fr}}
</style><header><h1>Bear voice</h1><p>Use headphones. Each number is a different take; the game picks among them.</p></header>
ROWS
<script>
let now;
document.querySelectorAll('button').forEach(b=>{const a=document.getElementById(b.dataset.clip);
b.onclick=()=>{if(now){now.a.pause();now.a.currentTime=0;now.b.classList.remove('on');const same=now.a===a;now=null;if(same)return}
a.play();b.classList.add('on');now={a,b}};
a.onended=()=>{b.classList.remove('on');now=null}});
</script></html>"""

if __name__ == "__main__":
    main()
