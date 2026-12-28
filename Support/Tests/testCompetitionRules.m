function tests = testCompetitionRules
%TESTCOMPETITIONRULES Public synthetic tests for payload rules and scoring.

tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testDirectory = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(testDirectory));
validationDirectory = fullfile(projectRoot, 'Core', 'Validation');
analysisDirectory = fullfile(projectRoot, 'Support', 'Flight Analysis');
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(validationDirectory));
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(analysisDirectory));
end

function testRegularPayloadValidationAndScore(testCase)
[geometry, initial, propulsionData, aeroData] = regularDesign;
competition = regularCompetition;

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);
score = computeFlightScore( ...
    competition, true, struct('PayloadMass_kg', ...
    initial.Mass.Payload));

verifyEqual(testCase, report.OverallStatus, "Pass");
verifyEqual(testCase, report.Timing.MissionTimeMax_s, 240);
verifyTrue(testCase, report.Timing.MissionTimeIsProjectDefault);
verifyEqual(testCase, score.EmptyBottleCount, 2);
verifyEqual(testCase, score.FilledBottleCount, 1);
verifyEqual(testCase, score.RawFlightScore, 17);
verifyEqual(testCase, score.ValidatedFlightScore, 17);
verifyEqual(testCase, score.PredictionBonusCandidate, 10);
end

function testIdentityIsNotRequiredForPreflight(testCase)
selection=struct('Competition',"SAE AERO DESIGN",'Class',"Advanced");
[competition,checks]=buildCompetitionValidationInput(selection);
verifyEmpty(testCase,checks);
verifyFalse(testCase,isfield(competition,'Team'));
verifyEqual(testCase,competition.Class,"Advanced");
end

function testRegularPayloadTotalMismatchFails(testCase)
[geometry, initial, propulsionData, aeroData] = regularDesign;
competition = regularCompetition;
initial.Mass.Payload = initial.Mass.Payload + 0.1;
initial.Mass.GrossTO = initial.Mass.Empty + initial.Mass.Payload;

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);
totalCheck = report.RuleChecks(report.RuleChecks.RuleID == ...
    "SAE-R-PAYLOAD-TOTAL", :);

verifyEqual(testCase, totalCheck.Status, "Fail");
verifyEqual(testCase, report.OverallStatus, "Fail");
end

function testMissingRegularPayloadInputsAreReported(testCase)
[geometry, initial, propulsionData, aeroData] = regularDesign;
competition = rmfield(regularCompetition, 'Payload');

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);

verifyEqual(testCase, report.OverallStatus, "Incomplete");
verifyTrue(testCase, any(report.EvidenceRequired.RuleID == ...
    "SAE-R-PAYLOAD-EMPTY-MASS"));
verifyTrue(testCase, any(report.EvidenceRequired.RuleID == ...
    "SAE-R-PAYLOAD-FILLED-MASS"));
end

function testMicroPayloadValidationAndScore(testCase)
[geometry, initial, propulsionData, aeroData] = microDesign;
competition = microCompetition;

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);
score = computeFlightScore( ...
    competition, true, struct('PayloadMass_kg', ...
    initial.Mass.Payload));
expectedScore = 1.25 * ...
    (competition.Payload.InternalPayloadMass_kg / 0.45359237) * 2;

verifyEqual(testCase, report.OverallStatus, "Pass");
verifyEqual(testCase, score.DragArticleCount, 2);
verifyEqual(testCase, score.RawFlightScore, expectedScore, ...
    'AbsTol', 1e-12);
verifyEqual(testCase, score.ValidatedFlightScore, expectedScore, ...
    'AbsTol', 1e-12);
verifyTrue(testCase, score.PayloadConfigurationValid);
end

function testMicroArticleMinimumMassFails(testCase)
[geometry, initial, propulsionData, aeroData] = microDesign;
competition = microCompetition;
competition.Payload.DragArticleMasses_kg(1) = 0.4;
initial.Mass.Payload = ...
    competition.Payload.InternalPayloadMass_kg + ...
    sum(competition.Payload.DragArticleMasses_kg);
