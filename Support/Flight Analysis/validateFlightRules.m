function validation = validateFlightRules(result, flightData, options)
%VALIDATEFLIGHTRULES Validate post-simulation data against flight rules.
%
% validation = validateFlightRules(result, flightData, options) evaluates
% the measurable SAE Aero Design 2027 flight rules for the selected class.

arguments
    result (1,1) struct
    flightData table
    options (1,1) struct = defaultFlightAnalysisOptions()
end

profile = resolveCompetition(options);
validation = initializeValidation(profile);

if profile.Year ~= 2027
    validation.ValidationMessage = ...
        "Only SAE AERO DESIGN 2027 flight rules are implemented.";
    return;
end

allRules = aeroRules2027();
rules = allRules.(profile.Class);
conversion = allRules.Conversion;
classCode = extract(profile.Class, 1);
validation.Timing = timingMetadata(rules);

takeoffDetected = logical(result.Takeoff.Detected);
if takeoffDetected
    takeoffWindowPass = ...
        result.Takeoff.TimeFromLogStart_s <= rules.TakeoffWindowMax_s;
    takeoffWindowStatus = passFailStatus(takeoffWindowPass);
    takeoffWindowValue = result.Takeoff.TimeFromLogStart_s;
    takeoffWindowMessage = failureMessage( ...
        takeoffWindowPass, "Takeoff occurred after the permitted window.");
else
    takeoffWindowStatus = "Fail";
    takeoffWindowValue = NaN;
    takeoffWindowMessage = "No sustained takeoff was detected.";
end
validation = appendCheck(validation, "SAE-FLIGHT-TAKEOFF-WINDOW", ...
    "Takeoff within flight-line time window", "Gate", ...
    takeoffWindowValue, "s", ...
    sprintf('<= %g s', rules.TakeoffWindowMax_s), "<=", ...
    takeoffWindowStatus, "3.6", takeoffWindowMessage);

if ~rules.MultipleTakeoffTriesAllowed
    attemptPass = result.Takeoff.EventCount <= 1;
    validation = appendCheck(validation, ...
        "SAE-FLIGHT-TAKEOFF-ATTEMPTS", ...
        "Recorded sustained takeoff events", "Gate", ...
        result.Takeoff.EventCount, "count", "<= 1", "<=", ...
        passFailStatus(attemptPass), "3.6", failureMessage( ...
        attemptPass, "More than one sustained takeoff event was recorded."));
end

if isfinite(rules.TakeoffDistanceMax_ft)
    takeoffDistanceLimit = ...
        rules.TakeoffDistanceMax_ft * conversion.FtToM;
    if takeoffDetected
        takeoffDistancePass = ...
            result.Takeoff.GroundRoll_m <= takeoffDistanceLimit;
        takeoffDistanceStatus = passFailStatus(takeoffDistancePass);
        takeoffDistanceMessage = failureMessage(takeoffDistancePass, ...
            "Takeoff ground roll exceeds the class limit.");
    else
        takeoffDistanceStatus = "Fail";
        takeoffDistanceMessage = "No sustained takeoff was detected.";
    end
    validation = appendCheck(validation, ...
        "SAE-" + classCode + "-FLIGHT-TAKEOFF-DISTANCE", ...
        "Takeoff distance", "Indirect", result.Takeoff.GroundRoll_m, ...
        "m", dualUnitLimit("<=", takeoffDistanceLimit, "m", ...
        rules.TakeoffDistanceMax_ft, "ft"), "<=", ...
        takeoffDistanceStatus, "3.8", takeoffDistanceMessage);
end

firstTurnLimit = rules.FirstTurnDistanceMin_ft * conversion.FtToM;
if result.FirstTurn.Detected
    firstTurnPass = ...
        result.FirstTurn.DistanceFromStart_m >= firstTurnLimit;
    firstTurnStatus = passFailStatus(firstTurnPass);
    firstTurnMessage = failureMessage(firstTurnPass, ...
        "The first sustained turn began before the class distance.");
