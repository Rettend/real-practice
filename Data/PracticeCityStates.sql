-- Ban the AI's dedicated city-state declaration action.
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
VALUES ('PRACTICE_NO_MINOR_WAR', 'MODIFIER_PLAYER_ADJUST_BANNED_DIPLOMATIC_ACTION', 'PLAYER_IS_AI');
INSERT INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('PRACTICE_NO_MINOR_WAR', 'DiplomaticActionType', 'DIPLOACTION_DECLARE_WAR_MINOR_CIV'),
    ('PRACTICE_NO_MINOR_WAR', 'Banned', 1);
INSERT INTO TraitModifiers (TraitType, ModifierId)
VALUES ('TRAIT_LEADER_MAJOR_CIV', 'PRACTICE_NO_MINOR_WAR');

-- CityStates.lua also uses surprise war. Apply Canada's target-specific ban only to city-states.
CREATE TEMPORARY VIEW PracticeCityStates AS
    SELECT 'PRACTICE_NO_SURPRISE_WAR_ON_' || CivilizationType AS Id, CivilizationType
    FROM Civilizations WHERE StartingCivilizationLevelType = 'CIVILIZATION_LEVEL_CITY_STATE';

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
    SELECT Id, 'MODIFIER_PLAYER_ADJUST_BANNED_DIPLOMATIC_ACTION_SPECIFIC_CIVILIZATION', 'PLAYER_IS_AI'
    FROM PracticeCityStates;
INSERT INTO ModifierArguments (ModifierId, Name, Value)
    SELECT Id, 'DiplomaticActionType', 'DIPLOACTION_DECLARE_SURPRISE_WAR' FROM PracticeCityStates
    UNION ALL SELECT Id, 'CivilizationType', CivilizationType FROM PracticeCityStates;
INSERT INTO TraitModifiers (TraitType, ModifierId)
    SELECT 'TRAIT_LEADER_MAJOR_CIV', Id FROM PracticeCityStates;

DROP VIEW PracticeCityStates;
