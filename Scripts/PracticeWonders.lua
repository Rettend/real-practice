if tonumber(GameConfiguration.GetValue("PRACTICE_WONDERS")) ~= 1 then return end
include("BBGPracticeWonderCurves")

local prefix = "[BBG Practice] Wonders "
local modes = {"1v1", "2v2", "3v3", "4v4+"}
local retries = 10

local function lobbySize(majors)
    local mode = tonumber(GameConfiguration.GetValue("PRACTICE_LOBBY_SIZE"))
    if modes[mode] then return mode end
    local teams, largest = {}, 1
    for _, id in ipairs(majors) do
        local team = Players[id]:GetTeam()
        if team >= 0 then
            teams[team] = (teams[team] or 0) + 1
            largest = math.max(largest, teams[team])
        end
    end
    return math.min(largest, 4)
end

local function claimTurn(seed, key, curve)
    -- Fifth powers permute this prime field; products fit exactly in Lua doubles.
    local prime = 16777213
    local value = seed % prime
    for i = 1, #key do
        local n = value + string.byte(key, i)
        local square = n * n % prime
        value = (square * square % prime) * n % prime
    end
    local draw = (value + 0.5) / prime
    for i = 1, #curve, 2 do
        if draw <= curve[i + 1] then return curve[i] end
    end
end

local function hasTrait(id, traitType)
    local config = PlayerConfigurations[id]
    for trait in GameInfo.CivilizationTraits() do
        if trait.TraitType == traitType and trait.CivilizationType == config:GetCivilizationTypeName() then return true end
    end
    for trait in GameInfo.LeaderTraits() do
        if trait.TraitType == traitType and trait.LeaderType == config:GetLeaderTypeName() then return true end
    end
    return false
end

local function available(row, majors, startEra)
    if not row or not row.IsWonder or row.InternalOnly or row.MustPurchase or row.Cost <= 0
        or row.MaxWorldInstances ~= 1 or not row.RequiresPlacement then return false end
    local obsolete = row.ObsoleteEra and row.ObsoleteEra ~= "NO_ERA" and GameInfo.Eras[row.ObsoleteEra]
    if obsolete and startEra and startEra.ChronologyIndex >= obsolete.ChronologyIndex then return false end
    if not row.TraitType then return true end
    for _, id in ipairs(majors) do
        if hasTrait(id, row.TraitType) then return true end
    end
    return false
end

