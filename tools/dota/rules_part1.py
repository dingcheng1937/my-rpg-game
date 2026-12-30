# -*- coding: utf-8 -*-
"""6.83d hero skill behavior rules, heroes 1-28 (112 skills).

Compact DSL: "target|dtype|op1=...:op2=...|r=range|a=area|d=duration|n=note"
target: unit / point / self / aura / passive / toggle
dtype: phys / magic / pure / none
Mana, cooldown and base range/area/duration are merged from abilities.json.
"""

RULES_1 = {
    # 1 Troll Warlord 巨魔战将
    "A0BE": "toggle|phys|toggle:melee_ranged:buff_as=30/40/50/60:buff_ms=10/20/30/40|r=500",
    "A21L": "point|phys|dmg=25/50/75/100:blind=4:a250|r=750|a=250",
    "A0O0": "passive|none|stack_as=20/30/40/50:stack_max=10",
    "A1EJ": "self|none|buff_as=100:buff_ms=20:unstoppable|d=4/5/6/7",
    # 2 Gyrocopter 矮人直升机
    "A1SO": "self|magic|channel:rocket=8/12/16/20:dmg=8/12/16/20|r=700|d=3",
    "A1SQ": "unit|magic|dmg=150/250/350/450:stun=2/2.3/2.6/3|a250|r=1050|a=250",
    "A229": "passive|phys|cleave=1.0:arc=360",
    "A1T5": "point|magic|dmg=250/350/450:wave2:slow=0.3:dur=2|a450|r=900|a=450|d=2",
    # 3 Lone Druid 德鲁伊
    "A0A5": "self|none|summon=bear:1",
    "A0A8": "self|none|buff_as=20/30/40/50:buff_ms=10/15/20/25:summon_buff|d=6/7/8/9",
    "A1EF": "passive|phys|bonus_dmg=10/20/30/40",
    "A0AG": "self|none|transform:hp=300/500/700:armor=4/6/8|d=30",
    # 4 Naga Siren 娜迦海妖
    "A2KU": "self|none|illusion=2/3/4/5|d=26",
    "A24D": "unit|none|root=2/2.5/3/3.5|r=650",
    "A063": "point|magic|dmg=100/150/200/250:armor=-4:dur=8|a350|r=650|a=350",
    "A07U": "self|none|sleep=6/7/8:a1250|d=6/7/8",
    # 5 Stealth Assassin 隐形刺客
    "A0DZ": "point|none|silence:blind:armor=-5:a350|r=550|a=350|d=6",
    "A0K9": "unit|phys|dmg=30/60/90/120:blink_behind|r=1000",
    "A00J": "passive|phys|backstab=0.4/0.8/1.2/1.6",
    "A0RG": "passive|none|stealth:backstab_amp=1.5",
    # 6 Priestess of the Moon 月之女祭司
    "A0L8": "point|magic|channel:meteor=4/6/8/10:dmg=50/75/100/125|r=900|a=900|d=4",
    "A0LN": "point|magic|dmg=90/160/230/300:stun=2/2.6/3.2/3.8|a250|r=3000|a=250",
    "A0KV": "point|none|dash:slow=0.25:dur=2|r=750",
    "A0KU": "self|none|team_stealth|d=9/11/13/15",
    # 7 Phantom Lancer 幻影长矛手
    "A0DB": "unit|magic|dmg=100/150/200/250:slow=0.25/0.3/0.35/0.4:dur=2:illusion=1|r=800",
    "A10D": "point|none|illusion_charge=1/1/2/2|r=1500",
    "A30C": "passive|none|illusion_chance=0.15/0.2/0.25/0.3:illusion=2/3/4/5",
    "A0YK": "passive|phys|illusion_dmg=3/5/7/9",
    # 8 Dwarven Sniper 矮人狙击手
    "A04P": "point|magic|dmg=40/80/120/160:slow=0.15/0.2/0.25/0.3:armor=-3:dur=4|a450|r=900|a=450",
    "A03U": "passive|phys|crit=1.4/1.6/1.8/2.0:crit_chance=0.2:stun=0.25",
    "A03S": "passive|none|range=75/150/225/300",
    "A2ZO": "unit|phys|dmg=250/350/450|r=3000",
    # 9 Moon Rider 月之骑士
    "A062": "unit|magic|dmg=100/160/220/280|r=700",
    "A042": "passive|phys|bounce=2/3/4/5:damage_scale=0.4/0.5/0.6/0.7",
    "A054": "aura|none|aura_dmg=8/16/24/32|a=900",
    "A041": "point|magic|channel:beam=4/6/8/10:dmg=170/210/250|r=800|a=1000|d=6",
    # 10 Anti-Mage 敌法师
    "A0KY": "passive|phys|manaburn=16/24/32/40",
    "A022": "point|none|blink|r=1000/1150/1300/1450",
    "AEbl": "passive|none|mr=0.2/0.3/0.4/0.5",
    "A2WE": "unit|magic|dmg=manadiff*0.6/0.85/1.1:stun=0.6/1.1/1.6|r=500",
    # 11 Juggernaut 主宰
    "A047": "self|phys|channel:dps=80/110/140/170:invuln:a350|d=5|a=350",
    "A05G": "passive|phys|crit=1.5/2.0/2.5/3.0:crit_chance=0.2",
    "A00K": "point|none|summon=healing_ward:heal=2/3/4/5|r=350|d=25",
    "A0M1": "unit|phys|channel:slash=3/4/5/6:dmg=200:invuln|r=600|d=4",
    # 12 Morphling 变体精灵
    "A0G6": "point|magic|dmg=70/120/170/220|a450|r=1000|a=450",
    "A0G8": "unit|magic|dmg=attr_diff*0.6/0.9/1.2/1.5:stun=0.25/0.5/0.75/1|r=800",
    "A0KX": "self|none|morph:str_agi|d=1",
    "A0FN": "unit|none|copy_illusion=1|r=1000|d=20",
    # 13 Disruptor 干扰者
    "A1SU": "point|magic|dmg=90/150/210/270:delay=0.4|a250|r=800|a=250",
    "A1TV": "unit|none|swap_pos|r=800",
    "A1SW": "point|none|root=2.5/3/3.5/4:a350|r=700|a=350|d=4",
    "A1U6": "point|magic|channel:dps=30/55/80:silence:a400|r=700|a=400|d=5",
    # 14 Keeper of the Light 光之守卫
    "A085": "line|magic|dmg=100/150/200/250:blind=3:a300|r=1600|a=300",
    "A10X": "unit|magic|manaburn=150/250/350/450|r=900",
    "A2XQ": "unit|none|mana=75/150/225/300|r=900",
    "A112": "self|none|transform:aura_mp=3/6/10:hp=300|d=40",
    # 15 Windrunner 风行者
    "A12P": "unit|magic|dmg=50/100/150/200:stun=1.5/2/2.5/3:splash|r=800",
    "A12K": "line|magic|dmg=100/200/300/400|r=2600",
    "A14I": "self|none|buff_ms=100:buff_evasion=1|d=3/4/5/6",
    "A12J": "self|phys|buff_as=100:attack_amp=1.5/2/2.5/3|d=6",
    # 16 Slayer 秀逗魔导士
    "A01F": "cone|magic|dmg=100/170/230/280|r=675|a=275",
    "A027": "point|magic|dmg=90/150/210/280:stun=1.6/1.7/1.8/1.9:delay=0.5|a225|r=600|a=225",
    "A18X": "passive|none|stack_as=15/20/25/30:stack_ms=3/4/5/6",
    "A01P": "unit|magic|dmg=280/420/560|r=600",
    # 17 Silencer 沉默术士
    "A0LZ": "unit|magic|curse=20/30/40/50|r=900|d=8",
    "A2NT": "passive|magic|bonus_dmg=int*0.25/0.35/0.45/0.55",
    "A14L": "unit|none|silence=3/3.5/4/4.5:last_word|r=900",
    "A0L3": "self|none|global_silence=3/4/5",
    # 18 Prophet 先知
    "A21E": "point|none|root=1/2/3/4:summon=tree:wall|r=650",
    "A01O": "point|none|teleport|r=9999",
    "AEfn": "point|none|summon=treant:2/3/4/5|r=650|d=60",
    "A1W8": "self|magic|chain=12/14/16:dmg=70/90/110|r=9999",
    # 19 Lord of Olympus 奥林匹斯之王
    "A020": "unit|magic|dmg=65/100/145/200:chain=3/4/5/6|r=700",
    "A0N5": "point|magic|dmg=90/140/190/240:stun=0.4|a250|r=700|a=250",
    "A2WQ": "passive|magic|aura_dmg=10/15/20/25|a=1200",
    "A29G": "self|magic|global_dmg=225/325/425|r=9999",
    # 20 Holy Knight 圣骑士
    "A0LV": "unit|magic|dmg=25/50/75/100:slow=0.3:dur=2|r=700",
    "A28T": "unit|magic|dmg=150/200/250/300:heal=150/200/250/300:delay=6|r=700",
    "A0LT": "unit|none|convert|r=700",
    "A0KM": "self|none|global_heal=200/300/400:armor=1:dur=8",
    # 21 Faerie Dragon 仙女龙
    "A0S8": "point|magic|dmg=70/140/210/280:blink_to:a250|r=1800|a=250",
    "A0SC": "self|magic|dmg=50/100/150/200:silence=1.5/2/2.5/3:a400|d=4",
    "A0SB": "self|none|invuln|d=2/2.5/3/3.5",
    "A0S9": "point|magic|dmg=100/150/200:root=3/4/5:break_stun=1.5:a450|r=800|a=450",
    # 22 Enchantress 魅惑魔女
    "A0DX": "passive|none|aura_as=-20/30/40/50|a=350",
    "A01B": "unit|none|convert|r=700",
    "A0DW": "self|none|summon=fairy:heal=5/7/9/11|d=12",
    "A0DY": "unit|magic|dmg=maxhp*0.05/0.1/0.15/0.2|r=800",
    # 23 Crystal Maiden 水晶室女
    "A1E9": "point|magic|dmg=80/130/180/230:slow=0.3/0.35/0.4/0.45:dur=5|a450|r=700|a=450",
    "A04C": "unit|magic|stun=1.5/2/2.5/3:dps=70|r=500",
    "AHab": "aura|none|aura_mp=1/1.5/2/2.5|a=900",
    "A03R": "self|magic|channel:field_dmg=105/170/250:slow=0.4:a635|d=4|a=635",
    # 24 Storm Spirit 风暴之灵
    "A14R": "self|magic|dmg=80/120/160/200:residue|r=600",
    "A14P": "passive|magic|overload=25/40/55/70:a250",
    "A14O": "unit|magic|dmg=60/100/140/180:pull=400|r=600",
    "A0QW": "point|magic|dmg=8/12/16/20:blink|r=9999",
    # 25 Alchemist 炼金术士
    "A1NI": "point|magic|dps=12/18/24/30:armor=-3/5/7/9:dur=16:a625|r=900|a=625|d=16",
    "A0IL": "unit|magic|dmg=100/175/250/325:stun=1.5/2/2.5/3:a300|r=600|a=300",
    "A0O3": "passive|none|bonus_gold=6/10/14/18",
    "ANcr": "self|none|transform:as=50/80/110:ms=20/30/40:hp_regen=15/25/35|d=25",
    # 26 Tauren Chieftain 牛头人酋长
    "A1CD": "self|magic|dmg=75/125/175/225:sleep=2/2.5/3/3.5:a550|d=3",
    "A1AA": "unit|none|summon=ancestor_spirit:1|r=600|d=8",
    "A1A8": "aura|none|aura_armor=-5:aura_mr=-0.2|a=900",
    "A1A1": "line|magic|dmg=100/160/220:stun=1.5:slow=0.3:dur=3:a400|r=1400|a=400|d=0.6",
    # 27 Guardian Wisp 守护精灵
    "A1T8": "unit|none|tether:heal=1.5/2/2.5/3|r=700",
    "A1TA": "point|magic|dmg=40/80/120/160:pull:a300|r=1800|a=300|d=1.5",
    "A1TB": "self|magic|overload:dps=0.08:dmg_amp=1.2/1.4/1.6/1.8:a600|d=6|a=600",
    "A28Q": "unit|none|teleport_ally|r=9999",
    # 28 Treant Protector 树精卫士
    "A07Z": "unit|none|stealth:regen=2/4/6/8|r=700|d=10/15/20/25",
    "A01Z": "unit|magic|dps=30/45/60/75:lifesteal:slow=0.2|r=800|d=6",
    "A26N": "unit|none|armor=4/7/10/13:regen=3/5/7/9|r=800|d=16",
    "A2ML": "self|none|root=1.5/2/2.5/3:a800|d=3",
}
