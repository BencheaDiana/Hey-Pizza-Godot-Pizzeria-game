import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

NAVY="#26324A"; AMBER="#B5731A"; BLUE="#3D5A80"; GREY="#8A8F98"; LBL="#444444"

lines = [
 ("{", "punct"),
 ('  "slot_1": {', "slot"),
 ('      "player_name":        "Diana",', "field"),
 ('      "total_points":       1840.0,', "field"),
 ('      "current_day":        12,', "field"),
 ('      "total_cash":         73.50,', "field"),
 ('      "active_orders":      [ {…}, {…} ],', "field"),
 ('      "oven_booster_owned": [true, false, …],', "field"),
 ('      "has_auto_drink":     true,', "field"),
 ('      "ach_perfect_count":  9,', "field"),
 ('      "ach_chef":           false,', "field"),
 ('      …', "field"),
 ('  },', "punct"),
 ('  "slot_2": { … }', "slot"),
 ("}", "punct"),
]
N=len(lines)

fig, ax = plt.subplots(figsize=(11.2, 6.2))
ax.set_xlim(-7.5, 41); ax.set_ylim(-(N-1)-1.2, 1.6); ax.axis("off")

panel = FancyBboxPatch((0.3, -(N-1)-0.55), 22.6, N+0.2,
                       boxstyle="round,pad=0.15,rounding_size=0.35",
                       fc="#FBFBFE", ec="#9DB4D0", lw=1.6, zorder=1)
ax.add_patch(panel)

mono = dict(family="monospace", fontsize=12.5, va="center", zorder=3)
for i,(txt,kind) in enumerate(lines):
    y=-i
    color = AMBER if kind=="slot" else (GREY if kind=="punct" else NAVY)
    ax.text(0.8, y, txt, color=color, fontweight=("bold" if kind=="slot" else "normal"), **mono)

def rbracket(a,b,label):
    xb,xt,xl = 23.6, 23.2, 24.4
    ya,yb=-a,-b; ym=(ya+yb)/2
    ax.plot([xb,xb],[ya,yb],color=AMBER,lw=1.5,zorder=2)
    ax.plot([xt,xb],[ya,ya],color=AMBER,lw=1.5,zorder=2)
    ax.plot([xt,xb],[yb,yb],color=AMBER,lw=1.5,zorder=2)
    ax.plot([xb,xl],[ym,ym],color=AMBER,lw=1.5,zorder=2)
    ax.text(xl+0.3, ym, label, ha="left", va="center", fontsize=11.5, color=LBL, zorder=3)

rbracket(2,4,"player identity & lifetime progress")
rbracket(5,5,"in-game economy")
rbracket(6,6,"live order queue (restored on load)")
rbracket(7,8,"purchased shop upgrades")
rbracket(9,10,"achievement counters & unlock flags")

# left bracket: the two save slots
xb,xt,xl = 0.05, 0.45, -0.7
ya,yb=-1,-13; ym=(ya+yb)/2
ax.plot([xb,xb],[ya,yb],color=BLUE,lw=1.6,zorder=2)
ax.plot([xb,xt],[ya,ya],color=BLUE,lw=1.6,zorder=2)
ax.plot([xb,xt],[yb,yb],color=BLUE,lw=1.6,zorder=2)
ax.plot([xl,xb],[ym,ym],color=BLUE,lw=1.6,zorder=2)
ax.text(xl-0.3, ym, "two named\nsave slots", ha="right", va="center",
        fontsize=11.5, color=BLUE, fontweight="bold", zorder=3)

fig.tight_layout()
fig.savefig("fig3_4_savejson.png", dpi=200, bbox_inches="tight")
fig.savefig("fig3_4_savejson.svg", bbox_inches="tight")
print("saved")
