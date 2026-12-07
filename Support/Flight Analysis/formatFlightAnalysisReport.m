function [report, lines] = formatFlightAnalysisReport(result)
%FORMATFLIGHTANALYSISREPORT Build command-window and dialog report text.
if isfield(result,'Mission')
    lines=challengeMeasurementText(result);
    report=strjoin(lines,newline);
    return
end

lines = strings(0, 1);
lines(end + 1) = "POST-FLIGHT ANALYSIS";
lines(end + 1) = "Environment: " + result.EnvironmentName;
validation = result.FlightValidation;
lines(end + 1) = sprintf("Competition: SAE AERO DESIGN %s - %s", ...
    validation.RuleVersion, upper(validation.CompetitionClass));
lines(end + 1) = sprintf("Status: %s", result.Status);
lines(end + 1) = sprintf("Recorded duration: %.2f s", result.Duration_s);
lines(end + 1) = "";

if result.Takeoff.Detected
    lines(end + 1) = sprintf( ...
        "Takeoff ground roll: %.2f m (liftoff %.2f s)", ...
        result.Takeoff.GroundRoll_m, result.Takeoff.Time_s);
else
    lines(end + 1) = "Takeoff ground roll: not detected";
end

if result.Landing.TouchdownDetected
    lines(end + 1) = sprintf("Touchdown: %.2f s, %.2f m from start", ...
        result.Landing.TouchdownTime_s, ...
        result.Landing.TouchdownDistanceFromStart_m);
else
    lines(end + 1) = "Touchdown: not detected";
end
if result.Landing.StopDetected
    lines(end + 1) = sprintf( ...
        "Landing ground roll: %.2f m (speed < %.2f m/s at %.2f s)", ...
        result.Landing.GroundRoll_m, ...
        result.Landing.StopSpeedThreshold_mps, ...
        result.Landing.StopTime_s);
    if isfield(result.Landing,'StopAcceptance')
        acceptance = result.Landing.StopAcceptance;
        lines(end + 1) = sprintf("Stop acceptance: %s (observed dwell %.2f s)", ...
            acceptance.Reason,acceptance.ObservedDwell_s);
        if acceptance.UsedTerminalException
            lines(end + 1) = "Grounded at mission end; full one-second dwell not observed. Runway compliance is separate.";
        end
    end
else
    lines(end + 1) = sprintf( ...
        "Landing ground roll: unavailable (speed did not stay < %.2f m/s)", ...
        result.Landing.StopSpeedThreshold_mps);
end
if result.Landing.RunwayCheckEnabled
    if result.Landing.RunwayContained
        runwayState = "PASS";
    else
        runwayState = "FAIL";
    end
    lines(end + 1) = sprintf( ...
        "Runway containment: %s (touchdown %s, stop %s)", ...
        runwayState, passFail(result.Landing.TouchdownOnRunway), ...
        passFail(result.Landing.StopOnRunway));
    if result.Landing.StopDetected
        lines(end + 1) = sprintf( ...
            "Runway remaining at stop: %.2f m", ...
            result.Landing.RunwayStopMargin_m);
    end
end

lines(end + 1) = sprintf( ...
    "Completed laps: %d (%d airborne, %d landing)", ...
    result.Laps.Total, result.Laps.Airborne, result.Laps.Landing);
lines(end + 1) = sprintf("Maximum altitude AGL: %.2f m", ...
    result.MaximumAltitudeAGL_m);
lines(end + 1) = "";

if isfinite(result.Scoring.SimulatorMissionScore)
    lines(end + 1) = sprintf("Simulator mission score: %.4f", ...
        result.Scoring.SimulatorMissionScore);
    lines(end + 1) = sprintf( ...
        "  %d laps x %.4f payload ratio x %.2f environment", ...
        result.Laps.Total, result.Scoring.PayloadRatio, ...
        result.Scoring.EnvironmentMultiplier);
else
    lines(end + 1) = ...
        "Simulator mission score: unavailable (aircraft masses missing)";
end

official = result.Scoring.Official;
if official.Implemented && official.InputsAvailable
    switch official.CompetitionClass
        case "Regular"
            lines(end + 1) = sprintf( ...
                "2027 Regular per-flight score: %.0f (3*EB + 11*FB)", ...
                official.RawFlightScore);
            lines(end + 1) = sprintf( ...
                "  EB=%d, FB=%d", official.EmptyBottleCount, ...
                official.FilledBottleCount);
        case "Micro"
            lines(end + 1) = sprintf( ...
                "2027 Micro per-flight score: %.3f " + ...
                "(1.25*W_internal_lb*N)", official.RawFlightScore);
            lines(end + 1) = sprintf( ...
                "  W_internal=%.3f lb, N=%d", ...
                official.InternalPayloadWeight_lb, ...
                official.DragArticleCount);
    end
    lines(end + 1) = sprintf( ...
        "Validated per-flight score: %.3f", ...
        official.ValidatedFlightScore);
    if isfinite(official.PredictionBonusCandidate)
        lines(end + 1) = sprintf("Prediction bonus candidate: %.2f", ...
            official.PredictionBonusCandidate);
    end
    if strlength(official.Message) > 0
        lines(end + 1) = "  " + official.Message;
    end
elseif official.Implemented
    lines(end + 1) = "2027 " + official.CompetitionClass + ...
        " score: unavailable (payload inputs are incomplete)";
elseif strlength(official.Message) > 0
    lines(end + 1) = official.Message;
end

lines(end + 1) = "";
if strlength(validation.ValidationMessage) > 0
    lines(end + 1) = validation.ValidationMessage;
else
    lines(end + 1) = sprintf( ...
        "Flight-rule validation: %s (%d passed, %d failed, %d not evaluated)", ...
        validation.OverallStatus, height(validation.PassedChecks), ...
        height(validation.FailedChecks), ...
        height(validation.NotEvaluatedChecks));
    lines = appendCheckSection( ...
        lines, "PASSED FLIGHT CHECKS", validation.PassedChecks);
    lines = appendCheckSection( ...
        lines, "FAILED FLIGHT CHECKS", validation.FailedChecks);
    lines = appendCheckSection( ...
        lines, "NOT EVALUATED", validation.NotEvaluatedChecks);
end

report = strjoin(lines, newline);
end

function lines = appendCheckSection(lines, heading, checks)
lines(end + 1) = "";
lines(end + 1) = sprintf("%s (%d)", heading, height(checks));
if isempty(checks)
    lines(end + 1) = "  None.";
    return;
end

checkLines = strings(1, height(checks));
for checkIndex = 1:height(checks)
    detail = "  " + checks.Check(checkIndex);
    if strlength(checks.Value(checkIndex)) > 0
        detail = detail + ": " + checks.Value(checkIndex);
        if strlength(checks.Unit(checkIndex)) > 0
            detail = detail + " " + checks.Unit(checkIndex);
        end
    end
    if strlength(checks.Limit(checkIndex)) > 0
        detail = detail + " (" + checks.Limit(checkIndex) + ")";
    end
    if strlength(checks.Message(checkIndex)) > 0
        detail = detail + " - " + checks.Message(checkIndex);
    end
    checkLines(checkIndex) = detail;
end
lines(end + (1:numel(checkLines))) = checkLines;
end

function text = passFail(condition)
if condition
    text = "PASS";
else
    text = "FAIL";
end
end
