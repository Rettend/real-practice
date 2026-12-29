local cultureMode = tonumber(GameConfiguration.GetValue("PRACTICE_CV")) or 0
local trade = tonumber(GameConfiguration.GetValue("PRACTICE_TRADE")) == 1
if cultureMode == 0 and not trade then return end

local speed = GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
if not speed or speed.GameSpeedType ~= "GAMESPEED_ONLINE" then
    print("[Real Practice] Culture opposition and AI teammate trade require Online speed. Both disabled.")
    return
end

local teamCurve = {{40,520}, {60,2420}, {70,4354}, {80,6669}, {90,10913}, {100,18986}, {110,28358}}
local duelCurve = {{40,302}, {60,1552}, {70,3244}, {80,5020}, {90,6720}, {100,8197}, {110,10064}, {120,12117}}
local rivalCurve = {{40,324}, {60,2373}, {70,5022}, {80,8908}, {90,14940}, {100,23147}, {104,27693}}

local function center(city)
    return Map.GetPlot(city:GetX(), city:GetY()):GetIndex()
end

local function setLevel(plot, key, value)
    if (plot:GetProperty(key) or 0) ~= value then
        plot:SetProperty(key, value > 0 and value or nil)
    end
end

-- Remember the affected centers so even razed cities and captured capitals lose their flags.
local function applyLevels(levels)
    local active = {}
    for index in pairs(levels) do active[#active + 1] = index end
    table.sort(active)
    local function apply(index, values)
        local plot = Map.GetPlotByIndex(index)
        setLevel(plot, "PRACTICE_CULTURE", values.culture or 0)
        setLevel(plot, "PRACTICE_GOLD", values.gold or 0)
        setLevel(plot, "PRACTICE_PRODUCTION", values.production or 0)
    end
    for _, index in ipairs(Game:GetProperty("PRACTICE_CENTERS") or {}) do
        if not levels[index] then apply(index, {}) end
    end
    for _, index in ipairs(active) do apply(index, levels[index]) end
    Game:SetProperty("PRACTICE_CENTERS", active)
end

local function targetAt(turn, curve, opening)
    local start, total = 25, opening
    for i, point in ipairs(curve) do
        if turn < point[1] or i == #curve then
            local rate = (point[2] - total) / (point[1] - start)
            return total + (turn - start) * rate, rate
        end
        start, total = point[1], point[2]
    end
end

local function steer(turn, key, curve, leader)
    if not leader then return 0, "none" end
    local bonus = Game:GetProperty(key) or 0
    local target, rate = targetAt(turn, curve, Game:GetProperty(key .. "_OPEN") or 0)
    if leader.income > 0 then
        -- Close the cumulative gap over five turns, damping the estimated percentage change.
        local wanted = rate + (target - leader.total) / 5
        local change = 0.5 * (wanted / leader.income - 1) * (100 + bonus)
        local step = math.max(-2, math.min(2, math.floor(change / 50 + 0.5)))
        bonus = math.max(0, math.min(2000, bonus + 50 * step))
    end
    Game:SetProperty(key, bonus)
    return bonus, string.format("p%d %.1f/%.1f cpt=%.1f +%d%%", leader.id, leader.total, target, leader.income, bonus)
end

local function updateCulture(turn, majors, opponents, levels)
    local ranking = {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsAlive() and not player:IsHuman() then
            local income = math.floor(player:GetCulture():GetCultureYield() * 100 + 0.5)
            local total = (player:GetProperty("PRACTICE_TOTAL") or 0) + income
            player:SetProperty("PRACTICE_TOTAL", total)
            if opponents[id] then
                ranking[#ranking + 1] = {id = id, total = total / 100, income = income / 100}
            end
        end
    end
    table.sort(ranking, function(a, b)
        if a.total == b.total then return a.id < b.id end
        return a.total > b.total
    end)

    local prefix = "[Real Practice] Culture T" .. turn
    if turn < 25 then
        local first = ranking[1]
        print(prefix .. (first and string.format(" opening p%d %.1f +0%%", first.id, first.total) or " no opponent"))
        return
    end

    local rivalID = Game:GetProperty("PRACTICE_RIVAL")
    if turn == 25 and cultureMode == 2 and ranking[1] then
        rivalID = ranking[1].id
        Game:SetProperty("PRACTICE_RIVAL", rivalID)
    end
    local rival
    for i, entry in ipairs(ranking) do
        if entry.id == rivalID then rival = table.remove(ranking, i); break end
    end
    if turn == 25 then
        Game:SetProperty("PRACTICE_LOBBY_OPEN", ranking[1] and ranking[1].total or 0)
        Game:SetProperty("PRACTICE_WINNER_OPEN", rival and rival.total or 0)
    end

    local duel = #majors == 2 and Players[majors[1]]:GetTeam() ~= Players[majors[2]]:GetTeam()
    local curve = duel and duelCurve or teamCurve
    local common, state = steer(turn, "PRACTICE_LOBBY", curve, ranking[1])
    local special, rivalState = steer(turn, "PRACTICE_WINNER", rivalCurve, rival)
    for _, id in ipairs(majors) do
        if opponents[id] then
            local bonus = id == rivalID and special or common
            if bonus > 0 then
                for _, city in Players[id]:GetCities():Members() do
                    levels[center(city)] = {culture = bonus}
                end
            end
        end
    end
    if rivalID then state = state .. " rival=" .. (rival and rivalState or "inactive p" .. rivalID) end
    print(prefix .. (duel and " duel=" or " lobby=") .. state)
end

local yields = {}
if trade then
    for row in GameInfo.District_TradeRouteYields() do
        local index = GameInfo.Districts[row.DistrictType].Index
        yields[index] = yields[index] or {}
        yields[index][row.YieldType] = row.YieldChangeAsInternationalDestination
    end
end

local function districtYields(player, capital)
    local centerType = GameInfo.Districts.DISTRICT_CITY_CENTER.Index
    local gold, production, foundCenter = 0, 0, false
    for _, district in player:GetDistricts():Members() do
        local districtType = district:GetType()
        local row = yields[districtType]
        local city = district:GetCity()
        if row and city and city:GetID() == capital:GetID() then
            if districtType == centerType then foundCenter = true end
            if district:IsComplete() and not district:IsPillaged() then
                gold = gold + (row.YIELD_GOLD or 0)
                production = production + (row.YIELD_PRODUCTION or 0)
            end
        end
    end
    if not foundCenter and yields[centerType] then
        gold = gold + (yields[centerType].YIELD_GOLD or 0)
        production = production + (yields[centerType].YIELD_PRODUCTION or 0)
    end
    return gold, production
end

local function updateTrade(turn, allies, levels)
    local gold = turn >= 55 and 8 or turn >= 50 and 7 or turn >= 40 and 6 or turn >= 30 and 5 or turn >= 20 and 3 or 0
    local production = turn >= 60 and 1 or 0
    local state = {}
    for _, id in ipairs(allies) do
        local player = Players[id]
        local capital = player:GetCities():GetCapitalCity()
        if capital then
            local g, p = districtYields(player, capital)
            local extraG, extraP = math.max(0, gold - g), math.max(0, production - p)
            local index = center(capital)
            levels[index] = {gold = extraG, production = extraP}
            state[#state + 1] = string.format("p%d@%d %g/%g +%g/+%g", id, index, g, p, extraG, extraP)
        end
    end
    print(string.format("[Real Practice] Trade T%d G/P=%d/%d %s", turn, gold, production,
        #state > 0 and table.concat(state, " ") or "no eligible capital"))
end

local function onTurn()
    local turn = Game.GetCurrentGameTurn() - GameConfiguration.GetStartTurn() + 1
    if Game:GetProperty("PRACTICE_TURN") == turn then return end
    local majors = PlayerManager.GetWasEverAliveMajorIDs()
    table.sort(majors)
    local humanTeams, teamCount = {}, 0
    for _, id in ipairs(majors) do
        local player = Players[id]
        local team = player:GetTeam()
        if player:IsHuman() and not humanTeams[team] then
            humanTeams[team] = true
            teamCount = teamCount + 1
        end
    end
    local opponents, allies, levels = {}, {}, {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsAlive() and not player:IsHuman() and teamCount > 0 then
            if not humanTeams[player:GetTeam()] then
                opponents[id] = true
            elseif teamCount == 1 then
                allies[#allies + 1] = id
            end
        end
    end
    if cultureMode > 0 then updateCulture(turn, majors, opponents, levels) end
    if trade then updateTrade(turn, next(opponents) and allies or {}, levels) end
    applyLevels(levels)
    Game:SetProperty("PRACTICE_TURN", turn)
end

GameEvents.OnGameTurnStarted.Add(onTurn)
