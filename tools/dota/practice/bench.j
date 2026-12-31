// Local, single-player practice only. The map owns hero selection, spells
// and damage. These observers never change a spell target or damage value.
globals
    unit D1LabHero = null
    unit D1LabTarget = null
    timer D1LabClock = null
    hashtable D1LabCasts = null
    trigger D1LabHits = null
    real D1LabBegin = 0.
    real D1LabDamage = 0.
    boolean D1LabSpells = true
    integer D1LabCount = 0
    integer D1LabWait = 0
endglobals

function D1LabTell takes string message returns nothing
    call DisplayTimedTextToPlayer(udg_HostPlayer, 0., 0., 7., "|cff71e7c6[6.83d]|r " + message)
endfunction

function D1LabOnCast takes nothing returns nothing
    set D1LabBegin = TimerGetElapsed(D1LabClock)
endfunction

function D1LabAfterEffect takes nothing returns nothing
    local timer t = GetExpiredTimer()
    local integer key = GetHandleId(t)
    call D1LabTell(LoadStr(D1LabCasts, key, 0) + I2S(R2I(GetUnitState(D1LabHero, UNIT_STATE_MANA) + .5)))
    call FlushChildHashtable(D1LabCasts, key)
    call DestroyTimer(t)
    set t = null
endfunction

function D1LabOnEffect takes nothing returns nothing
    local timer t = CreateTimer()
    local string dt = R2SW(TimerGetElapsed(D1LabClock) - D1LabBegin, 1, 3)
    local string mp = I2S(R2I(GetUnitState(D1LabHero, UNIT_STATE_MANA) + .5))
    // The engine subtracts the cost after dispatching SPELL_EFFECT.
    call SaveStr(D1LabCasts, GetHandleId(t), 0, GetObjectName(GetSpellAbilityId()) + "    " + dt + " s    MP " + mp + " -> ")
    call TimerStart(t, .01, false, function D1LabAfterEffect)
    set t = null
endfunction

function D1LabOnHit takes nothing returns nothing
    if GetEventDamage() > 0. then
        set D1LabCount = D1LabCount + 1
        set D1LabDamage = D1LabDamage + GetEventDamage()
        call D1LabTell("#" + I2S(D1LabCount) + "  " + GetUnitName(GetEventDamageSource()) + "    Hit " + R2SW(GetEventDamage(), 1, 2) + "    |cffffcc66Total " + R2SW(D1LabDamage, 1, 2) + "|r")
    endif
endfunction

// Acquire range alone cannot prevent a ranged hero from attacking a nearby
// target. Cancel the attack order before its launch point in spell-only mode.
function D1LabBeforeAttack takes nothing returns nothing
    if D1LabSpells and GetAttacker() == D1LabHero then
        call IssueImmediateOrder(D1LabHero, "stop")
    endif
endfunction

function D1LabSouls takes nothing returns nothing
    local integer rank = GetUnitAbilityLevel(D1LabHero, 'A0BR')
    local integer count = 1
    if rank == 0 then
        call D1LabTell("Learn Necromastery first.")
        return
    endif
    // A0CQ includes the empty first level. Use the projectile hit caps.
    if GetUnitAbilityLevel(D1LabHero, 'A0CQ') <= 1 then
        set count = 1 + 8 + 7 * rank
    endif
    call SetUnitAbilityLevel(D1LabHero, 'A0CQ', count)
    call SaveInteger(udg_Hashtable, GetHandleId(D1LabHero), udg_KEY_SoulCount, count)
    call D1LabTell("Souls " + I2S(count - 1))
endfunction

function D1LabScepter takes nothing returns nothing
    local integer i = 0
    local integer free = -1
    local item wand
    loop
        exitwhen i >= UnitInventorySize(D1LabHero)
        if UnitItemInSlot(D1LabHero, i) == null then
            if free == -1 then
                set free = i
            endif
        elseif Item_IsAghanimsScepter(UnitItemInSlot(D1LabHero, i)) then
            call D1LabTell("Already equipped.")
            return
        endif
        set i = i + 1
    endloop
    if free >= 0 then
        // Ownership must be assigned before pickup or the map converts this
        // into the disabled, unowned variant with no attributes.
        set wand = CreateItem(udg_Item_HeroTypeId[udg_ItemIdx_AghanimsScepterBasic], GetUnitX(D1LabHero), GetUnitY(D1LabHero))
        call SetItemPlayer(wand, udg_HostPlayer, false)
        if not UnitAddItem(D1LabHero, wand) then
            call RemoveItem(wand)
        endif
        set wand = null
    else
        call D1LabTell("Inventory full.")
    endif
endfunction

function D1LabRestore takes unit u returns nothing
    if GetWidgetLife(u) <= .405 then
        call ReviveHero(u, -368., -656., false)
    endif
    call UnitResetCooldown(u)
    call SetUnitState(u, UNIT_STATE_LIFE, GetUnitState(u, UNIT_STATE_MAX_LIFE))
    call SetUnitState(u, UNIT_STATE_MANA, GetUnitState(u, UNIT_STATE_MAX_MANA))
endfunction

