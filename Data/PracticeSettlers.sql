-- Keep the conditional modifier for older saves. New games attach only the unconditional Isolationism effect.
INSERT INTO Requirements (RequirementId, RequirementType)
    VALUES ('PRACTICE_TWO_CITIES', 'REQUIREMENT_PLAYER_HAS_AT_LEAST_NUMBER_CITIES');
INSERT INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('PRACTICE_TWO_CITIES', 'Amount', 2);
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('PRACTICE_TWO_CITIES', 'REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('PRACTICE_TWO_CITIES', 'PRACTICE_TWO_CITIES');

INSERT INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('PRACTICE_NO_UNIT_SETTLER', 'MODIFIER_PLAYER_UNIT_BUILD_DISABLED', NULL),
    ('PRACTICE_TWO_CITIES_UNIT_SETTLER', 'MODIFIER_PLAYER_UNIT_BUILD_DISABLED', 'PRACTICE_TWO_CITIES');
INSERT INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('PRACTICE_NO_UNIT_SETTLER', 'UnitType', 'UNIT_SETTLER'),
    ('PRACTICE_TWO_CITIES_UNIT_SETTLER', 'UnitType', 'UNIT_SETTLER');