else
    firstTurnStatus = "NotEvaluated";
    firstTurnMessage = ...
        "No sustained first turn was detected in the recorded flight.";
end
validation = appendCheck(validation, "SAE-" + classCode + ...
    "-FLIGHT-FIRST-TURN", "Distance before first turn", "Gate", ...
    result.FirstTurn.DistanceFromStart_m, "m", ...
    dualUnitLimit(">=", firstTurnLimit, "m", ...
    rules.FirstTurnDistanceMin_ft, "ft"), ">=", ...
    firstTurnStatus, "3.8", firstTurnMessage);

if isfinite(rules.LandingZoneMax_ft)
    landingLimit = rules.LandingZoneMax_ft * conversion.FtToM;
    [landingStatus, landingMessage] = landingZoneStatus( ...
        result, options, landingLimit);
    landingValue = sprintf('touchdown %.4g, stop %.4g', ...
        result.Landing.TouchdownAlongRunway_m, ...
        result.Landing.StopAlongRunway_m);
    validation = appendCheck(validation, "SAE-" + classCode + ...
        "-FLIGHT-LANDING-ZONE", ...
        "Touchdown and stop inside landing zone", "Gate", ...
        landingValue, "m along runway", ...
        dualUnitLimit("0 to", landingLimit, "m", ...
        rules.LandingZoneMax_ft, "ft"), "rangeInclusive", ...
        landingStatus, "3.9", landingMessage);
end

if rules.CircuitsMin > 0
    circuitsPass = result.Laps.Total >= rules.CircuitsMin;
    validation = appendCheck(validation, "SAE-" + classCode + ...
        "-FLIGHT-CIRCUITS", "Completed 360-degree circuits", "Gate", ...
        result.Laps.Total, "count", sprintf('>= %g', rules.CircuitsMin), ...
        ">=", passFailStatus(circuitsPass), "3.5", failureMessage( ...
        circuitsPass, "Too few complete circuits were recorded."));
end

[missionStatus, missionMessage, missionOperator] = missionTimeStatus( ...
    result, rules.MissionTimeMax_s, options);
validation = appendCheck(validation, "SAE-" + classCode + ...
    "-FLIGHT-MISSION-TIME", "Mission time", "Gate", ...
    result.MissionTime_s, "s", ...
    sprintf('%s %g s', missionOperator, rules.MissionTimeMax_s), missionOperator, missionStatus, ...
    missionTimeReference(profile.Class), missionMessage);

if profile.Class == "Advanced"
    validation = addAdvancedThrustLineCheck( ...
        validation, result, flightData, rules);
end

validation.Assumptions = [ ...
    "The flight log starts when the team is called to the flight line.", ...
    "First-turn distance is measured from the initial logged position " + ...
    "at the configured sustained heading-change threshold."];
validation = finalizeValidation(validation);
end

function profile = resolveCompetition(options)
if ~isfield(options, 'Competition') || ...
        ~isstruct(options.Competition) || ...
        ~isscalar(options.Competition)
    error('FlightAnalysis:MissingCompetition', ...
        'options.Competition must be a scalar struct.');
end

competition = options.Competition;
requiredFields = {'Name', 'Year', 'Class'};
if ~all(isfield(competition, requiredFields))
    error('FlightAnalysis:MissingCompetitionSelection', ...
        'Competition Name, Year, and Class are required.');
end

profile.Name = upper(strtrim(string(competition.Name)));
profile.Year = double(competition.Year);
profile.Class = string(competition.Class);
if ~isscalar(profile.Name) || ...
        ~isequal(profile.Name, "SAE AERO DESIGN")
    error('FlightAnalysis:InvalidCompetition', ...
        'This project supports SAE AERO DESIGN only.');
end

allowedClasses = ["Regular", "Advanced", "Micro"];
classIndex = find(strcmpi(strtrim(profile.Class), allowedClasses), 1);
if isempty(classIndex)
    error('FlightAnalysis:InvalidCompetitionClass', ...
        'SAE Aero Design Class must be Regular, Advanced, or Micro.');
