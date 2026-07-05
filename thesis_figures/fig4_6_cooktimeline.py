import numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

plt.rcParams.update({"font.family":"DejaVu Sans","font.size":11,
                     "axes.edgecolor":"#555555","axes.linewidth":1.0})

fig, ax = plt.subplots(figsize=(8.4,4.6))
xmax, ymax = 14.0, 12.0

# cook-state bands by cooked_time (y)
ax.axhspan(0, 7,  color="#E6F3EA", zorder=0)   # raw
ax.axhspan(7, 10, color="#FCEFCF", zorder=0)   # cooked (good)
ax.axhspan(10, ymax, color="#FBE3DA", zorder=0)# overcooked

# thresholds
for y,lbl in [(7,"cooked  (7 s)"),(10,"overcooked  (10 s)")]:
    ax.axhline(y, ls="--", lw=1.2, color="#888888", zorder=2)
    ax.text(xmax-0.1, y+0.12, lbl, ha="right", va="bottom", fontsize=9.5, color="#555555")

x = np.linspace(0, xmax, 400)
base = np.clip(0.75*x, 0, ymax)
boost= np.clip(3.0*x,  0, ymax)
ax.plot(x, base, color="#3D5A80", lw=2.4, label="base rate  (0.75 cooked-s ⁄ real-s)")
ax.plot(x[boost< ymax+1], boost[boost< ymax+1], color="#C8633A", lw=2.4,
        label="boosted rate  (3.0 cooked-s ⁄ real-s)")

# crossing markers
for rate,col in [(0.75,"#3D5A80"),(3.0,"#C8633A")]:
    for thr in (7,10):
        tx = thr/rate
        if tx<=xmax:
            ax.plot(tx, thr, "o", color=col, ms=6, zorder=5)

# state band labels (left)
for ytxt,txt,c in [(3.5,"RAW","#2E7D55"),(8.5,"COOKED","#B5731A"),(11,"OVERCOOKED","#C8633A")]:
    ax.text(0.2, ytxt, txt, fontsize=10, fontweight="bold", color=c, va="center")

ax.set_xlim(0,xmax); ax.set_ylim(0,ymax)
ax.set_xlabel("real time spent in oven  (seconds)")
ax.set_ylabel("cooked_time  (cooked-seconds)")
ax.set_title("Cook-state accumulation: base vs. boosted oven rate", fontsize=12, pad=10)
ax.legend(loc="lower right", framealpha=0.95, fontsize=9.5)
ax.spines["top"].set_visible(False); ax.spines["right"].set_visible(False)
fig.tight_layout()
fig.savefig("fig4_6_cooktimeline.png", dpi=200)
fig.savefig("fig4_6_cooktimeline.svg")
print("cook timeline saved")
