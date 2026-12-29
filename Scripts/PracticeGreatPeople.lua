if tonumber(GameConfiguration.GetValue("PRACTICE_PEOPLE") or 0) ~= 1 then return end

local prefix = "[Real Practice] Great People "
local speed = GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()]
if not speed or speed.GameSpeedType ~= "GAMESPEED_ONLINE" then
    print(prefix .. "disabled: requires Online speed.")
    return
end

-- Turn when the leading player starts earning one, two, three or four points per turn.
local races = {
    MERCHANT = {district = "COMMERCIAL_HUB", building = "MARKET", pace = {26, 28, 30, 35}, interest = 13},
    SCIENTIST = {district = "CAMPUS", building = "LIBRARY", pace = {29, 34, 39, 45}, interest = 12},
    WRITER = {district = "THEATER", building = "AMPHITHEATER", pace = {36, 42, 48}, interest = 10},
    ENGINEER = {district = "INDUSTRIAL_ZONE", building = "WORKSHOP", pace = {46, 51, 56, 61}, interest = 11},
    GENERAL = {district = "ENCAMPMENT", building = "BARRACKS", pace = {28, 31, 35, 42}, interest = 7},
    ADMIRAL = {district = "HARBOR", building = "LIGHTHOUSE", pace = {28, 31, 36, 43}, interest = 6},
    ARTIST = {district = "THEATER", building = "ART_MUSEUM", interest = 5},
    MUSICIAN = {district = "THEATER", building = "BROADCAST_CENTER", interest = 4}
}

local prized = {}
for _, name in ipairs({"HYPATIA", "EUCLID", "IBN_FADLAN", "MARCUS_LICINIUS_CRASSUS", "COLAEUS",
    "ZHANG_QIAN", "BI_SHENG", "ISIDORE_OF_MILETUS", "FILIPPO_BRUNELLESCHI", "ISAAC_NEWTON"}) do
    prized["GREAT_PERSON_INDIVIDUAL_" .. name] = true
end

local districts = {}
for row in GameInfo.Districts() do districts[row.Index] = row.DistrictType end
for row in GameInfo.DistrictReplaces() do
    districts[GameInfo.Districts[row.CivUniqueDistrictType].Index] = row.ReplacesDistrictType
end

local function citiesFor(player)
    local cities = {}
    for _, district in player:GetDistricts():Members() do
        if district:IsComplete() and not district:IsPillaged() then
            local kind, city = districts[district:GetType()], district:GetCity()
            if city and kind then
                local output = city:GetYield(GameInfo.Yields.YIELD_PRODUCTION.Index)
                local best = cities[kind]
                if output > 0 then cities[kind .. city:GetID()] = {city = city, output = output} end
                if output > 0 and (not best or output > best.output or
                    (output == best.output and city:GetID() < best.city:GetID())) then
                    cities[kind] = {city = city, output = output}
                end
            end
        end
    end
    return cities
end

local function progress(player)
    local techs, culture = player:GetTechs(), player:GetCulture()
    local known, total, learned, count = 0, 0, 0, 0
    for row in GameInfo.Technologies() do
        total = total + 1
        if techs:HasTech(row.Index) then known = known + 1 end
    end
    for row in GameInfo.Civics() do
        count = count + 1
        if culture:HasCivic(row.Index) then learned = learned + 1 end
    end
    return math.max(known / total, learned / count)
end

local function offers()
    local list = {}
    for _, entry in ipairs(Game.GetGreatPeople():GetTimeline()) do
        local class = GameInfo.GreatPersonClasses[entry.Class]
        local person = entry.Individual and GameInfo.GreatPersonIndividuals[entry.Individual]
        local kind = class and string.gsub(class.GreatPersonClassType, "^GREAT_PERSON_CLASS_", "")
        if races[kind] and person and entry.Cost and entry.Cost > 0 then
            list[#list + 1] = {kind = kind, race = races[kind], class = entry.Class,
                id = entry.Individual, name = person.GreatPersonIndividualType, cost = entry.Cost}
        end
    end
    table.sort(list, function(a, b) return a.class < b.class end)
    return list
end

