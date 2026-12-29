if tonumber(GameConfiguration.GetValue("PRACTICE_ENVOYS") or 0) ~= 1 then return end

local prefix = "[Real Practice] Envoys "
local speed = GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
if not speed or speed.GameSpeedType ~= "GAMESPEED_ONLINE" then
    print(prefix .. "disabled: requires Online speed.")
    return
end

local minimum = tonumber((GameInfo.GlobalParameters["INFLUENCE_TOKENS_MINIMUM_FOR_SUZERAIN"] or {Value = 3}).Value)
local targets = {{25, 1}, {30, 1.5}, {35, 3}, {40, 5}, {45, 7.5}, {50, 10}, {60, 13}, {70, 17}, {80, 22}}

local function budget(turn, team, size)
    local key = "PRACTICE_ENVOY_PACE_" .. team
    local pace = Game:GetProperty(key)
    if not pace then
        pace = 90 + Game.GetRandNum(21, "Practice envoy pace")
        Game:SetProperty(key, pace)
    end
    for i = 2, #targets do
        local a, b = targets[i - 1], targets[i]
        if turn <= b[1] then
            local rate = a[2] + (b[2] - a[2]) * (turn - a[1]) / (b[1] - a[1])
            return math.floor(rate * size * pace / 100 + 0.5)
        end
    end
end

local function standing(team, majors, id, humanTeams)
    local influence = Players[id]:GetInfluence()
    if not influence or not influence:CanReceiveInfluence() then return 0 end
    local spent, invested, rival, sender = 0, -1, 0
    local owner = influence:GetSuzerain() or -1
    local holder = owner >= 0 and Players[owner] and Players[owner]:GetTeam()
    for _, major in ipairs(majors) do
        local player = Players[major]
        if player:IsAlive() then
            local count = influence:GetTokensReceived(major) or 0
            if player:GetTeam() == team then
                spent = spent + count
                local diplomacy = player:GetDiplomacy()
                if count > invested and player:GetInfluence() and diplomacy and diplomacy:HasMet(id) then
                    sender, invested = major, count
                end
            else
                rival = math.max(rival, count)
            end
        end
    end
    if not sender or (holder == team and sender ~= owner) then return spent end
    local need = math.max(minimum, rival + 1) - invested
    local reason, score
    if holder == team then
        if invested == rival + 1 and rival >= 2 then reason, score = "defend", 62 end
    elseif rival < 7 and need > 0 then
        if humanTeams[holder] or (not holder and rival >= minimum) then
            reason, score = "challenge", 110 - 12 * need
        elseif not holder then
            reason, score = "build", 55 - 8 * need
        else
            reason, score = "compete", 65 - 10 * need
        end
    end
    if not score then return spent end
    return spent, {id = id, sender = sender, invested = invested, rival = rival, reason = reason,
        score = score + Game.GetRandNum(16, "Practice envoy target")}
end

local function compete(turn, team, size, majors, minors, humanTeams, used)
    local target = budget(turn, team, size)
    local spent, choices = 0, {}
    for _, id in ipairs(minors) do
        local count, state = standing(team, majors, id, humanTeams)
        spent = spent + count
        if state and not used[id] then choices[#choices + 1] = state end
    end
    local key = "PRACTICE_ENVOY_SPENT_" .. team
    spent = math.max(spent, Game:GetProperty(key) or 0)
    Game:SetProperty(key, spent)
    if spent >= target or #choices == 0 then return end
    if target - spent == 1 and Game.GetRandNum(100, "Practice save envoy") < 30 then return end
    table.sort(choices, function(a, b)
        if a.score == b.score then return a.id < b.id end
        return a.score > b.score
    end)
    for i = 1, math.min(2, #choices) do
        if spent >= target then break end
        local state = choices[i]
        used[state.id] = true
        Players[state.sender]:GetInfluence():GiveFreeTokenToPlayer(state.id)
        local influence = Players[state.id]:GetInfluence()
        local after = influence:GetTokensReceived(state.sender)
        spent = spent + math.max(0, after - state.invested)
        Game:SetProperty(key, spent)
        print(prefix .. string.format("T%d team=%d %d/%d %s p%d cs=%d %d->%d rival=%d suzerain=%s",
            turn, team, spent, target, state.reason, state.sender, state.id, state.invested, after,
            state.rival, tostring(influence:GetSuzerain())))
    end
end

local function onTurn()
    local turn = Game.GetCurrentGameTurn() - GameConfiguration.GetStartTurn() + 1
    if turn < 25 or turn > 80 or Game:GetProperty("PRACTICE_ENVOY_TURN") == turn then return end
    Game:SetProperty("PRACTICE_ENVOY_TURN", turn)
    local majors, minors = PlayerManager.GetWasEverAliveMajorIDs(), PlayerManager.GetAliveMinorIDs()
    table.sort(majors)
    table.sort(minors)
    local teams, sizes, humanTeams, used = {}, {}, {}, {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        local team = player:GetTeam()
        if player:IsHuman() then humanTeams[team] = true end
        if team >= 0 and player:IsAlive() then
            if not sizes[team] then teams[#teams + 1] = team end
            sizes[team] = (sizes[team] or 0) + 1
        end
    end
    if not next(humanTeams) then return end
    for _, team in ipairs(teams) do
        if not humanTeams[team] then compete(turn, team, sizes[team], majors, minors, humanTeams, used) end
    end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
