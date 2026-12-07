function result = scoringEngine(simData, initial, environment)
%SCORINGENGINE Compatibility wrapper for the post-flight analysis system.
%
% New code should call runPostFlightAnalysis or analyzeFlightData directly.

warning('FlightAnalysis:LegacyScoringEngine', ...
    ['scoringEngine is retained for compatibility. Use ' ...
    'runPostFlightAnalysis for the complete report.']);

options = defaultFlightAnalysisOptions;
options.ShowDialog = false;
options.AssignToBaseWorkspace = false;

context.EnvironmentName = environmentName(environment);
context.EnvironmentMultiplier = environmentMultiplier(environment);
context.EmptyMass_kg = initial.Mass.Empty;
context.PayloadMass_kg = initial.Mass.Payload;
context.GroundElevation_m = 0;

flightData = extractFlightData(simData, context.GroundElevation_m);
result = analyzeFlightData(flightData, options, context);
[result.scoreBreakdown, ~] = formatFlightAnalysisReport(result);

% Preserve the most commonly used fields from the legacy result.
result.missionScore = result.Scoring.SimulatorMissionScore;
result.lapsCompleted = result.Laps.Total;
result.payloadRatio = result.Scoring.PayloadRatio;
result.envMultiplier = result.Scoring.EnvironmentMultiplier;
result.maxAltitude_m = result.MaximumAltitudeAGL_m;
result.landingDetected = result.Landing.TouchdownDetected;
result.flightTime_s = result.AirborneTime_s;

fprintf('\n%s\n\n', result.scoreBreakdown);
end

function name = environmentName(environment)
if isfield(environment, 'Name')
    name = environment.Name;
elseif isfield(environment, 'name')
    name = environment.name;
else
    name = 'Unknown';
end
end

function multiplier = environmentMultiplier(environment)
if isfield(environment, 'Multiplier')
    multiplier = environment.Multiplier;
elseif isfield(environment, 'ScoreMultiplier')
    multiplier = environment.ScoreMultiplier;
else
    multiplier = 1;
end
end