initial.Mass.GrossTO = initial.Mass.Empty + initial.Mass.Payload;

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);
massCheck = report.RuleChecks(report.RuleChecks.RuleID == ...
    "SAE-M-PAYLOAD-ARTICLE-MASS", :);
score = computeFlightScore( ...
    competition, true, struct('PayloadMass_kg', ...
    initial.Mass.Payload));

verifyEqual(testCase, massCheck.Status, "Fail");
verifyFalse(testCase, score.PayloadConfigurationValid);
verifyEqual(testCase, score.ValidatedFlightScore, 0);
end

function testAdvancedScoringRemainsDeferred(testCase)
competition = struct( ...
    'Name', "SAE AERO DESIGN", 'Year', 2027, 'Class', "Advanced");

score = computeFlightScore(competition, true);

verifyFalse(testCase, score.Implemented);
verifyTrue(testCase, contains(score.Message, ...
    "Advanced Class mission scoring is deferred"));
end

function testAdvancedDesignValidationNeedsNoPayloadInputs(testCase)
[geometry, initial, propulsionData, aeroData] = regularDesign;
competition = struct( ...
    'Name', "SAE AERO DESIGN", 'Year', 2027, 'Class', "Advanced");

report = validateDesign( ...
    geometry, initial, propulsionData, aeroData, competition);

verifyEqual(testCase, report.OverallStatus, "Pass");
verifyFalse(testCase, any(contains( ...
    report.EvidenceRequired.RuleID, "PAYLOAD")));
end

function testUnsupportedCompetitionRejected(testCase)
[geometry, initial, propulsionData, aeroData] = regularDesign;
for name=["AIAA DBF","No competition","Other"]
    competition=struct('Name',name);
    verifyError(testCase,@()validateDesign(geometry,initial,propulsionData,aeroData,competition), ...
        'validateDesign:InvalidCompetition');
end
end

function testRegularWorkflowBuildsOnlyRegularPayload(testCase)
teamInfo = validationTeam("Regular");
classPayload.EmptyBottleCount = 2;
classPayload.EmptyBottleMass_kg = 0.5;
classPayload.FilledBottleCount = 1;
classPayload.FilledBottleMass_kg = 1.9;
classPayload.InternalPayloadMass_kg = 99;

[competition, teamChecks] = ...
    buildCompetitionValidationInput(teamInfo, classPayload);

verifyEqual(testCase, competition.Payload.EmptyBottleMasses_kg, ...
    [0.5, 0.5]);
verifyEqual(testCase, competition.Payload.FilledBottleMasses_kg, 1.9);
verifyFalse(testCase, isfield( ...
    competition.Payload, 'InternalPayloadMass_kg'));
verifyTrue(testCase, all(teamChecks.Status == "Pass"));
end

function testMicroWorkflowUsesSelectedArticleCount(testCase)
teamInfo = validationTeam("Micro");
classPayload.InternalPayloadMass_kg = 0.7;
classPayload.DragArticleCount = 2;
classPayload.Article1Type = "Banana";
classPayload.Article1Mass_kg = 0.5;
classPayload.Article2Type = "Waffle";
classPayload.Article2Mass_kg = 0.25;
classPayload.Article3Type = "Flying Pig";
classPayload.Article3Mass_kg = 0.35;

competition = buildCompetitionValidationInput(teamInfo, classPayload);

verifyEqual(testCase, competition.Payload.DragArticleTypes, ...
    ["Banana", "Waffle"]);
verifyEqual(testCase, competition.Payload.DragArticleMasses_kg, ...
    [0.5, 0.25]);
verifyFalse(testCase, isfield( ...
    competition.Payload, 'EmptyBottleMasses_kg'));
end

function testAdvancedWorkflowIgnoresOtherClassPayload(testCase)
teamInfo = validationTeam("Advanced");
classPayload.EmptyBottleCount = 50;
classPayload.InternalPayloadMass_kg = 50;

competition = buildCompetitionValidationInput(teamInfo, classPayload);

verifyFalse(testCase, isfield(competition, 'Payload'));
end

