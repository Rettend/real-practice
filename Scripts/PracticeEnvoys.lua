if tonumber(GameConfiguration.GetValue("PRACTICE_ENVOYS") or 0) ~= 1 then return end

local prefix = "[BBG Practice] Envoys "
local speed = GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
if not speed or speed.GameSpeedType ~= "GAMESPEED_ONLINE" then
    print(prefix .. "disabled: requires Online speed.")
    return
end

local first, last, interval = 30, 80, 5
local envoysPerRound, share, seeded = 2, 2, 2
local safe, safeShare = 7, 4
local minimum = tonumber((GameInfo.GlobalParameters["INFLUENCE_TOKENS_MINIMUM_FOR_SUZERAIN"] or {Value = 3}).Value)

local function suzerainOf(id)
    local influence = Players[id]:GetInfluence()
    local owner = influence and influence:GetSuzerain() or -1
    return owner >= 0 and Players[owner] and owner or nil
end

-- What it would take for this team to become suzerain, or nil if it can't send envoys there.
local function standing(team, majors, id)
    local influence = Players[id]:GetInfluence()
    if not influence or not influence:CanReceiveInfluence() then return end
    local sender, invested, rival, human = nil, -1, 0, 0
    for _, major in ipairs(majors) do
        local player = Players[major]
        if player:IsAlive() then
            local count = influence:GetTokensReceived(major) or 0
            if player:GetTeam() ~= team then
                rival = math.max(rival, count)
                if player:IsHuman() then human = math.max(human, count) end
            elseif count > invested and player:GetInfluence() then
                local diplomacy = player:GetDiplomacy()
                if diplomacy and diplomacy:HasMet(id) then
                    sender, invested = major, count
                end
            end
        end
    end
    if not sender then return end
    local top = rival
    for _, major in ipairs(majors) do
        if major ~= sender and Players[major]:IsAlive() then
            top = math.max(top, influence:GetTokensReceived(major) or 0)
        end
    end
    local leader = GameInfo.Leaders[PlayerConfigurations[id]:GetLeaderTypeName()]
    return {id = id, sender = sender, invested = invested, rival = rival, human = human,
        need = math.max(1, math.max(minimum, top + 1) - invested),
        science = leader and leader.InheritFrom == "LEADER_MINOR_CIV_SCIENTIFIC" and 1 or 0}
end

local function ranked(list, keys)
    table.sort(list, function(a, b)
        for _, key in ipairs(keys) do
            if a[key] ~= b[key] then return a[key] < b[key] end
        end
        return a.id < b.id
    end)
    return list
end

local function plan(team, majors, minors, excess, contested)
    local focus = Game:GetProperty("PRACTICE_FOCUS_" .. team)
    local held, targets, open = 0, {}, {}
    for _, id in ipairs(minors) do
        local owner = suzerainOf(id)
        if owner and Players[owner]:GetTeam() == team then held = held + 1 end
    end
    for _, id in ipairs(minors) do
        local owner = suzerainOf(id)
        local ownerTeam = owner and Players[owner]:GetTeam()
        local state = ownerTeam ~= team and standing(team, majors, id)
        if state and not contested[id] then
            state.focus = id == focus and 0 or 1
            state.sciencePriority, state.humanPriority = -state.science, -state.human
            local human = owner and Players[owner]:IsHuman()
            if human and excess[ownerTeam] > 0 then
                state.order, state.team = 1, ownerTeam
            elseif held < share then
                state.order = not owner and 2 or human and 3 or 4
            end
            if state.order and state.rival < (state.order == 1 and safe or safeShare) then
                targets[#targets + 1] = state
            end
            if not owner and state.invested < seeded then open[#open + 1] = state end
        end
    end
    ranked(targets, {"order", "focus", "need", "sciencePriority"})
    ranked(open, {"humanPriority", "sciencePriority", "invested"})
    return held, targets[1], open
end

local function send(label, reason, state, count)
    local influence, giver = Players[state.id]:GetInfluence(), Players[state.sender]:GetInfluence()
    for _ = 1, count do giver:GiveFreeTokenToPlayer(state.id) end
    print(label .. string.format(" %s p%d cs=%d %d->%d rival=%d suzerain=%s", reason, state.sender, state.id,
        state.invested, influence:GetTokensReceived(state.sender), state.rival, tostring(influence:GetSuzerain())))
end

local function onTurn()
    local turn = Game.GetCurrentGameTurn() - GameConfiguration.GetStartTurn() + 1
    if turn < first or turn > last or turn % interval ~= 0 or Game:GetProperty("PRACTICE_ENVOY_TURN") == turn then return end
    Game:SetProperty("PRACTICE_ENVOY_TURN", turn)
    local majors, minors = PlayerManager.GetWasEverAliveMajorIDs(), PlayerManager.GetAliveMinorIDs()
    table.sort(majors)
    table.sort(minors)
    local excess, humanTeams, teams, seen = {}, {}, {}, {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        local team = player:GetTeam()
        if player:IsHuman() then
            if not excess[team] then humanTeams[#humanTeams + 1] = team end
            excess[team] = (excess[team] or 0) - (player:IsAlive() and share or 0)
        elseif player:IsAlive() and team >= 0 and not seen[team] then
            teams[#teams + 1] = team
            seen[team] = true
        end
    end
    if #humanTeams == 0 then return end
    table.sort(teams)
    table.sort(humanTeams)
    local standings = {}
    for _, team in ipairs(humanTeams) do
        local held = 0
        for _, id in ipairs(minors) do
            local owner = suzerainOf(id)
            if owner and Players[owner]:IsHuman() and Players[owner]:GetTeam() == team then held = held + 1 end
        end
        standings[#standings + 1] = "team" .. team .. ":" .. held .. "/" .. -excess[team]
        excess[team] = excess[team] + held
    end

    local contested = {}
    for _, team in ipairs(teams) do
        if not excess[team] then
            local held, target, open = plan(team, majors, minors, excess, contested)
            local label = prefix .. "T" .. turn .. " team=" .. team .. " holds=" .. held .. " humans=" .. table.concat(standings, ",")
            local left = envoysPerRound
            Game:SetProperty("PRACTICE_FOCUS_" .. team, target and target.id)
            if target then
                contested[target.id] = true
                if target.team then excess[target.team] = excess[target.team] - 1 end
                local count = math.min(left, target.need)
                send(label, target.order == 1 and "challenge" or "compete", target, count)
                left = left - count
            end
            for _, state in ipairs(open) do
                if left == 0 then break end
                if not target or state.id ~= target.id then
                    send(label, "early", state, 1)
                    left = left - 1
                end
            end
            if left == envoysPerRound then print(label .. (held >= share and " enough held" or " no eligible target")) end
        end
    end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
