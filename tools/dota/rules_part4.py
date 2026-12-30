# -*- coding: utf-8 -*-
"""6.83d hero skill behavior rules, heroes 85-112 (112 skills)."""

RULES_4 = {
    # 85 Tormented Soul 受折磨的灵魂
    "A20T": "point|magic|dmg=70/120/170/220:stun=1/1.5/2/2.5:delay=0.6:a300|r=700|a=300",
    "A06W": "point|magic|dps=20/35/50/65:a375|r=800|a=375|d=8",
    "A06V": "unit|magic|dmg=30/50/70/90:chain=3/4/5/6|r=700",
    "A21F": "self|magic|dps=30/50/70/90:a400|d=10",
    # 86 Witch Doctor 巫医
    "A0NO": "unit|magic|dmg=60/80/100/120:stun=1/1.4/1.8/2.2:chain=3/4/5/6|r=700",
    "A0NM": "point|none|heal=16/24/32/40:a550|r=800|a=550|d=8",
    "A0NT": "point|none|amp=0.15/0.2/0.25/0.3:a550|r=700|a=550|d=12",
    "A0NE": "self|none|channel:summon=death_ward:dps=65/90/115|r=700|d=8",
    # 87 Tuskarr 巨牙海民
    "A1YO": "line|magic|dmg=50/100/150/200:slow=0.25/0.3/0.35/0.4:dur=3|r=1500",
    "A1YQ": "point|magic|dmg=50/80/110/140:stun=1/1.4/1.8/2.2:a250|r=800|a=250",
    "A1S7": "point|none|summon=ice_fragment:slow=0.15/0.2/0.25/0.3:a300|r=600|d=15",
    "A1YR": "self|phys|crit=2.0/2.5/3.0:stun=1|d=4",
    # 88 Bristleback 刚背兽
    "A0FV": "unit|magic|slow=0.1/0.15/0.2/0.25:armor=-2:dur=4|r=600",
    "A0M3": "self|magic|dmg=20/30/40/50:stack=6:a300|d=2",
    "A0GP": "passive|none|back_reduce=0.4/0.5/0.6/0.7:side_reduce=0.15/0.2/0.25/0.3",
    "A0FW": "passive|none|stack_armor=1/2/3/4:stack_dmg=3/6/9/12:stack_max=10",
    # 89 Sacred Warrior 神灵武士
    "A0QR": "unit|none|heal=120/180/240/300:as=20/30/40/50|r=700|d=8",
    "A0QQ": "toggle|magic|self_dmg=15:dps=5/10/15/20",
    "A0QN": "passive|none|low_hp_as=10/20/30/40:low_hp_mr=0.05/0.1/0.15/0.2",
    "A0QP": "unit|magic|dmg=175/250/325:self_dmg=0.4|r=550",
    # 90 Clockwerk Goblin 发条地精
    "A0Z8": "self|magic|dps=20/30/40/50:a300|d=6",
    "A0Z6": "self|magic|root=2/2.5/3/3.5:dmg=50/75/100/125:a350|d=3",
    "A0Z5": "point|magic|dmg=80/120/160/200:a300|r=9999",
    "A0Z4": "point|magic|dmg=75/125/175/225:stun=1/1.5/2/2.5:hook|r=2000",
    # 91 Goblin Shredder 地精撕裂者
    "A2FK": "self|magic|dmg=75/110/145/180:stat=-3/5/7/9:a350|d=2",
    "A2E3": "point|phys|channel:dps=40/60/80/100:heal=0.25|r=550|d=3",
    "A2E4": "passive|none|stack_armor=1/1.5/2/2.5:regen=1/2/3/4",
    "A2E5": "line|phys|dmg=50/75/100/125:return|r=1200",
    # 92 Phoenix 凤凰
    "A1YX": "line|magic|dmg=50/80/110/140:slow=0.2:dur=2|r=1200",
    "A1RK": "self|magic|summon=fire_spirit:4:dps=20/30/40/50|d=16",
    "A1YY": "line|magic|dps=30/45/60/75:heal=20/30/40/50|r=1300|d=6",
    "A1RJ": "self|magic|dmg=100/150/200:stun=1.5/2/2.5:a1200|d=6",
    # 93 Legion Commander 军团指挥官
    "A2CI": "point|magic|dmg=60/100/140/180:slow=0.2/0.25/0.3/0.35:dur=3:a450|r=700|a=450",
    "A2EY": "unit|none|purge:buff_as=40/60/80/100:buff_ms=15|r=800|d=5",
    "A2J2": "passive|phys|moment=0.15/0.2/0.25/0.3:dmg=30/50/70/90",
    "A2JB": "unit|none|duel|r=550|d=4/4.5/5",
    # 94 Dragon Knight 龙骑士
    "A03G": "cone|magic|dmg=60/100/140/180|r=600",
    "A03F": "unit|magic|dmg=50/100/150/200:stun=1.5/2/2.5/3|r=500",
    "A2AI": "passive|none|armor=3/6/9/12:hp_regen=4/7/10/13",
    "A0CL": "self|none|transform:range=500:splash=0.4:dmg=15/25/35|d=40",
    # 95 Earth Spirit 大地之灵
    "A2TJ": "point|magic|dmg=50/100/150/200:stun=1/1.4/1.8/2.2:a250|r=800|a=250",
    "A2QI": "point|magic|dmg=40/80/120/160:stun=1/1.5/2/2.5:roll|r=1200",
    "A2UU": "unit|magic|dmg=50/100/150/200:pull|r=1000",
    "A2TI": "self|magic|silence=2/2.5/3/3.5:a500|d=3",
    # 96 Oracle 神谕者
    "A2TF": "line|magic|dmg=100/150/200/250:disarm=1.5/2/2.5/3|r=1600",
    "A2QT": "unit|none|fates_edict:phys_immune|r=800|d=4/5/6/7",
    "A2T5": "unit|magic|dmg=90/130/170/210:heal=30/45/60/75:dur=6|r=700",
    "A2SG": "unit|none|heal=100/150/200/250:false_promise|r=800|d=8",
    # 97 Skywrath Mage 天怒法师
    "A2BE": "unit|magic|dmg=40/65/90/115|r=1200",
    "A2HN": "line|magic|dmg=60/100/140/180:silence=1.5/2/2.5/3|r=1400",
    "A2BG": "unit|none|aura_mr=-0.12/0.16/0.2/0.24:silence=1.5/2/2.5/3|r=800",
    "A2IT": "unit|magic|channel:dps=65/100/135|r=900|d=3/3.5/4",
    # 98 Grand Magus 大魔导师
    "A27F": "unit|none|lift:stun=1/1.25/1.5/1.75:dmg=35/60/85/110|r=550",
    "A27G": "line|magic|dmg=60/110/160/210:dmg_debuff=-12/18/24/30:dur=8|r=1200",
    "A27H": "point|none|spell_steal_aura:a300|r=900|d=5",
    "A27V": "unit|none|steal_spell|r=1000",
    # 99 Goblin Techies 地精工程师
    "A06H": "point|magic|mine=50/100/150/200|r=500|d=90",
    "A05J": "point|none|trap:stun=2/3/4/5:dmg=50|r=500|d=90",
    "A06B": "self|magic|dmg=300/450/600:self_kill:a400|d=2",
    "A0AK": "point|magic|dmg=150/250/350:a400|r=700|d=90",
    # 100 Ogre Magi 食人魔魔法师
    "A011": "unit|magic|dmg=80/120/160/200:stun=0.6/0.7/0.8/0.9|r=600",
    "A04W": "unit|magic|dps=16/24/32/40:slow=0.1/0.14/0.18/0.22|r=700|d=4",
    "A083": "unit|none|buff_as=20/30/40/50:buff_ms=8/10/12/14|r=700|d=12",
    "A088": "passive|none|multicast=0.2/0.3/0.4",
    # 101 Tinker 地精修补匠
    "A065": "unit|magic|dmg=80/140/200/260:blind=3|r=700",
    "A049": "self|magic|dmg=100/150/200/250:homing=1/1/2/2|r=9999",
    "A05E": "line|phys|dmg=20/30/40/50:robots=4/6/8/10|r=1800",
    "A0BQ": "self|none|rearm|d=1",
    # 102 Twin Head Dragon 双头龙
    "A0O7": "point|magic|dmg=50/80/110/140:slow=0.2/0.25/0.3/0.35:dur=4:a300|r=900",
    "A0O6": "line|magic|dmg=25/50/75/100:stun=1/1.4/1.8/2.2:delay=0.5|r=1200",
    "A2VO": "passive|magic|dps=10/15/20/25:a250",
    "A0O5": "self|magic|channel:dps=50/80/110:disarm:a600|d=5",
    # 103 Shadow Shaman 暗影萨满
    "A00P": "point|magic|dmg=75/125/175/225:a350|r=700|a=350",
    "A0RX": "unit|none|hex=1.25/1.75/2.25/2.75|r=700",
    "A010": "unit|magic|channel:dps=40/60/80/100:root|r=550|d=2.5/3/3.5/4",
    "A00H": "point|none|summon=serpent_ward:6|r=550|d=40",
    # 104 Spiritbreaker 裂魂人
    "A1P8": "unit|magic|dmg=75/125/175/225:stun=1.2/1.6/2/2.4:charge|r=9999",
    "A0G4": "passive|none|ms=10/15/20/25",
    "A0G5": "passive|phys|bash=0.1/0.12/0.14/0.16:bash_dmg=20/35/50/65:stun=0.8/1/1.2/1.4",
    "A30F": "unit|magic|dmg=75/125/175:stun=1/1.5/2:blink|r=900",
    # 105 Magnataur 半人猛犸
    "A02S": "line|magic|dmg=75/125/175/225|r=1200",
    "A037": "unit|none|buff_dmg=10/20/30/40:cleave=0.3/0.4/0.5/0.6|r=800|d=12",
    "A1RD": "point|magic|dmg=40/60/80/100:push|r=1000",
    "A29L": "self|magic|dmg=50/75/100:pull=500:stun=1.5/2/2.5:a550|d=2",
    # 106 Sand King 沙王
    "A06R": "line|magic|dmg=70/120/170/220:stun=1/1.5/2/2.5|r=700",
    "A0H0": "self|magic|dps=25/40/55/70:stealth:a350|d=5",
    "A06O": "passive|magic|corrosive=10/15/20/25:a250",
    "A0FA": "self|magic|channel:wave=6/8/10:dmg=55/80/105:stun=0.4:a600|d=2/2.4/2.8",
    # 107 Tidehunter 潮汐猎人
    "A29I": "unit|magic|dmg=80/130/180/230:slow=0.2/0.25/0.3/0.35:armor=-3:dur=4|r=700",
    "A226": "passive|none|damage_reduce=12/20/28/36",
    "A046": "self|phys|dmg=60/90/120/150:a300|d=2",
    "A04E": "self|magic|dmg=100/150/200:stun=1.5/2/2.5:a1050|d=2",
    # 108 Arc Warden 弧光守望者
    "A2LL": "unit|magic|dps=20/30/40/50:slow=0.2/0.25/0.3/0.35:silence|r=900|d=4",
    "A2LM": "point|none|invuln:buff_as=30/50/70/90:a350|r=800|d=3/4/5/6",
    "A2M0": "point|none|summon=spark:wisp=1/2/3/4|r=1200|d=20",
    "A2M1": "self|none|clone_tempest=1|d=15/18/21",
    # 109 Faceless Void 虚空假面
    "A081": "point|none|time_walk:heal=0.05/0.07/0.09/0.11|r=1000",
    "A0CZ": "passive|none|backtrack=0.1/0.15/0.2/0.25",
    "A0LK": "passive|phys|bash=0.1/0.15/0.2/0.25:bash_dmg=40/60/80/100:stun=1",
    "A0J1": "point|none|time_dilation=2/2.5/3:a550|r=600",
    # 110 Gorgon 蛇发女妖
    "A1AT": "toggle|phys|split_arrow=3/4/5/6:scale=0.5",
    "A0G2": "unit|magic|dmg=50/75/100/125:manaburn=25/40/55/70:chain=3/4/5/6|r=700",
    "A0MP": "passive|none|mana_shield=0.4/0.5/0.6/0.7",
    "A1C0": "self|none|stone_gaze=2/2.5/3:scale=0.5:a1200|d=3",
    # 111 Lightning Revenant 闪电幽魂
    "A1E7": "self|magic|dmg=40/65/90/115:expand:a600|d=2",
    "A1DP": "unit|magic|drain_dmg=5/8/11/14|r=700|d=8",
    "A1E6": "passive|magic|unstable=10/20/30/40",
    "A1AO": "aura|magic|aura_dps=15/25/35/45|a=600",
    # 112 Murloc Nightcrawler 鱼人夜行者
    "A1IM": "self|none|purge:self_dmg=50:heal=60/90/120/150:ms=30/40/50/60|d=3/4/5/6",
    "A1HR": "unit|none|stat_steal=2/3/4/5:all_stat|r=700|d=15",
    "A1IN": "unit|magic|dmg=40/60/80/100:leash=2/2.5/3/3.5|r=800",
    "A1J7": "self|none|stealth:ms=30/40/50:hp_regen=0.03/0.05/0.07:passive_attack|d=5/6/7",
}
