function options = defaultFlightAnalysisOptions(initial)
%DEFAULTFLIGHTANALYSISOPTIONS Default post-flight detection and scoring settings.
% With explicit main-model initial conditions, record the common scene runway.
% Without them, imported logs retain unknown origins: defaults are not evidence.

rules = aeroRules2027;

options.Enabled = true;
options.ShowDialog = true;
options.ShowPlots = true;
options.AssignToBaseWorkspace = true;
options.ResultVariable = ''; % Legacy explicit override only; normal result is simulation.Results.
options.MinimumSamples = 10;
options.GroundElevation_m = NaN;

options.TakeoffAltitude_m = 0.5;
options.MinimumAirborneDuration_s = 0.5;
options.TouchdownAltitude_m = 0.3;
options.MinimumGroundDuration_s = 0.5;
options.StopSpeed_mps = 0.05;
options.MinimumStoppedDuration_s = 1.0;
mission = challengeMissionRules2027;
options.TerminalStop = struct('Enabled',mission.Landing.TerminalStopException, ...
    'MissionDuration_s',mission.Duration_s,'RuleVersion',mission.Version);

options.FirstTurn.MinimumOutboundDistance_m = 10;
options.FirstTurn.HeadingChangeThreshold_deg = 20;
options.FirstTurn.MinimumSustainedDuration_s = 0.5;
options.FirstTurn.MinimumGroundSpeed_mps = 1;

options.LapGateRadius_m = 75;
options.LapExcursionRadius_m = 100;
options.MinimumLapDuration_s = 5;
options.LandingLapRadius_m = 125;

options.Runway.Enabled = true;
options.Runway.OriginNorth_m = NaN;
options.Runway.OriginEast_m = NaN;
options.Runway.Heading_deg = 0; % Standard runway is along simulation North / +X.
options.Runway.Length_m = ...
    rules.Regular.LandingZoneMax_ft * rules.Conversion.FtToM;
options.Runway.HalfWidth_m = 5;
options.Runway.StartAlong_m = 0;
if nargin > 0
    options.Runway = sceneRunway(initial,options.Runway);
end

options.Competition.Name = rules.Competition;
options.Competition.Year = 2027;
options.Competition.Class = "Regular";
options.Competition.RegularClassTakeoffLimit_m = ...
    rules.Regular.TakeoffDistanceMax_ft * rules.Conversion.FtToM;
options.Competition.RegularClassFirstTurnDistance_m = ...
    rules.Regular.FirstTurnDistanceMin_ft * rules.Conversion.FtToM;
options.Competition.RegularClassUnloadTimeLimit_s = ...
    rules.Regular.UnloadTimeMax_s;
options.Competition.RegularClassMissionTimeLimit_s = ...
    rules.Regular.MissionTimeMax_s;
options.Competition.RegularClassMissionTimeIsProjectDefault = ...
    rules.Regular.MissionTimeIsProjectDefault;
options.Competition.RegularClassEmptyBottlePoints = ...
    rules.Regular.Scoring.EmptyBottlePoints;
options.Competition.RegularClassFilledBottlePoints = ...
    rules.Regular.Scoring.FilledBottlePoints;
options.Competition.RegularClassPredictionBonusMax = ...
    rules.Regular.Scoring.PredictionBonusMax;
options.Competition.EmptyBottleCount = NaN;
options.Competition.FilledBottleCount = NaN;
options.Competition.PredictedMaximumFlightScore = NaN;

options.Context = struct;
end

function runway = sceneRunway(initial,runway)
% The origin is the START station, not the physical pavement threshold.
% Keep that reference for class landing-zone limits; pavement begins at -7 m.
validateattributes(initial.Xe,{'numeric'},{'real','finite','vector','numel',3});
validateattributes(initial.Unreal.RunwayStart_m,{'numeric'}, ...
    {'real','finite','vector','numel',3});
rotation = initial.Unreal.NEDToRunway(1:2,1:2);
validateattributes(rotation,{'numeric'},{'real','finite','size',[2 2]});
assert(norm(rotation*rotation'-eye(2),'fro')<1e-10 && det(rotation)>0, ...
    'FlightAnalysis:RunwayTransform','Expected a horizontal rotation into scene axes.');
layout = challenge2027Layout;
sceneStart = initial.Unreal.RunwayStart_m(:);
bounds = layout.Runway.BoundsXY_m;
centerOffset = rotation' * [0;mean(bounds(2,:))-sceneStart(2)];
origin = initial.Xe(1:2).';
origin = origin(:) + centerOffset;
runway.OriginNorth_m = origin(1);
runway.OriginEast_m = origin(2);
runway.Heading_deg = atan2d(rotation(1,2),rotation(1,1));
runway.StartAlong_m = bounds(1,1)-sceneStart(1);
runway.Length_m = diff(bounds(1,:));
runway.HalfWidth_m = diff(bounds(2,:))/2;
    runway.Source = "Support/Visualization/Scene/challenge2027Layout.m and resolved run-start transform";
runway.SceneBoundsXY_m = bounds;
end
