# -*- coding: utf-8 -*-
"""6.83d hero skill behavior rules, heroes 57-84 (112 skills)."""

RULES_3 = {
    # 57 Nerubian Weaver 地穴编织者
    "A1QW": "self|magic|dps=15/25/35/45:armor=-2:a350|d=6",
    "A0CA": "self|none|stealth:ms=60/80/100/120|d=4/5/6/7",
    "A0CG": "passive|phys|double=1",
    "A0CT": "self|none|time_lapse|d=5",
    # 58 Broodmother 育母蜘蛛
    "A0WQ": "passive|none|spiderling=1/2/2/3:dur=8",
    "A0BK": "point|none|web:ms=30:regen=3/5/7/9:a400|r=600|d=80",
    "A0BH": "passive|phys|poison=5/10/15/20:slow=0.1/0.15/0.2/0.25:blind=0.3",
    "A2ZS": "self|none|transform:dmg=40/70/100:lifesteal=0.4/0.55/0.7|d=12",
    # 59 Spectre 幽鬼
    "A0FX": "line|magic|dmg=50/100/150/200:slow=0.2/0.25/0.3/0.35:dur=5|r=1200",
    "A0NA": "passive|phys|desolate=20/40/60/80",
    "A0HW": "passive|none|refract=0.1/0.14/0.18/0.22:a=1000",
    "A0H9": "self|none|global_haunt:slow=0.2/0.3/0.4:illusion=1|d=7/8/9",
    # 60 Phantom Assassin 幻影刺客
    "A0YM": "unit|magic|dmg=40/80/120/160:slow=0.3/0.4/0.5/0.6:dur=2|r=1200",
    "A0PL": "passive|none|evasion=0.15/0.2/0.25/0.3",
    "A03P": "unit|phys|dmg=30/60/90/120:blink|r=1000",
    "A03Q": "passive|phys|crit=2.5/3.5/4.5:crit_chance=0.15",
    # 61 Necrolyte 死灵法师
    "A067": "self|magic|dmg=70/110/150/195:heal=30/45/60/75:a450|d=2",
    "A05V": "aura|magic|aura_hp_pct=0.006/0.01/0.014/0.018|a=1000",
    "A060": "passive|none|kill_mp=6/10/14/18:kill_hp=2/3/4/5",
    "A01N": "unit|pure|dmg=missing_hp*0.4/0.6/0.8:execute|r=600",
    # 62 Shadow Demon 暗影恶魔
    "A1S4": "unit|none|root=2.5:illusion=2|r=700",
    "A1S8": "unit|none|amp=0.2/0.3/0.4/0.5|r=800|d=15",
    "A2XI": "unit|magic|dps=15/25/35/45:stack=5|r=800|d=10",
    "A1SB": "unit|magic|dmg=100/150/200:slow=0.3/0.4/0.5:purge|r=800|d=5",
    # 63 Enigma 谜团
    "A0I7": "point|magic|dmg=50/100/150/200:stun=1/1.5/2/2.5:a400|r=700|a=400",
    "A180": "unit|none|convert:spawn=1/2/3/4|r=600",
    "A0B1": "point|magic|dps=maxhp*0.025/0.035/0.045:a450|r=800|a=450|d=8",
    "A1BX": "point|magic|channel:pull:dps=50/75/100:a550|r=700|a=550|d=4/4.5/5",
    # 64 Warlock 术士
    "A0J5": "unit|none|fatal_bonds:chain=3/4/5/6|r=800|d=12",
    "A0AS": "unit|magic|heal=80/130/180/230:dmg=80/130/180/230|r=800",
    "A06P": "point|magic|dps=15/25/35/45:slow=0.2/0.3/0.4/0.5:a600|r=900|a=600|d=8",
    "S008": "point|magic|dmg=100/150/200:summon=inferno:1|a600|r=1200|a=600",
    # 65 Bane Elemental 祸乱之源
    "A02Q": "unit|none|dmg=-20/40/60/80:slow=0.1|r=800|d=8",
    "A0GK": "unit|magic|dmg=90/140/190/240:heal=90/140/190/240|r=600",
    "A2OI": "unit|none|sleep=3/3.5/4/4.5|r=700",
    "A04Y": "unit|magic|channel:dps=65/90/115:root|r=600|d=5",
    # 66 Oblivion 湮灭法师（遗忘法师 Pugna）
    "A09D": "point|magic|dmg=120/175/230/285:a250|r=750|a=250",
    "A0MT": "unit|none|decrepify:phys_immune|r=700|d=3/4/5/6",
    "A2TD": "point|none|summon=nether_ward:1|r=600|d=25",
    "A0CC": "unit|magic|channel:dps=20/30/40/50:heal|r=900|d=6",
    # 67 Lich 巫妖
    "A053": "point|magic|dmg=75/110/150/185:slow=0.3/0.35/0.4/0.45:dur=4|a400|r=600|a=400",
    "A07F": "unit|none|armor=3/6/9/12:frost_armor|r=800|d=40",
    "A08R": "unit|none|sacrifice:mana=0.7|r=400",
    "A05T": "unit|magic|dmg=60/90/120:chain=4/6/8:slow=0.3:dur=3|r=800",
    # 68 Death Prophet 死亡先知
    "A02C": "line|magic|dmg=40/65/90/115:wave=2|r=900",
    "A02M": "point|none|silence=2/3/4/5:a450|r=800|a=450",
    "A0P6": "passive|none|ms=10/15/20/25:mp_regen=2/4/6/8",
    "A073": "self|none|summon=exorcism:4/8/12/16|d=30",
    # 69 Dark Seer 黑暗贤者
    "A0QK": "point|magic|dmg=100/160/220/280:pull=300:silence=1:a550|r=700|a=550",
    "A0R7": "unit|magic|dps=25/40/55/70:a350|r=800|d=15",
    "A0QG": "unit|none|buff_ms=150/200/250/300|r=800|d=3/4/5/6",
    "A0QE": "point|none|wall:illusion=1|r=900|d=12",
    # 70 Queen of Pain 痛苦女王
    "A0Q7": "unit|magic|dmg=50/75/100/125:dps=15/25/35/45:slow=0.2/0.3/0.4/0.5|r=700|d=7",
    "A0ME": "point|none|blink|r=900/1100/1300/1500",
    "A04A": "self|magic|dmg=75/125/175/225:a475|d=2",
    "A306": "line|magic|dmg=280/360/440:return|r=900",
    # 71 Demon Witch 恶魔巫师
    "A0X5": "line|magic|dmg=80/120/160/200:stun=1/1.5/2/2.5|r=700",
    "A0MN": "unit|none|hex=1.5/2/2.5/3|r=600",
    "A02N": "unit|magic|manadrain=20/40/60/80|r=700|d=4",
    "A095": "unit|magic|dmg=500/650/800|r=900",
    # 72 Obsidian Destroyer 黑曜毁灭者
    "A0OK": "passive|magic|arcane=int*0.5/0.7/0.9/1.1",
    "A0OJ": "unit|none|astral=1/2/2.5/3:int_steal=3|r=700",
    "A0OI": "aura|none|aura_mp=1/2/3/4|a=900",
    "A0IF": "point|magic|dmg=int_diff*8/10/12|a750|r=800|a=750",
    # 73 Bounty Hunter 赏金猎人
    "A1IQ": "unit|magic|dmg=50/100/150/200:slow=0.15:dur=2|r=700",
    "A07A": "passive|phys|crit=1.5/2/2.5/3:crit_chance=0.1",
    "A004": "self|phys|stealth:ms=25/30/35/40:backstab=40/80/120/160|d=10/12/14/16",
    "A0B4": "unit|none|track:bonus_gold=40/65/90|r=1200|d=20",
    # 74 Ursa Warrior 熊战士
    "A1P9": "self|magic|dmg=60/100/140/180:slow=0.25/0.3/0.35/0.4:a300|d=2",
    "A0LC": "self|none|buff_as=400|d=3/4/5/6",
    "A03Y": "passive|phys|stack_dmg=8/14/20/26:stack_max=12",
    "A2X2": "self|none|buff_dmg=maxhp*0.06/0.08/0.10|d=8",
    # 75 Templar Assassin 圣堂刺客
    "A0RP": "self|none|shield=50/100/150/200:buff_dmg=20/35/50/65|d=6/8/10/12",
    "A0RO": "self|phys|stealth:armor=-5/8/11/14:dur=7|d=60",
    "A1EA": "passive|phys|splash=0.4/0.5/0.6/0.7:a=250",
    "A0RV": "point|none|trap:slow=0.3/0.4/0.5/0.6:dur=3:a300|r=900|d=30",
    # 76 Drow Ranger 卓尔游侠
    "A2WF": "toggle|magic|slow=0.15/0.2/0.25/0.3:dur=2",
    "A2O2": "self|none|push=300:silence=1/1.5/2/2.5:a350|d=2",
    "A026": "aura|none|aura_ranged_dmg=7/14/21/28|a=900",
    "A0VC": "passive|none|agi=15/30/45/60",
    # 77 Ember Spirit 灰烬之灵
    "A2H0": "line|magic|dmg=80/120/160/200:chain|r=900",
    "A2H3": "point|phys|dmg=70/100/130/160:slash|r=900",
    "A2HS": "self|magic|dps=30/45/60/75:buff_ms=20:a550|d=8",
    "A2JK": "point|magic|dmg=100/150/200:remnant|r=650|d=25",
    # 78 Vengeful Spirit 复仇之魂
    "A02A": "unit|magic|dmg=100/150/200/250:stun=1/1.4/1.8/2.2|r=700",
    "ACac": "line|none|armor=-2/3/4/5:dur=8|r=1400",
    "A17O": "aura|none|aura_dmg=8/16/24/32|a=900",
    "A0IN": "unit|none|swap_pos|r=900",
    # 79 Winter Wyvern 寒冬飞龙
    "A2LA": "unit|magic|dps=10/16/22/28:slow=0.2/0.25/0.3/0.35|r=700|d=6",
    "A2LB": "unit|magic|dmg=60/100/140/180:slow=0.3/0.35/0.4/0.45:dur=3:a300|r=1200",
    "A0Z0": "unit|none|invuln:heal=0.05/0.07/0.09/0.11|r=800|d=4",
    "A2NE": "point|none|winter_curse=2.5/3.5/4.5:a600|r=900",
    # 80 Ancient Apparition 远古冰魄
    "A1HS": "unit|magic|dmg=50/100/150/200:stun=1/1.5/2/2.5|r=800|d=5",
    "A1MG": "point|none|slow=0.15/0.2/0.25/0.3:aura_mr=-0.1/0.15/0.2/0.25:a500|r=900|a=500|d=8",
    "A1MI": "passive|magic|bonus_dmg=30/45/60/75:slow=0.2:dur=2",
    "A1HQ": "point|magic|dmg=80/120/160:noheal=10:execute:a400|r=9999|a=400",
    # 81 Necro'lic 死灵飞龙
    "A08X": "unit|magic|drain_as=20/30/40/50:drain_ms=15/20/25/30|r=600|d=6",
    "A1NE": "unit|magic|dmg=60/90/120/150:soul=25/35/45|r=800",
    "A0VX": "passive|none|armor=2/4/6/8:mr=0.06/0.1/0.14/0.18",
    "A1NA": "self|none|summon=familiar:2|d=35",
    # 82 Batrider 蝙蝠骑士
    "A1EL": "unit|magic|dps=15/25/35/45:slow=0.15/0.2/0.25/0.3|r=800|d=6",
    "A19V": "line|magic|dmg=75/125/175/225|r=900",
    "A19Z": "self|magic|dps=20/30/40/50:fly|d=10",
    "A19O": "unit|none|flaming_lasso|r=400|d=3/3.5/4",
    # 83 Invoker 祈求者
    "A21Y": "passive|none|orb_str=2",
    "A21X": "passive|none|orb_agi=2:orb_ms=10",
    "A21W": "passive|none|orb_int=2:orb_dmg=3",
    "A21V": "self|none|invoke:quas=1/wex=1/exort=1",
    # 84 Shadow Priest 暗影牧师
    "A10L": "unit|magic|dmg=30/40/50/60:dps=15/20/25/30|r=800|d=6",
    "A0OR": "unit|none|shallow_grave=4/5/6/7|r=800",
    "A10Q": "unit|magic|heal=45/65/85/105:dmg=45/65/85/105:chain=3/4/5/6|r=700",
    "A2X6": "point|none|armor=3/5/7/9:weave:a500|r=800|a=500|d=12",
}
