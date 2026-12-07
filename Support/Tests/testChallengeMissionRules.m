function tests=testChallengeMissionRules
tests=functiontests(localfunctions);
end

function testClassDistancesAndCommonCircuit(testCase)
expected=[30.48 121.92 121.92;15.24 106.68 60.96;Inf 121.92 Inf];
names=["Regular","Micro","Advanced"];
for k=1:3
    rules=challengeMissionRules2027(names(k));
    verifyEqual(testCase,[rules.Takeoff.DistanceLimit_m rules.Circuit.TurnDistanceMin_m ...
        rules.Landing.DistanceLimit_m],expected(k,:),'AbsTol',1e-12);
    verifyEqual(testCase,rules.Circuit.RequiredCircuits,1);
    verifyTrue(testCase,rules.Circuit.FirstAttemptOnly);
    verifyTrue(testCase,rules.Circuit.SameTurnDirection);
end
end

function testOwnerClarifications(testCase)
rules=challengeMissionRules2027;
verifyEqual(testCase,rules.Landing.StopSpeed_mps,0.05);
verifyEqual(testCase,rules.Landing.StopSustain_s,1);
verifyTrue(testCase,rules.Landing.TerminalStopException);
verifyEqual(testCase,rules.Landing.AltitudeAGLMax_m,0.5);
verifyEqual(testCase,rules.Circuit.HeadingTolerance_deg,10);
verifyEqual(testCase,rules.Circuit.CruiseBandAGL_m,[25 35]);
verifyEqual(testCase,rules.Duration_s,240);
verifyEqual(testCase,rules.Points.Maximum,25);
verifyEqual(testCase,rules.EnvironmentMultiplier,1);
verifyFalse(testCase,isfield(rules.Circuit,'EqualRadiusTolerance_m'));
end
