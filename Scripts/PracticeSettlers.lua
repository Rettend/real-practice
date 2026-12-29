local mode = tonumber(GameConfiguration.GetValue("PRACTICE_SETTLERS"))
local modifier = "PRACTICE_NO_UNIT_SETTLER"
local labels = {"starting only", "two cities"}
if not labels[mode] then return end

local prefix = "[Real Practice] Settlers "
local minRange = tonumber((GameInfo.GlobalParameters["CITY_MIN_RANGE"] or {Value = 3}).Value)
local reach = math.max(6, minRange + 1)
local preferredDistance, minimumDistance = 7, 5
local waiting = {}

-- Keep the original teammates when a human disconnects.
local function chooseTeammates(majors)
    if Game.GetCurrentGameTurn() ~= GameConfiguration.GetStartTurn() then
        Game:SetProperty("PRACTICE_SETTLERS", 0)
        print(prefix .. "skipped: game already in progress")
        return
    end
    local humanTeams = {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsHuman() and player:GetTeam() >= 0 then humanTeams[player:GetTeam()] = true end
    end
    local chosen = {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsAlive() and not player:IsHuman() and humanTeams[player:GetTeam()] then
            if mode == 1 then
                player:AttachModifierByID(modifier)
            else
                Game:SetProperty("PRACTICE_WAIT_FOR_SECOND_CITY_" .. id, 1)
            end
            chosen[#chosen + 1] = "p" .. id
        end
    end
    Game:SetProperty("PRACTICE_SETTLERS", #chosen)
    local action = mode == 1 and (modifier .. " for ") or "watching "
    print(prefix .. labels[mode] .. ": " .. (#chosen > 0 and (action .. table.concat(chosen, " ")) or "no AI teammates"))
end

local function checkCities(id)
    local key = "PRACTICE_WAIT_FOR_SECOND_CITY_" .. id
    if Game:GetProperty(key) ~= 1 then return end
    local player = Players[id]
    if not player:IsAlive() or player:IsHuman() then return end
    local count = player:GetCities():GetCount()
    if count < 2 then return end
    player:AttachModifierByID(modifier)
    Game:SetProperty(key, 0)
    print(prefix .. modifier .. " for p" .. id .. " at " .. count .. " cities on turn " .. Game.GetCurrentGameTurn())
end

local function foundsCities(unit)
    local row = GameInfo.Units[unit:GetType()]
    return row and row.FoundCity
end

local function distance(a, b)
    return Map.GetPlotDistance(a:GetX(), a:GetY(), b:GetX(), b:GetY())
end

local function nearest(plot, others)
    local best = math.huge
    for _, other in ipairs(others) do best = math.min(best, distance(plot, other)) end
    return best
end

local function landValue(plot)
    local value = plot:IsFreshWater() and 48 or plot:IsCoastalLand() and 16 or 0
    for _, tile in ipairs(Map.GetNeighborPlots(plot:GetX(), plot:GetY(), 2)) do
        local away = distance(plot, tile)
        if away > 0 and away <= 2 and not tile:IsOwned() then
            local weight = away == 1 and 2 or 1
            for row in GameInfo.Yields() do
                local basic = row.YieldType == "YIELD_FOOD" or row.YieldType == "YIELD_PRODUCTION"
                value = value + tile:GetYield(row.Index) * weight * (basic and 2 or 1)
            end
        end
    end
    return value
end

local function findSite(id, cities, capital, humanCities, humanSettlers)
    local area = Map.GetPlot(capital:GetX(), capital:GetY()):GetAreaID()
    local best
    for _, plot in ipairs(Map.GetNeighborPlots(capital:GetX(), capital:GetY(), reach)) do
        local fromCapital, fromHuman = distance(plot, capital), nearest(plot, humanCities)
        local owner = plot:GetOwner()
        if fromCapital > minRange and fromCapital <= reach and fromHuman >= minimumDistance and fromHuman > fromCapital
            and nearest(plot, humanSettlers) > minRange and plot:GetAreaID() == area
            and (owner < 0 or owner == id) and plot:GetImprovementType() < 0
            and cities:IsValidFoundLocation(plot:GetX(), plot:GetY()) then
            local clear = true
            for _, unit in ipairs(Units.GetUnitsInPlot(plot) or {}) do
                if unit:GetOwner() ~= id then clear = false end
            end
            local site = {plot = plot, index = plot:GetIndex(), distance = fromCapital, human = fromHuman,
                roomy = fromHuman >= preferredDistance, value = clear and landValue(plot)}
            local better = clear and (not best or site.roomy and not best.roomy)
            if clear and best and site.roomy == best.roomy then
                if site.value ~= best.value then better = site.value > best.value
                elseif site.distance ~= best.distance then better = site.distance < best.distance
                else better = site.index < best.index end
            end
            if better then best = site end
        end
    end
    return best
end

local function foundSecondCity(id, majors)
    if Game:GetProperty("PRACTICE_WAIT_FOR_SECOND_CITY_" .. id) ~= 1 then return end
    local player = Players[id]
    if not player:IsAlive() or player:IsHuman() then return end
    local cities = player:GetCities()
    local capital = cities:GetCapitalCity()
    if cities:GetCount() ~= 1 or not capital then return end
    local settler
    for _, unit in player:GetUnits():Members() do
        if foundsCities(unit) and (not settler or unit:GetID() < settler:GetID()) then settler = unit end
    end
    if not settler then return end

    local humanCities, humanSettlers = {}, {}
    for _, major in ipairs(majors) do
        local other = Players[major]
        if other:IsAlive() and other:IsHuman() then
            for _, city in other:GetCities():Members() do humanCities[#humanCities + 1] = city end
            for _, unit in other:GetUnits():Members() do
                if foundsCities(unit) then humanSettlers[#humanSettlers + 1] = unit end
            end
        end
    end
    local site = findSite(id, cities, capital, humanCities, humanSettlers)
    if not site then
        if not waiting[id] then
            print(prefix .. "no site near the capital for p" .. id .. " on turn " .. Game.GetCurrentGameTurn() .. "; checking again each turn")
        end
        waiting[id] = true
        return
    end
    waiting[id] = nil
    local x, y = site.plot:GetX(), site.plot:GetY()
    local ok, err = pcall(function() cities:Create(x, y) end)
    if cities:GetCount() < 2 then
        print(prefix .. "could not found a city for p" .. id .. " at " .. x .. "," .. y .. (ok and "" or ": " .. tostring(err)))
        return
    end
    print(string.format("%sfounded the second city for p%d at %d,%d distance=%d human=%s value=%s", prefix, id, x, y,
        site.distance, tostring(site.human), tostring(site.value)))
    local removed, reason = pcall(function() player:GetUnits():Destroy(settler) end)
    if not removed then
        removed = pcall(function() UnitManager.Kill(settler) end)
        print(prefix .. "Destroy failed for p" .. id .. ": " .. tostring(reason) .. (removed and "; used Kill" or "; Settler kept"))
    end
end

local function onTurn()
    local selected = Game:GetProperty("PRACTICE_SETTLERS")
    if selected == 0 or (selected and mode == 1) then return end
    local majors = PlayerManager.GetWasEverAliveMajorIDs()
    table.sort(majors)
    if not selected then chooseTeammates(majors) end
    if mode == 2 then
        for _, id in ipairs(majors) do
            local ok, err = pcall(foundSecondCity, id, majors)
            if not ok then print(prefix .. "error for p" .. id .. ": " .. tostring(err)) end
            checkCities(id)
        end
    end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
if mode == 2 then Events.CityInitialized.Add(checkCities) end
