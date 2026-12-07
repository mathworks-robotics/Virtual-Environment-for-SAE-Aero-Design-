function report = formatFlightReport(review)
%FORMATFLIGHTREPORT Render the flight measurement report using recorded values.
% Pure presentation: no reanalysis, state changes, saves or eligibility changes.
analysis = review.Analysis;
if ~isfield(analysis,'Mission')
    report = review.Report; % Preserve the established legacy/error presentation.
    return
end
mission = analysis.Mission;
checks = review.Checks;
order = ["TAKEOFF","TURN1-RADIUS","TURN1-HEADING","TURN2-RADIUS", ...
    "TURN2-HEADING","TURN-DIRECTION","TURN-SIDES","CIRCUIT-MIN-ALT", ...
    "CIRCUIT-MAX-ALT","RETURN","LANDING-RUNWAY","LANDING-HEIGHT", ...
    "LANDING-LATERAL-CLEARANCE","LANDING-END-CLEARANCE","LANDING-DISTANCE","MISSION-TIME"];
[known,indices] = ismember(order,checks.ID);
indices = [indices(known),find(~ismember(checks.ID,order))'];
checks = checks(indices,:);
missing = review.MissingInputs.Input;
missingText = "none";
if ~isempty(missing), missingText = strjoin(missing,"; "); end
measurementStatus = string(mission.Status);
recordingEligible = mission.RecordingEligible;
if any(startsWith(missing,"Ground elevation"))
    measurementStatus = "Incomplete";
    recordingEligible = false;
end
lines = ["FLIGHT REPORT | Rules "+mission.Rules.Version+" / "+mission.Rules.Class+ ...
    " | "+string(review.Configuration.Environment.Name); ...
    "Run    "+review.Source.RunID;"Rules  "+mission.Rules.Source;string(repmat('=',1,110)); ...
    "RESULT   Design validation "+upper(string(review.Configuration.DesignValidation.OverallStatus))+ ...
    " | Flight "+lower(string(analysis.Status))+" | Measurements "+upper(measurementStatus)+ ...
    " | Recording eligible: "+yesNo(recordingEligible); ...
    compose("SCORE    %g / %g (not a private evaluation)",mission.MeasuredPoints,mission.MaximumPoints)];
stageText = mission.Stages.Stage+" "+mission.Stages.Points+"/"+mission.Stages.Maximum;
lines(end+1,1) = "         "+strjoin(stageText," | ");
lines = [lines;flightEnvironmentSummary(review.Configuration)];
lines = [lines;"";takeoffMeasurementText(analysis)];
if isfield(mission,'Recording')
    lines(end+1,1)=compose("TIME     Recorded %.2f s | Maximum %.2f s | Ended early: %s", ...
        mission.Recording.Elapsed_s,mission.Recording.MaximumDuration_s,yesNo(mission.Recording.EndedEarly));
    lines(end+1,1)="POLICY   Early/incomplete flights may earn partial points; eligibility is not mission success.";
    lines(end+1,1)="         Rule amendment: "+mission.Rules.AmendmentSource;
end
lines(end+1,1) = compose("CHECKS   %d pass | %d fail | %d not evaluated | Missing inputs: %s", ...
    nnz(checks.Status=="Pass"),nnz(checks.Status=="Fail"),nnz(checks.Status=="NotEvaluated"),missingText);
failed = checks.ID(checks.Status=="Fail");
if ~isempty(failed), lines(end+1,1) = "         Failed: "+strjoin(failed,", "); end
rows = strings(height(checks),6);
for k = 1:height(checks)
    row = checks(k,:);
    unit = row.Unit;
    if unit=="m", unit="m / ft"; elseif unit=="logical", unit="-"; end
    rows(k,:) = [row.ID,statusText(row.Status),numeric(row.Value,row.Unit), ...
        row.Operator+" "+numeric(row.Limit,row.Unit),numeric(row.Margin,row.Unit),unit];
end
lines = [lines;"";"CHECKS (flight order)"; ...
    textTable(["ID","Res","Measured","Limit","Margin","Unit"],rows)];
turns = mission.Turns;
rows = strings(height(turns),6);
for k = 1:height(turns)
    row = turns(k,:);
    role = "additional"; if k<=2, role="primary"; end
    rows(k,:) = [k+" "+role,compose("%.2f-%.2f",row.StartTime_s,row.EndTime_s), ...
        numeric(row.HeadingChange_deg,"deg"),numeric(row.HeadingError_deg,"deg"), ...
        numeric(row.RadialDistance_m,""),statusText(row.DistanceStatus)+"/"+statusText(row.HeadingStatus)];
end
lines = [lines;"";compose("TURNS (all detected; heading tol +/-%.2f deg)",mission.Rules.Circuit.HeadingTolerance_deg); ...
    textTable(["Turn","Window (s)","Hdg chg (deg)","Hdg err (deg)","Radius (m)","Dist/Hdg"],rows)];
pair = mission.TurnGeometry;
lines = [lines;"Geometry (diagnostic only, no tolerance set):"; ...
    "  Opposition "+numeric(pair.AngularOpposition_deg,"")+" deg (ref 180) | Radius diff "+numeric(pair.RadialDifference_m,"m")+" m / ft"; ...
    "  Separation "+numeric(pair.Separation_m,"m")+" m / ft (ref "+numeric(pair.ReferenceSeparation_m,"m")+" m / ft)"];
rows = strings(height(analysis.Phases),5);
for k=1:height(analysis.Phases)
    row = analysis.Phases(k,:);
    rows(k,:) = [row.Phase,numeric(row.StartTime_s,"")+"-"+numeric(row.EndTime_s,""), ...
        numeric(row.Duration_s,""),numeric(row.MeanGroundSpeed_mps,""), ...
        numeric(row.MinAltitudeAGL_m,"")+"-"+numeric(row.MaxAltitudeAGL_m,"")];
end
lines = [lines;"";"FLIGHT PHASES";textTable( ...
    ["Phase","Window (s)","Dur (s)","Mean GS (m/s)","AGL min-max (m)"],rows)];
landing = analysis.Landing;
d = landing.Diagnostics;
a = landing.StopAcceptance;
lines = [lines;"";"LANDING  Touchdown "+numeric(d.TouchdownSpeed_mps,"")+ ...
    " m/s | Max cross-track "+compose("%.3f",d.MaximumCrossTrack_m)+ ...
    " m | Runway left at stop "+numeric(landing.RunwayStopMargin_m,"")+" m"; ...
    "         "+a.Reason+": onset "+numeric(landing.StopTime_s,"")+ ...
    " s, accepted "+numeric(a.Time_s,"")+" s, dwell "+numeric(a.ObservedDwell_s,"")+" s"; ...
    "         "+d.ContactSource;""; ...
    "NOTES    Times from recorded model start; takeoff roll starts at sustained accel from rest."; ...
    "         Visualization offsets are not contact evidence."; ...
    "         Recording eligibility is not design approval or submission certification."; ...
    "         Termination: "+string(review.Termination.Status); ...
    "         "+review.Notes(:)];
original = review.OriginalRecord;
if isfield(original,'HumanFlown') && ~original.HumanFlown
    lines(end+1,1) = "         Recorded-command replay, not live-pilot submission evidence.";
end
if ~isempty(missing)
    lines = [lines;"";"MISSING INPUTS";review.MissingInputs.Input+" - "+review.MissingInputs.NeededFor];
end
lines = [lines;"";"CHECK BASIS";textTable(["ID","Basis"],[checks.ID,checks.Evidence])];
lines(ismissing(lines)) = "Unavailable";
report = strjoin(lines,newline);
end

function lines = textTable(headers,rows)
widths = strlength(headers);
if ~isempty(rows), widths=max(widths,max(strlength(rows),[],1)); end
lines = strings(size(rows,1)+2,1);
lines(1) = strjoin(pad(headers,widths),"  ");
lines(2) = string(repmat('-',1,sum(widths)+2*(numel(widths)-1)));
for k=1:size(rows,1), lines(k+2)=strjoin(pad(rows(k,:),widths),"  "); end
if isempty(rows), lines(end+1)="Not detected / not available."; end
end

function text = numeric(value,unit)
if isnan(value), text="-"; return; end
if unit=="logical"
    text=lower(string(logical(value)));
elseif unit=="m"
    text=compose("%.2f / %.1f",value,value/0.3048);
else
    text=compose("%.2f",value);
end
end
function text = statusText(value)
text=lower(string(value));
if value=="Fail", text="FAIL"; elseif value=="NotEvaluated", text="n/e"; end
end
function text = yesNo(value)
text="no"; if value, text="yes"; end
end