end
if ~isscalar(profile.Year) || ~isfinite(profile.Year)
    error('FlightAnalysis:InvalidCompetitionYear', ...
        'SAE Aero Design Year must be a finite scalar.');
end
profile.Class = allowedClasses(classIndex);
end

function validation = initializeValidation(profile)
validation.Competition = profile.Name;
validation.CompetitionClass = profile.Class;
validation.RuleVersion = "";
if profile.Name == "SAE AERO DESIGN" && isfinite(profile.Year)
    validation.RuleVersion = string(profile.Year) + ".0";
end
validation.RuleChecks = emptyRuleCheckTable();
validation.PassedChecks = emptyRuleCheckTable();
validation.FailedChecks = emptyRuleCheckTable();
validation.NotEvaluatedChecks = emptyRuleCheckTable();
validation.Assumptions = strings(0, 1);
validation.ValidationMessage = "";
validation.Timing = emptyTimingMetadata;
validation.AutomatedPassed = false;
validation.Complete = false;
validation.OverallStatus = "NotEvaluated";
validation.passed = false;
end

function timing = emptyTimingMetadata()
timing.Available = false;
timing.TakeoffWindowMax_s = NaN;
timing.MissionTimeMax_s = NaN;
timing.MissionTimeBound = "";
timing.MissionTimeIsProjectDefault = false;
end

function timing = timingMetadata(rules)
timing.Available = true;
timing.TakeoffWindowMax_s = rules.TakeoffWindowMax_s;
timing.MissionTimeMax_s = rules.MissionTimeMax_s;
timing.MissionTimeBound = "<";
timing.MissionTimeIsProjectDefault = ...
    rules.MissionTimeIsProjectDefault;
end

function [status, message] = landingZoneStatus(result, options, limit)
if ~logical(options.Runway.Enabled)
    status = "NotEvaluated";
    message = "Runway geometry is disabled.";
    return;
end
if ~result.Landing.TouchdownDetected || ~result.Landing.StopDetected
    status = "Fail";
    message = "A complete touchdown and final stop were not detected.";
    return;
end

alongTrack = [ ...
    result.Landing.TouchdownAlongRunway_m, ...
    result.Landing.StopAlongRunway_m];
crossTrack = abs([ ...
    result.Landing.TouchdownCrossRunway_m, ...
    result.Landing.StopCrossRunway_m]);
passed = all(alongTrack >= 0 & alongTrack <= limit) && ...
    all(crossTrack <= options.Runway.HalfWidth_m);
status = passFailStatus(passed);
message = failureMessage(passed, ...
    "Touchdown or final stop is outside the class landing zone.");
end

function [status, message, operator] = missionTimeStatus(result, limit, options)
operator = "<";
passed = result.MissionTime_s < limit;
if isfield(options,'TerminalStop') && options.TerminalStop.Enabled && ...
        limit == options.TerminalStop.MissionDuration_s
    % The current challenge explicitly accepts a stop at the deadline.
    % Legacy snapshots without this policy retain their strict comparator.
    operator = "<=";
    passed = result.MissionTime_s <= limit;
end
if result.MissionComplete
    status = passFailStatus(passed);
    message = failureMessage(passed, ...
        "Mission completion time does not satisfy the time limit.");
elseif passed
    status = "NotEvaluated";
    message = "The mission did not reach a detected final stop.";
else
    status = "Fail";
    message = "The incomplete mission did not satisfy the time limit.";
end
end

function validation = addAdvancedThrustLineCheck( ...
        validation, result, flightData, rules)
variableName = "ThrustLineAngle_deg";
if ~ismember(variableName, string(flightData.Properties.VariableNames))
    validation = appendCheck(validation, ...
        "SAE-A-FLIGHT-THRUST-LINE", ...
        "Thrust-line angle during takeoff and landing", "Gate", NaN, ...
        "rad", dualUnitLimit("<=", ...
        rules.ThrustLineAngleMax_deg * pi / 180, "rad", ...
        rules.ThrustLineAngleMax_deg, "deg"), ...
        "<=", "NotEvaluated", ...
        "8.5/8.6", ...
        "Post-simulation data does not contain ThrustLineAngle_deg.");
    return;
