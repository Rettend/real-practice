-- Online speed halves these Standard-speed limits.
UPDATE Eras_XP1 SET GameEraMaximumTurns = 42 WHERE EraType = 'ERA_CLASSICAL';
UPDATE Eras_XP1 SET GameEraMaximumTurns = 40 WHERE EraType IN ('ERA_MEDIEVAL', 'ERA_RENAISSANCE', 'ERA_INDUSTRIAL');
