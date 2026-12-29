if tonumber(GameConfiguration.GetValue("PRACTICE_CIVIL_SERVICE")) ~= 1 then return end

local civic = GameInfo.Civics["CIVIC_CIVIL_SERVICE"]
if not civic then return end

local function share(majors, teams)
    for _, id in ipairs(majors) do
        local player = Players[id]
        if teams[player:GetTeam()] and not player:IsHuman() then
            local culture = player:GetCulture()
            if not culture:HasCivic(civic.Index) then
                culture:SetCivic(civic.Index, true)
                print("[Real Practice] Civil Service for p" .. id)
            end
        end
    end
end

local function onCivicCompleted(id, index, cancelled)
    if cancelled or index ~= civic.Index then return end
    local player = Players[id]
    if not player or not player:IsHuman() or player:GetTeam() < 0 then return end

    local majors = PlayerManager.GetAliveMajorIDs()
    for _, major in ipairs(majors) do
        if major == id then
            share(majors, { [player:GetTeam()] = true })
            return
        end
    end
end

local function onTurn()
    local majors = PlayerManager.GetAliveMajorIDs()
    local teams = {}
    for _, id in ipairs(majors) do
        local player = Players[id]
        if player:IsHuman() and player:GetTeam() >= 0 and player:GetCulture():HasCivic(civic.Index) then
            teams[player:GetTeam()] = true
        end
    end
    if next(teams) then share(majors, teams) end
end

Events.CivicCompleted.Add(onCivicCompleted)
GameEvents.OnGameTurnStarted.Add(onTurn)
