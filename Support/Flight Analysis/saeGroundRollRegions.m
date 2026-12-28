function locations = saeGroundRollRegions(~, logData, ~, phase)
%SAEGROUNDROLLREGIONS Flight Log Analyzer custom annotation, label type ROI.
% Optional fourth argument: "Both" (default), "Takeoff" or "Landing".
% Takeoff starts at log start (assumed roll origin), not measured brake release.
% Landing ends at stop onset. Distances are in logData.GroundRoll.Distance_m.
% Provisional regions are omitted. This does not assess SAE compliance.
arguments
    ~
    logData (1,1) struct
    ~
    phase {mustBeMember(phase,["Both","Takeoff","Landing"])} = "Both"
end
if ~isfield(logData,'FlightLogSchemaVersion') || logData.FlightLogSchemaVersion ~= 1
    error('FlightLog:InvalidLog','Import data prepared by prepareFlightLog.');
end
regions = logData.GroundRoll;
selected = regions.Status == "Detected";
if string(phase) ~= "Both", selected = selected & regions.EventLabels == string(phase); end
locations = [regions.Properties.RowTimes(selected),regions.EventEnds(selected)];
end