local function scheduleRaces(majors)
    local mode = lobbySize(majors)
    local seed = tonumber(GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED")) or Game.GetRandomSeed()
    local startEra = GameInfo.Eras[GameConfiguration.GetStartEra()]
    local schedule, count = {}, 0
    for key, curve in pairs(BBGPracticeWonderCurves[mode]) do
        if available(GameInfo.Buildings[key], majors, startEra) then
            local turn = claimTurn(seed, key, curve)
            if turn then
                schedule[key] = turn
                count = count + 1
            end
        end
    end
    Game:SetProperty("PRACTICE_WONDER_SCHEDULE", schedule)
    print(string.format("%slobby=%s scheduled=%d", prefix, modes[mode], count))
    return schedule
end

-- GameCore's CityBuildQueue:CanProduce raises "Not Implemented", so mirror its unlock checks here.
local function requirements(row)
    local needs = {districts = {}, religion = row.RequiresReligion, trait = row.TraitType}
    if row.PrereqTech then
        local tech = GameInfo.Technologies[row.PrereqTech]
        if not tech then return end
        needs.tech = tech.Index
    end
    if row.PrereqCivic then
        local civic = GameInfo.Civics[row.PrereqCivic]
        if not civic then return end
        needs.civic = civic.Index
    end
    for _, column in ipairs({"PrereqDistrict", "AdjacentDistrict"}) do
        local key = row[column]
        if key and key ~= "DISTRICT_CITY_CENTER" then
            local district = GameInfo.Districts[key]
            if not district then return end
            local options = {district.Index}
            for replace in GameInfo.DistrictReplaces() do
                local unique = replace.ReplacesDistrictType == key and GameInfo.Districts[replace.CivUniqueDistrictType]
                if unique then options[#options + 1] = unique.Index end
            end
            needs.districts[#needs.districts + 1] = options
        end
    end
    for prereq in GameInfo.BuildingPrereqs() do
        if prereq.Building == row.BuildingType then
            needs.buildings = needs.buildings or {}
            local building = GameInfo.Buildings[prereq.PrereqBuilding]
            if building then needs.buildings[#needs.buildings + 1] = building.Index end
            for replace in GameInfo.BuildingReplaces() do
                local unique = replace.ReplacesBuildingType == prereq.PrereqBuilding and GameInfo.Buildings[replace.CivUniqueBuildingType]
                if unique then needs.buildings[#needs.buildings + 1] = unique.Index end
            end
        end
    end
    return needs
end

local function shortfall(city, needs)
    local id = city:GetOwner()
    local player = Players[id]
    if needs.religion then
        local created = player:GetReligion():GetReligionTypeCreated()
        local religion = created >= 0 and GameInfo.Religions[created]
        if not religion or religion.Pantheon then return end
    end
    if needs.trait and not hasTrait(id, needs.trait) then return end
    local missing = {}
    if needs.tech and not player:GetTechs():HasTech(needs.tech) then missing[#missing + 1] = "tech" end
    if needs.civic and not player:GetCulture():HasCivic(needs.civic) then missing[#missing + 1] = "civic" end
    local districts = city:GetDistricts()
    for _, options in ipairs(needs.districts) do
        local found = false
        for _, index in ipairs(options) do
            if districts:HasDistrict(index, true) then found = true break end
        end
        if not found then missing[#missing + 1] = "district" end
    end
    if needs.buildings then
        local buildings, found = city:GetBuildings(), false
        for _, index in ipairs(needs.buildings) do
            if buildings:HasBuilding(index) and not buildings:IsPillaged(index) then found = true break end
        end
        if not found then missing[#missing + 1] = "building" end
    end
    return missing
end

local function inRange(city, plot)
    return Map.GetPlotDistance(city:GetX(), city:GetY(), plot:GetX(), plot:GetY()) <= 3
end

local function findSite(city, row, needs)
    local queue = city:GetBuildQueue()
    local active = queue:CurrentlyBuilding() == row.BuildingType
    local missing = not active and shortfall(city, needs)
    if not active and (not missing or #missing > 0) then return end
    local site
    for _, plot in ipairs(city:GetOwnedPlots()) do
        if plot:GetWonderType() == row.Index and not plot:IsWonderComplete() then
            return plot, active and 1 or 2
        end
        if not active and (not site or plot:GetIndex() < site:GetIndex())
            and inRange(city, plot) and plot:CanHaveWonder(row.Index, city:GetOwner(), city:GetID()) then
            site = plot
        end
    end
    return site, 3
end

local function terrainRules(row)
    local function set(rows, column, info)
        local found, values = false, {}
        for entry in rows do
            if entry.BuildingType == row.BuildingType and info[entry[column]] then
                found, values[info[entry[column]].Index] = true, true
            end
        end
        return values, found
    end
    local rules = {}
    rules.terrains, rules.limited = set(GameInfo.Building_ValidTerrains(), "TerrainType", GameInfo.Terrains)
    rules.features = set(GameInfo.Building_ValidFeatures(), "FeatureType", GameInfo.Features)
    rules.required, rules.feature = set(GameInfo.Building_RequiredFeatures(), "FeatureType", GameInfo.Features)
    rules.resource = row.AdjacentResource and GameInfo.Resources[row.AdjacentResource].Index
    rules.improvement = row.AdjacentImprovement and GameInfo.Improvements[row.AdjacentImprovement].Index
    return rules
end

local function terrainFits(plot, city, row, rules)
    if rules.limited and not rules.terrains[plot:GetTerrainType()] then return false end
    if not rules.limited and (plot:IsWater() or plot:IsMountain()) then return false end
    if plot:IsNaturalWonder() then return false end
    local feature = plot:GetFeatureType()
    if rules.feature and not rules.required[feature] then return false end
    if not rules.feature and feature >= 0 and not rules.features[feature] then return false end
    if row.RequiresRiver and not plot:IsRiver() or row.RequiresAdjacentRiver and not plot:IsRiverAdjacent()
        or row.Coast and row.Coast ~= 0 and not plot:IsCoastalLand()
        or row.MustBeLake and not plot:IsLake() or row.MustNotBeLake and plot:IsLake()
        or row.MustBeAdjacentLand and not plot:IsAdjacentToLand() then return false end
    local beside = Map.GetPlotDistance(city:GetX(), city:GetY(), plot:GetX(), plot:GetY()) == 1
    if row.AdjacentDistrict == "DISTRICT_CITY_CENTER" and not beside then return false end
    if row.AdjacentCapital and not (beside and city:GetID() == Players[city:GetOwner()]:GetCities():GetCapitalCity():GetID()) then return false end
    local mountain, resource, improvement = not row.AdjacentToMountain, not rules.resource, not rules.improvement
    for _, near in ipairs(Map.GetAdjacentPlots(plot:GetX(), plot:GetY())) do
        mountain = mountain or near:IsMountain()
        resource = resource or near:GetResourceType() == rules.resource
        improvement = improvement or near:GetImprovementType() == rules.improvement
    end
    return mountain and resource and improvement
end

local function findFallbackSite(city, row, rules)
    local site, best
    for _, plot in ipairs(city:GetOwnedPlots()) do
        if inRange(city, plot) and plot:GetDistrictType() < 0 and plot:GetWonderType() < 0 and plot:GetResourceType() < 0
            and (plot:CanHaveWonder(row.Index, city:GetOwner(), city:GetID()) or terrainFits(plot, city, row, rules)) then
            local value = plot:GetImprovementType() >= 0 and 1000 or 0
            for yield in GameInfo.Yields() do value = value + plot:GetYield(yield.Index) end
            if not site or value < best or value == best and plot:GetIndex() < site:GetIndex() then site, best = plot, value end
        end
    end
    return site
end

local function addFallbacks(candidates, row, needs, majors, humans)
    local rules = terrainRules(row)
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsAlive() and not player:IsHuman() and not humans[player:GetTeam()] then
            for _, city in player:GetCities():Members() do
                local missing = shortfall(city, needs)
                local plot = missing and findFallbackSite(city, row, rules)
                if plot then
                    candidates[#candidates + 1] = {city = city, plot = plot, id = id, team = 1, priority = 4, missing = missing}
                end
            end
        end
    end
end

local function wonderCounts(majors)
    local counts = {}
    for _, id in ipairs(majors) do
        counts[id] = 0
        for _, city in Players[id]:GetCities():Members() do
            for building in GameInfo.Buildings() do
                if building.IsWonder and city:GetBuildings():HasBuilding(building.Index) then counts[id] = counts[id] + 1 end
            end
        end
    end
    return counts
end

local function claim(row, majors, turn)
    local needs = requirements(row)
    if not needs then return false, "unknown prerequisite in database" end
    local humans, candidates, racing, opposing = {}, {}, {}, false
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsHuman() and player:GetTeam() >= 0 then humans[player:GetTeam()] = true end
    end
    local alive = PlayerManager.GetAliveIDs()
    table.sort(alive)
    for _, id in ipairs(alive) do
        local player = Players[id]
        for _, city in player:GetCities():Members() do
            if city:GetBuildings():HasBuilding(row.Index) then return true end
            if city:GetBuildQueue():CurrentlyBuilding() == row.BuildingType then
                racing[#racing + 1] = city
            end
        end
    end
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsAlive() and not player:IsHuman() then
            for _, city in player:GetCities():Members() do
                local plot, priority = findSite(city, row, needs)
                if plot then
                    local team = humans[player:GetTeam()] and 2 or 1
                    opposing = opposing or team == 1
                    candidates[#candidates + 1] = {city = city, plot = plot, id = id, priority = priority, team = team}
                end
            end
        end
    end
    if not opposing then
        local ok, err = pcall(addFallbacks, candidates, row, needs, majors, humans)
        if not ok then print(prefix .. "fallback error for " .. row.BuildingType .. ": " .. tostring(err)) end
    end
    local owned = wonderCounts(majors)
    table.sort(candidates, function(a, b)
        if a.team ~= b.team then return a.team < b.team end
        if a.priority ~= b.priority then return a.priority < b.priority end
        if a.missing and #a.missing ~= #b.missing then return #a.missing < #b.missing end
        if owned[a.id] ~= owned[b.id] then return owned[a.id] < owned[b.id] end
        if a.id ~= b.id then return a.id < b.id end
        return a.city:GetID() < b.city:GetID()
    end)
    local winner, city, plot
    for _, candidate in ipairs(candidates) do
        city, plot = candidate.city, candidate.plot
        local queue = city:GetBuildQueue()
        if candidate.priority == 1 then
            queue:FinishProgress()
        else
            queue:CreateIncompleteBuilding(row.Index, plot:GetIndex(), 100)
        end
        if city:GetBuildings():HasBuilding(row.Index) and plot:GetWonderType() == row.Index and plot:IsWonderComplete() then
            winner = candidate
            break
        end
        if candidate.priority == 1 or plot:GetWonderType() == row.Index then return false, "completion not confirmed" end
    end
    if not winner then return false, #candidates > 0 and "placement refused" or "no legal site" end
    local note = winner.missing and " fallback missing=" .. (#winner.missing > 0 and table.concat(winner.missing, "+") or "placement") or ""
    print(string.format("%sT%d %s p%d city=%s (%d) plot=%d%s", prefix, turn, row.BuildingType,
        winner.id, city:GetName(), city:GetID(), plot:GetIndex(), note))
    for _, other in ipairs(racing) do
        local otherQueue = other:GetBuildQueue()
        if (other:GetOwner() ~= winner.id or other:GetID() ~= city:GetID())
            and otherQueue:CurrentlyBuilding() == row.BuildingType then
            otherQueue:CheckActiveProduction()
        end
    end
    return true
end

local function onTurn()
    local turn = Game.GetCurrentGameTurn() - GameConfiguration.GetStartTurn() + 1
    local previous = Game:GetProperty("PRACTICE_WONDER_TURN")
    if previous == turn then return end
    local majors = PlayerManager.GetWasEverAliveMajorIDs()
    local schedule = Game:GetProperty("PRACTICE_WONDER_SCHEDULE")
    if not previous then schedule = scheduleRaces(majors) end
    Game:SetProperty("PRACTICE_WONDER_TURN", turn)
    local due = {}
    for key, date in pairs(schedule or {}) do
        if turn >= date then due[#due + 1] = key end
    end
    table.sort(due)
    for _, key in ipairs(due) do
        local row, last = GameInfo.Buildings[key], schedule[key] + retries
        local done, reason = false, "missed its last try at T" .. last
        if row and turn <= last then
            local ok, result, detail = pcall(claim, row, majors, turn)
            if ok then done, reason = result, detail else reason = "error: " .. tostring(result) end
        end
        if row and not done then
            print(string.format("%sT%d %s %s; %s", prefix, turn, key, reason,
                turn >= last and "giving up" or "retry next turn"))
        end
        if done or turn >= last or not row then schedule[key] = nil end
    end
    if #due > 0 then Game:SetProperty("PRACTICE_WONDER_SCHEDULE", schedule) end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