end

time = flightData.Time_s;
angle = double(flightData.(variableName));
groundPhase = false(size(time));
if result.Takeoff.Detected
    groundPhase = groundPhase | time <= result.Takeoff.Time_s;
end
if result.Landing.TouchdownDetected
    landingEnd = time(end);
    if result.Landing.StopDetected
        landingEnd = result.Landing.StopTime_s;
    end
    groundPhase = groundPhase | ...
        (time >= result.Landing.TouchdownTime_s & time <= landingEnd);
end
available = any(groundPhase) && all(isfinite(angle(groundPhase)));
if available
    maximumAngleDeg = max(abs(angle(groundPhase)));
    maximumAngle = deg2rad(maximumAngleDeg);
    passed = maximumAngleDeg <= rules.ThrustLineAngleMax_deg;
    status = passFailStatus(passed);
    message = failureMessage(passed, ...
        "The absolute thrust-line angle exceeds the class limit.");
else
    maximumAngle = NaN;
    status = "NotEvaluated";
    message = ...
        "No finite thrust-line samples cover takeoff or landing.";
end
validation = appendCheck(validation, "SAE-A-FLIGHT-THRUST-LINE", ...
    "Thrust-line angle during takeoff and landing", "Gate", ...
    maximumAngle, "rad", dualUnitLimit("<=", ...
    rules.ThrustLineAngleMax_deg * pi / 180, "rad", ...
    rules.ThrustLineAngleMax_deg, "deg"), ...
    "<=", status, "8.5/8.6", message);
end

function validation = appendCheck( ...
        validation, id, name, type, value, unit, limit, bound, ...
        status, ruleReference, message)
row = table(string(id), string(name), "Flight", string(type), ...
    formatValue(value), string(unit), string(limit), string(bound), ...
    string(status), string(ruleReference), string(message), ...
    'VariableNames', validation.RuleChecks.Properties.VariableNames);
validation.RuleChecks = [validation.RuleChecks; row];
end

function validation = finalizeValidation(validation)
status = validation.RuleChecks.Status;
failed = status == "Fail";
notEvaluated = status == "NotEvaluated";
validation.PassedChecks = validation.RuleChecks(status == "Pass", :);
validation.FailedChecks = validation.RuleChecks(failed, :);
validation.NotEvaluatedChecks = validation.RuleChecks(notEvaluated, :);
validation.AutomatedPassed = ~any(failed);
validation.Complete = ~any(notEvaluated);
if any(failed)
    validation.OverallStatus = "Fail";
elseif any(notEvaluated)
    validation.OverallStatus = "Incomplete";
else
    validation.OverallStatus = "Pass";
end
validation.passed = validation.OverallStatus == "Pass";
end

function status = passFailStatus(passed)
if passed
    status = "Pass";
else
    status = "Fail";
end
end

function message = failureMessage(passed, failureText)
if passed
    message = "";
else
    message = string(failureText);
end
end

function reference = missionTimeReference(competitionClass)
if competitionClass == "Advanced"
    reference = "8.4/8.11";
else
    reference = "Project default";
end
end

function text = dualUnitLimit( ...
        bound, siValue, siUnit, englishValue, englishUnit)
text = sprintf('%s %.6g %s (%g %s)', bound, siValue, siUnit, ...
    englishValue, englishUnit);
end

function checks = emptyRuleCheckTable()
checks = table(strings(0, 1), strings(0, 1), strings(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
    'VariableNames', {'RuleID', 'Check', 'Scope', 'Type', 'Value', ...
    'Unit', 'Limit', 'BoundType', 'Status', 'RuleReference', 'Message'});
end

function text = formatValue(value)
if isstring(value) || ischar(value)
    text = string(value);
elseif islogical(value)
    text = string(value);
elseif isnumeric(value)
    text = string(mat2str(value, 6));
else
    text = string(value);
end
end
