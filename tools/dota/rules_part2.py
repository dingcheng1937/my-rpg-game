# -*- coding: utf-8 -*-
"""6.83d hero skill behavior rules, heroes 29-56 (112 skills)."""

RULES_2 = {
    # 29 Stone Giant 山岭巨人
    "A19Q": "point|magic|dmg=100/150/200/250:stun=1.5/2/2.5/3|a275|r=600|a=275",
    "A0CY": "unit|magic|dmg=75/150/225/300:stun=1/1.5/2/2.5:throw:a275|r=600|a=275",
    "A0LL": "passive|none|armor=2/4/6/8:thorns=10/15/20/25:stun=0.6",
    "A0BZ": "passive|phys|dmg=25/50/75/100:as=-10",
    # 30 Rogue Knight 流浪剑客
    "A190": "unit|magic|dmg=100/150/200/250:stun=2/2.5/3/3.5|r=600",
    "A01K": "passive|phys|cleave=0.4/0.55/0.7/0.85:a=250",
    "A2IS": "self|none|team_armor=4/8/12/16:team_ms=10/12/14/16:dur=10|a=900",
    "A1WH": "self|none|buff_dmg=100/200/300|d=25",
    # 31 Omniknight 全能骑士
    "A08N": "unit|magic|heal=100/150/200/250:dmg=100/150/200/250|r=700",
    "A08V": "unit|none|invuln=5/7/9/11:slow=0.3|r=700",
    "A0ER": "aura|none|aura_slow=0.1/0.16/0.22/0.28|a=900",
    "A06A": "self|none|team_phys_immune=5/6/7/8|a=1200",
    # 32 Beastmaster 兽王
    "A0OO": "line|phys|dmg=50/75/100/125:return|r=1500",
    "A0O1": "aura|none|aura_as=10/20/30/40|a=1000",
    "A0BD": "self|none|summon=boar_hawk:1/1/2/2|d=60",
    "A0O2": "unit|magic|dmg=100/175/250:stun=2/2.5/3:a450:slow=0.3:dur=2|r=600",
    # 33 Centaur Warchief 半人马酋长
    "A2ON": "self|magic|dmg=100/150/200/250:stun=1.5/2/2.5/3:a550|d=2",
    "A00V": "unit|magic|dmg=100/150/200/250:self_dmg=0.5|r=150",
    "A00S": "passive|none|thorns=0.12/0.16/0.2/0.24",
    "A2O6": "self|none|team_ms=100:slow=0.4:dmg=100/150/200:stun=1.2|d=6/7/8",
    # 34 Earthshaker 撼地神牛
    "A0DH": "self|phys|bonus_dmg=40/80/120/160|d=6",
    "A0DL": "line|magic|dmg=75/125/175/225:stun=1/1.4/1.8/2.2:wall|r=1400",
    "A0SK": "passive|magic|aftershock_dmg=50/75/100/125:aftershock_stun=0.3/0.45/0.6/0.75:a=500",
    "A0DJ": "self|magic|dmg=50/80/110:echo=1:a1000|d=2",
    # 35 Admiral 舰队统帅
    "A136": "point|magic|dmg=120/180/240/300:stun=1.5/2/2.5/3:delay=1.2|a300|r=1500|a=300",
    "A13T": "unit|none|mark_x|r=700",
    "A11N": "passive|phys|cleave=0.4/0.6/0.8/1.0:a=500",
    "A11K": "point|magic|dmg=300/400/500:stun=1/1.5/2:ally_buff|a500|r=1000|a=500",
    # 36 Pandaren Brewmaster 熊猫酒仙
    "A06M": "self|magic|dmg=100/150/200/250:slow=0.25/0.3/0.35/0.4:a350|d=3",
    "Acdh": "unit|none|slow=0.15/0.2/0.25/0.3:blind=0.4/0.5/0.6/0.7:a250|r=700|a=250",
    "A0MX": "passive|phys|evasion=0.1/0.15/0.2/0.25:crit=1.5/1.7/2/2.3",
    "A0MQ": "self|none|summon=elementals:3|d=15",
    # 37 Undying 不朽尸王
    "A15S": "point|magic|dmg=40/60/80/100:str_steal=4/6/8/10:dur=8|a400|r=600|a=400",
    "A0R5": "unit|magic|heal=20/30/40/50:chain=4|r=800",
    "A15V": "point|none|summon=tombstone:zombie=4/5/6/7|r=800|d=15",
    "A15J": "self|none|transform:aura_lifesteal=0.15/0.2/0.25:aura_dmg=25/50/75|d=30",
    # 38 Night Stalker 暗夜魔王
    "A086": "unit|magic|dmg=80/120/160/200:stun=1.5/2/2.5/3|r=500",
    "A08E": "unit|none|silence=3/4/5/6:blind=0.5|r=600",
    "A03K": "passive|none|night_ms=30/45/60/75:night_as=20/30/40/50",
    "A02H": "self|none|nightfall|d=50/60/70",
    # 39 Pit Lord 深渊领主
    "A0RA": "point|magic|dmg=35/60/85/110:wave=4|r=900|a=450",
    "A01I": "point|none|root=1/1.5/2/2.5:a350|r=700|a=350",
    "A0R0": "aura|none|aura_dmg=-10/20/30/40|a=900",
    "AIcd": "point|none|teleport_ally|r=9999",
    # 40 Lycanthrope 狼人
    "A03E": "self|none|summon=wolf:2/2/3/3|d=55",
    "A0ZF": "self|none|team_dmg=20/30/40/50:dur=10|a=1200",
    "A093": "aura|none|aura_as=20/30/40/50|a=900",
    "A03D": "self|none|transform:ms=35/40/45/50:as=25/35/45/55:crit=1.5|d=20",
    # 41 Lord of Avernus 地狱领主
    "A0NS": "unit|magic|heal=100/150/200/250:dmg=100/150/200/250|r=600",
    "A0MG": "unit|none|shield=100/150/200/250|r=800|d=10",
    "A0I3": "passive|none|frost_armor:slow=0.15/0.2/0.25/0.3",
    "A0MF": "self|none|borrowed_time:hp=200/300/400|d=4",
    # 42 Lifestealer 噬魂鬼
    "A0SW": "self|none|invuln:as=40/60/80/100|d=3/4/5/6",
    "A0SS": "passive|phys|lifesteal_pct=0.04/0.05/0.06/0.07",
    "A2TT": "unit|none|slow=0.3/0.35/0.4/0.45:open_wound|r=600|d=8",
    "A194": "unit|magic|infest:dmg=150/225/300:a400|r=500",
    # 43 Doom Bringer 末日使者
    "A094": "unit|none|devour:bonus|r=300",
    "A10R": "self|magic|dps=15/25/35/45:buff_ms=15:a600|d=10",
    "A1OP": "unit|magic|dmg=100/150/200/250:level_bonus=50/75/100/125|r=650",
    "A0MU": "unit|magic|dps=30/40/50:doom|r=650|d=12/14/16",
    # 44 Slithereen Guard 鱼人守卫
    "A05C": "self|none|buff_ms=60/80/100/120|d=10",
    "A29K": "self|magic|dmg=80/120/160/200:stun=1/1.4/1.8/2.2:a350|d=2",
    "A0JJ": "passive|phys|bash=0.15/0.2/0.25/0.3:bash_dmg=40:stun=1",
    "A034": "unit|none|armor=-6/9/12/15:dur=12|r=800",
    # 45 Skeleton King 骷髅王
    "AHtb": "unit|magic|dmg=100/150/200/250:stun=1/1.5/2/2.5|r=600",
    "AOcr": "passive|phys|crit=1.5/2/2.5/3:crit_chance=0.15",
    "AUav": "aura|none|aura_lifesteal=0.15/0.2/0.25/0.3|a=900",
    "A01Y": "passive|none|reincarnate=2/2.5/3",
    # 46 Butcher 屠夫
    "A06I": "line|magic|dmg=90/150/210/270:pull|r=1300",
    "A06D": "self|magic|dps=25/35/45/55:slow=0.1/0.15/0.2/0.25:a300|d=3",
    "A0FL": "passive|none|str=4/8/12/16:mr=0.06/0.08/0.1/0.12",
    "A06K": "unit|magic|dps=75/125/175:root|r=150|d=3",
    # 47 Axe 斧王
    "A0I6": "self|none|taunt=2/2.4/2.8/3.2:armor=40:a550|d=2",
    "A0S1": "unit|magic|dps=16/24/32/40|r=900|d=10",
    "A0C6": "passive|pure|helix=75/110/145/180:chance=0.2:a=400",
    "A0E2": "unit|pure|dmg=150/250/300:execute=250/325/400|r=150",
    # 48 Chaos Knight 混沌骑士
    "A03O": "unit|magic|dmg=60/120/180/240:stun=1/1.5/2/2.5|r=800",
    "A03N": "unit|phys|dmg=25/50/75/100:rift|r=800",
    "A0RW": "passive|phys|crit=1.5/2/2.5/3:crit_chance=0.1",
    "A055": "self|none|illusion=1/2/3/4|d=20",
    # 49 Geomancer 地卜师
    "A0N8": "point|none|root=1.5/2/2.5/3:a250|r=500|a=250",
    "A0NB": "point|magic|dmg=50/100/150/200:poof|r=9999",
    "A0N7": "passive|magic|poison=3/6/9/12:slow=0.05/0.08/0.11/0.14:dur=2",
    "A0MW": "passive|none|clone=1/2/3:all_stat=10",
    # 50 Soul Keeper 灵魂守卫
    "A07Q": "self|none|reflection=1:a900|d=7",
    "A1RI": "self|none|illusion=2/3/4/5|d=18",
    "A2KZ": "self|none|transform:range=500:dmg=20/30/40/50|d=40",
    "A0H4": "unit|none|siphon|r=900",
    # 51 Bloodseeker 嗜血狂魔
    "A311": "unit|none|bloodrage:as=25/35/45/55:lifesteal=0.15/0.2/0.25/0.3:silence|r=800|d=8",
    "A0LH": "passive|none|kill_heal=0.25/0.3/0.35/0.4",
    "A0I8": "passive|none|thirst:ms=15/25/35/45",
    "A2X9": "unit|magic|dmg=100/150/200:rupture=0.2/0.3/0.4:silence|r=800|d=7",
    # 52 Netherdrake 冥界亚龙
    "A1A3": "passive|magic|poison=6/12/18/24:slow=0.1/0.15/0.2/0.25:dur=2",
    "A080": "passive|magic|nethertoxin=2/4/6/8",
    "A09V": "passive|none|armor=2/4/6/8:thorns=5/10/15/20:aura_as=-10/20/30/40",
    "A0MM": "unit|magic|dps=20/35/50:slow=0.3/0.45/0.6|r=500|d=5",
    # 53 Nerubian Assassin 地穴刺客
    "A0X7": "line|magic|dmg=80/120/160/200:stun=1/1.5/2/2.5|r=600",
    "A09U": "passive|none|armor=4/8/12/16:thorns=20/30/40/50:stun=0.6",
    "A1H5": "unit|magic|manaburn=100/200/300/400:dmg=0.5|r=700",
    "A2KO": "unit|none|vendetta:amp=0.2/0.3/0.4|r=700|d=20",
    # 54 Bone Fletcher 骷髅射手
    "A04Q": "self|phys|channel:shots=3/4/5/6:dmg=30|r=700|d=3",
    "A025": "toggle|magic|bonus_dmg=20/30/40/50",
    "A030": "self|phys|stealth:ms=15/20/25/30:backstab=30/60/90/120|d=12/14/16/18",
    "A2UO": "unit|none|consume:heal=0.4/0.55/0.7|r=400",
    # 55 Venomancer 剧毒术士
    "A173": "point|magic|dps=12/20/28/36:slow=0.1/0.16/0.22/0.28:a300|r=800|a=300|d=8",
    "A0MY": "passive|magic|poison=6/10/15/20:dur=2",
    "A0MS": "point|none|summon=ward:1/2/3/4|r=800|d=20",
    "A013": "self|magic|dps=35/60/85:slow=0.15:a1200|d=8",
    # 56 Shadow Fiend 影魔
    "A0FU": "point|magic|dmg=75/150/225/300:raze:a450|r=200/450/700|a=450",
    "A0BR": "passive|phys|soul_dmg=2/3/4/5:soul_max=12/20/28/36",
    "A29J": "aura|none|aura_armor=-2/3/4/5|a=900",
    "A0EY": "self|magic|dmg=50/100/150:soul_dmg=18/25/32:slow=0.2/0.25/0.3:dur=5:a900|d=2",
}