function D1LabGroup takes real distance returns nothing
    local player enemy = udg_ScourgePlayers[1]
    local trigger attacks
    local real x = GetRectCenterX(gg_rct_R049_Y5)
    local real y = GetRectCenterY(gg_rct_R049_Y5)
    if Player_IsScourge(udg_HostPlayer) then
        set enemy = udg_SentinelPlayers[1]
    endif
    if D1LabTarget == null then
        // Same dummy type as SinglePlayer_CmdDummy in this revision.
        set D1LabTarget = CreateUnit(enemy, 'H000', x + distance / 2., y, 180.)
        call SetHeroLevel(D1LabTarget, 10, false)
        set D1LabHits = CreateTrigger()
        call TriggerRegisterUnitEvent(D1LabHits, D1LabTarget, EVENT_UNIT_DAMAGED)
        call TriggerAddAction(D1LabHits, function D1LabOnHit)
        set attacks = CreateTrigger()
        call TriggerRegisterUnitEvent(attacks, D1LabTarget, EVENT_UNIT_ATTACKED)
        call TriggerAddAction(attacks, function D1LabBeforeAttack)
        set attacks = null
    endif
    call D1LabRestore(D1LabHero)
    call D1LabRestore(D1LabTarget)
    call PauseUnit(D1LabTarget, true)
    set D1LabSpells = true
    call IssueImmediateOrder(D1LabHero, "stop")
    call SetUnitX(D1LabHero, x - distance / 2.)
    call SetUnitY(D1LabHero, y)
    call SetUnitX(D1LabTarget, x + distance / 2.)
    call SetUnitY(D1LabTarget, y)
    call SetUnitFacing(D1LabHero, 0.)
    call PanCameraToTimedForPlayer(udg_HostPlayer, x, y, 0.)
    call SelectUnitForPlayerSingle(D1LabHero, udg_HostPlayer)
    set D1LabDamage = 0.
    set D1LabCount = 0
    call D1LabTell(GetUnitName(D1LabHero) + "    Lv " + I2S(GetHeroLevel(D1LabHero)) + "    " + I2S(R2I(distance)) + "    |cffffcc66-lab  -near  -far  -home|r")
    set enemy = null
endfunction

function D1LabCommand takes nothing returns nothing
    local string cmd = GetEventPlayerChatString()
    if cmd == "-home" then
        set D1LabSpells = false
        call D1LabRestore(D1LabHero)
        if Player_IsSentinel(udg_HostPlayer) then
            call SetUnitPosition(D1LabHero, GetRectCenterX(gg_rct_R010_O4), GetRectCenterY(gg_rct_R010_O4))
        else
            call SetUnitPosition(D1LabHero, GetRectCenterX(gg_rct_R003_S3), GetRectCenterY(gg_rct_R003_S3))
        endif
        call PanCameraToTimedForPlayer(udg_HostPlayer, GetUnitX(D1LabHero), GetUnitY(D1LabHero), 0.)
    elseif cmd == "-auto" then
        set D1LabSpells = false
        call D1LabTell("Auto attack on. Use -lab to reset.")
    elseif cmd == "-souls" then
        call D1LabSouls()
    elseif cmd == "-scepter" then
        call D1LabScepter()
    elseif cmd == "-near" then
        call D1LabGroup(200.)
    elseif cmd == "-far" then
        call D1LabGroup(700.)
    else
        call D1LabGroup(450.)
    endif
endfunction

function D1LabReady takes nothing returns nothing
    local trigger t
    call DestroyTimer(GetExpiredTimer())
    if D1LabHero == null or udg_PlayerHero[GetPlayerId(udg_HostPlayer)] != D1LabHero then
        call D1LabTell("Hero not registered. Select from a tavern.")
        return
    endif
    if D1LAB_LEVEL > 1 then
        call SetHeroLevel(D1LabHero, D1LAB_LEVEL, false)
    endif
    D1LAB_LEARN
    set D1LabClock = CreateTimer()
    set D1LabCasts = InitHashtable()
    call TimerStart(D1LabClock, 86400., false, null)
    set t = CreateTrigger()
    call TriggerRegisterUnitEvent(t, D1LabHero, EVENT_UNIT_SPELL_CHANNEL)
    call TriggerAddAction(t, function D1LabOnCast)
    set t = CreateTrigger()
    call TriggerRegisterUnitEvent(t, D1LabHero, EVENT_UNIT_SPELL_EFFECT)
    call TriggerAddAction(t, function D1LabOnEffect)
    set t = CreateTrigger()
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-lab", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-near", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-far", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-home", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-auto", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-souls", true)
    call TriggerRegisterPlayerChatEvent(t, udg_HostPlayer, "-scepter", true)
    call TriggerAddAction(t, function D1LabCommand)
    call ClearTextMessages()
    call D1LabGroup(450.)
    set t = null
endfunction

function D1LabChoose takes nothing returns nothing
    local rect spawn
    set D1LabWait = D1LabWait + 1
    if not bj_isSinglePlayer or D1LabWait > 60 then
        call DestroyTimer(GetExpiredTimer())
        return
    endif
    if udg_HostPlayer == null or udg_HeroSelect_HeroEnterTrig == null or udg_HeroUnitType[D1LAB_SLOT] != 'D1LAB_ID' then
        return
    endif
    call DestroyTimer(GetExpiredTimer())
    if udg_PlayerHero[GetPlayerId(udg_HostPlayer)] != null then
        return
    endif
    if Player_IsSentinel(udg_HostPlayer) then
        set spawn = gg_rct_R010_O4
    else
        set spawn = gg_rct_R003_S3
    endif
    // Use the same registration path as HeroPool_GiveRandomHero.
    set D1LabHero = CreateUnit(udg_HostPlayer, udg_HeroUnitType[D1LAB_SLOT], GetRectCenterX(spawn), GetRectCenterY(spawn), 0.)
    call TimerStart(CreateTimer(), .75, false, function D1LabReady)
    set spawn = null
endfunction