local function specialist(team, members, offer, cities)
    local key = "PRACTICE_PEOPLE_TEAM_" .. team .. "_" .. offer.class
    local id = Game:GetProperty(key)
    if id and Players[id]:IsAlive() and cities[id] then return id, Game:GetProperty(key .. "_DELAY") end
    local pool = {}
    for _, member in ipairs(members) do
        if cities[member]["DISTRICT_" .. offer.race.district] then pool[#pool + 1] = member end
    end
    if #pool == 0 then pool = members end
    id = pool[1 + Game.GetRandNum(#pool, "Practice specialist")]
    local delay = Game.GetRandNum(7, "Practice specialist pace") - 2
    if #members == 1 then delay = delay + 4 end
    print(prefix .. "team=" .. team .. " p" .. id .. " " .. offer.kind .. " start=" .. (offer.race.pace[1] + delay))
    Game:SetProperty(key, id)
    Game:SetProperty(key .. "_DELAY", delay)
    return id, delay
end

local function add(id, offer, amount, label)
    Players[id]:GetGreatPeoplePoints():ChangePointsTotal(offer.class, amount)
    print(label .. " " .. offer.name .. " +" .. amount)
end

local function compete(turn, id, list, cities, rates, totals, gains, team)
    local key = "PRACTICE_PROJECT_" .. id
    local active = Game:GetProperty(key)
    local label = prefix .. "T" .. turn .. " p" .. id
    local best, score, current
    for _, offer in ipairs(list) do
        local class, race = offer.class, offer.race
        local own = totals[id][class]
        local district = "DISTRICT_" .. race.district
        local site = cities[district]
        if active == offer.id then site = cities[district .. Game:GetProperty(key .. "_CITY")] end
        local rate = rates[class] or 0
        local extra = math.max(0, rate - math.floor(gains[id][class]))
        if own < offer.cost and extra > 0 then
            add(id, offer, extra, label .. " pace")
            own = own + extra
        end
        if site and own < offer.cost then
            local rival, eta = 0, math.huge
            for _, other in ipairs(team.majors) do
                if Players[other]:GetTeam() ~= team.id then
                    local points, gain = totals[other][class], gains[other][class]
                    rival = math.max(rival, points)
                    if points >= offer.cost then eta = 0
                    elseif gain > 0 then eta = math.min(eta, (offer.cost - points) / gain) end
                end
            end
            if active == offer.id then
                if eta > 0 and eta >= Game:GetProperty(key .. "_DUE") - turn then current = offer end
            elseif not active and eta >= 2 and turn >= 27 then
                local building = GameInfo.Buildings["BUILDING_" .. race.building]
                local built = building and site.city:GetBuildings():HasBuilding(building.Index)
                local chance = race.interest + (prized[offer.name] and 14 or 0) + (built and 6 or 0)
                    + math.floor(10 * own / offer.cost + 14 * rival / offer.cost)
                local roll = Game.GetRandNum(100, "Practice project interest")
                if roll < chance and (not score or chance - roll > score) then
                    best, score = {offer = offer, site = site, eta = eta, left = offer.cost - own,
                        income = math.max(rate, gains[id][class])}, chance - roll
                end
            end
        end
    end
    if active then
        if not current then
            print(label .. " stop project for individual " .. active)
        elseif turn >= Game:GetProperty(key .. "_DUE") then
            add(id, current, Game:GetProperty(key .. "_POINTS"), label .. " finish project")
        else
            return
        end
        Game:SetProperty(key, nil)
    elseif best then
        local p = progress(Players[id])
        local cost = math.floor(12.5 * (1 + 14 * p))
        local turns = math.max(2, math.ceil(cost / best.site.output))
        local base = best.offer.race.district == "THEATER" and 5 or 10
        local award = math.floor(base * (1 + 7 * p))
        if turns > best.eta or turns * best.income >= best.left or turn + turns > 80 then return end
        if best.eta < turns * 2 and award + best.eta * best.income < best.left then return end
        Game:SetProperty(key, best.offer.id)
        Game:SetProperty(key .. "_CITY", best.site.city:GetID())
        Game:SetProperty(key .. "_DUE", turn + turns)
        Game:SetProperty(key .. "_POINTS", award)
        print(label .. " start project " .. best.offer.name .. " city=" .. best.site.city:GetID()
            .. " cost=" .. cost .. " due=" .. (turn + turns) .. " points=" .. award)
    end
end

local function onTurn()
    local turn = Game.GetCurrentGameTurn() - GameConfiguration.GetStartTurn() + 1
    if turn < 23 or turn > 80 or Game:GetProperty("PRACTICE_PEOPLE_TURN") == turn then return end
    Game:SetProperty("PRACTICE_PEOPLE_TURN", turn)
    local ids = PlayerManager.GetWasEverAliveMajorIDs()
    table.sort(ids)
    local human, teams, members, majors = {}, {}, {}, {}
    for _, id in ipairs(ids) do
        local player = Players[id]
        local team = player:GetTeam()
        if player:IsHuman() then human[team] = true end
        if team >= 0 and player:IsAlive() then
            majors[#majors + 1] = id
            if not members[team] then
                teams[#teams + 1] = team
                members[team] = {}
            end
            table.insert(members[team], id)
        end
    end
    if not next(human) then return end
    local list, totals, gains, rates, cities = offers(), {}, {}, {}, {}
    for _, id in ipairs(majors) do
        totals[id], gains[id], rates[id] = {}, {}, {}
        local points = Players[id]:GetGreatPeoplePoints()
        for _, offer in ipairs(list) do
            local class = offer.class
            local value = points:GetPointsTotal(class)
            local key = "PRACTICE_POINTS_" .. id .. "_" .. class
            totals[id][class] = value
            gains[id][class] = math.max(0, value - (Game:GetProperty(key) or value))
        end
        if not human[Players[id]:GetTeam()] then
            cities[id] = citiesFor(Players[id])
        end
    end
    for _, team in ipairs(teams) do
        if not human[team] then
            for _, offer in ipairs(list) do
                local pace = offer.race.pace
                if pace and turn >= pace[1] - 2 then
                    local id, delay = specialist(team, members[team], offer, cities)
                    if cities[id]["DISTRICT_" .. offer.race.district] or
                        (offer.kind ~= "GENERAL" and offer.kind ~= "ADMIRAL") then
                        for i, start in ipairs(pace) do
                            if turn >= start + delay then rates[id][offer.class] = i end
                        end
                    end
                end
            end
            for _, id in ipairs(members[team]) do
                compete(turn, id, list, cities[id], rates[id], totals, gains, {id = team, majors = majors})
            end
        end
    end
    for _, id in ipairs(majors) do
        local points = Players[id]:GetGreatPeoplePoints()
        for _, offer in ipairs(list) do
            Game:SetProperty("PRACTICE_POINTS_" .. id .. "_" .. offer.class, points:GetPointsTotal(offer.class))
        end
    end
end

GameEvents.OnGameTurnStarted.Add(onTurn)