function testMicroScoreAppearsInPostFlightReport(testCase)
options = defaultFlightAnalysisOptions;
competition = microCompetition;
options.Competition.Name = competition.Name;
options.Competition.Year = competition.Year;
options.Competition.Class = competition.Class;
options.Competition.Payload = competition.Payload;
time = (0:0.1:2).';
zerosLikeTime = zeros(size(time));
flightData = table( ...
    time, zerosLikeTime, zerosLikeTime, zerosLikeTime, ...
    zerosLikeTime, zerosLikeTime, ...
    'VariableNames', {'Time_s', 'North_m', 'East_m', ...
    'AltitudeMSL_m', 'AltitudeAGL_m', 'GroundSpeed_mps'});
context = struct( ...
    'PayloadMass_kg', 1.45, ...
    'EmptyMass_kg', 2, ...
    'EnvironmentMultiplier', 1, ...
    'EnvironmentName', "Synthetic");

result = analyzeFlightData(flightData, options, context);
[reportText, ~] = formatFlightAnalysisReport(result);

verifyTrue(testCase, contains( ...
    reportText, "2027 Micro per-flight score"));
end

function [geometry, initial, propulsionData, aeroData] = regularDesign
geometry = commonGeometry;
geometry.Span = 2;
geometry.MAC = 0.2;
geometry.Length = 2;
geometry.PropRadius_m = 0.1;

initial.Mass.Empty = 4;
initial.Mass.Payload = 3;
initial.Mass.GrossTO = 7;

propulsionData = commonPropulsion;
propulsionData.motorCount = 2;
propulsionData.propellerCount = 2;
propulsionData.motorToPropRPMRatio = 1;
propulsionData.batteryCells = 4;
propulsionData.batteryCapacity_mAh = 2200;

aeroData = commonAeroData;
end

function competition = regularCompetition
competition = struct( ...
    'Name', "SAE AERO DESIGN", 'Year', 2027, 'Class', "Regular");
competition.Payload.EmptyBottleMasses_kg = [0.5, 0.6];
competition.Payload.FilledBottleMasses_kg = 1.9;
competition.Scoring.PredictedMaximumFlightScore = 17;
end

function [geometry, initial, propulsionData, aeroData] = microDesign
geometry = commonGeometry;
geometry.Span = 1;
geometry.PropRadius_m = 0.127;

initial.Mass.Empty = 2;
initial.Mass.Payload = 1.45;
initial.Mass.GrossTO = 3.45;

propulsionData = commonPropulsion;
propulsionData.motorCount = 1;
propulsionData.propellerCount = 1;
propulsionData.motorToPropRPMRatio = 1;
propulsionData.batteryCells = 3;
propulsionData.batteryCapacity_mAh = 1000;

aeroData = commonAeroData;
end

function competition = microCompetition
competition = struct( ...
    'Name', "SAE AERO DESIGN", 'Year', 2027, 'Class', "Micro");
competition.Payload.InternalPayloadMass_kg = 0.7;
competition.Payload.DragArticleTypes = ["Banana", "Waffle"];
competition.Payload.DragArticleMasses_kg = [0.5, 0.25];
end

function teamInfo = validationTeam(className)
teamInfo.Competition = "SAE AERO DESIGN";
teamInfo.Class = className;
teamInfo.TeamName = "Synthetic Team";
teamInfo.University = "Example University";
teamInfo.Country = "Example Country";
teamInfo.TeamNumber = "123";
end

function geometry = commonGeometry
geometry.Area = 0.5;
geometry.AR = 8;
geometry.CG_percentMAC = 25;
geometry.Span = 1;
geometry.MAC = 0.2;
geometry.Length = 1;
geometry.PropRadius_m = 0.1;
end

function propulsionData = commonPropulsion
propulsionData.maxThrust_N = 100;
propulsionData.Throttle = [0, 100];
end

function aeroData = commonAeroData
aeroData.CLmax = 1.2;
aeroData.CLalpha_perDeg = 0.1;
aeroData.CD0 = 0.03;
aeroData.stallCaptured = true;
end
