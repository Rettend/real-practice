-- Each level enables another +50% culture or +1 international route yield.
CREATE TEMPORARY TABLE PracticeSteps (
    PropertyName TEXT DEFAULT 'PRACTICE_CULTURE',
    Minimum INTEGER,
    YieldType TEXT DEFAULT 'YIELD_CULTURE',
    Amount INTEGER DEFAULT 50
);
INSERT INTO PracticeSteps (Minimum) VALUES
    (50), (100), (150), (200), (250), (300), (350), (400), (450), (500),
    (550), (600), (650), (700), (750), (800), (850), (900), (950), (1000),
    (1050), (1100), (1150), (1200), (1250), (1300), (1350), (1400), (1450), (1500),
    (1550), (1600), (1650), (1700), (1750), (1800), (1850), (1900), (1950), (2000);
INSERT INTO PracticeSteps (PropertyName, Minimum, YieldType, Amount)
    SELECT 'PRACTICE_GOLD', Minimum / 50, 'YIELD_GOLD', 1 FROM PracticeSteps WHERE Minimum <= 400;
INSERT INTO PracticeSteps VALUES ('PRACTICE_PRODUCTION', 1, 'YIELD_PRODUCTION', 1);

CREATE TEMPORARY VIEW PracticeLevels AS
    SELECT PropertyName || '_' || Minimum AS Id, * FROM PracticeSteps;

INSERT INTO Requirements (RequirementId, RequirementType)
    SELECT Id, 'REQUIREMENT_PLOT_PROPERTY_MATCHES' FROM PracticeLevels;
INSERT INTO RequirementArguments (RequirementId, Name, Value)
    SELECT Id, 'PropertyName', PropertyName FROM PracticeLevels
    UNION ALL SELECT Id, 'PropertyMinimum', Minimum FROM PracticeLevels;
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
    SELECT Id, 'REQUIREMENTSET_TEST_ALL' FROM PracticeLevels;
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    SELECT Id, Id FROM PracticeLevels;

-- The subject is a city, so plot requirements read its center just as in BBG's Amani bonuses.
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
    SELECT Id, CASE WHEN YieldType = 'YIELD_CULTURE'
        THEN 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'
        ELSE 'MODIFIER_PLAYER_CITIES_ADJUST_TRADE_ROUTE_YIELD_TO_OTHERS'
    END, 'PLAYER_IS_AI', Id FROM PracticeLevels;
INSERT INTO ModifierArguments (ModifierId, Name, Value)
    SELECT Id, 'YieldType', YieldType FROM PracticeLevels
    UNION ALL SELECT Id, 'Amount', Amount FROM PracticeLevels
    UNION ALL SELECT Id, 'Domestic', 0 FROM PracticeLevels WHERE YieldType <> 'YIELD_CULTURE';
INSERT INTO TraitModifiers (TraitType, ModifierId)
    SELECT 'TRAIT_LEADER_MAJOR_CIV', Id FROM PracticeLevels;

DROP VIEW PracticeLevels;
DROP TABLE PracticeSteps;
