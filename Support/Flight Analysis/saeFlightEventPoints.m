function locations = saeFlightEventPoints(~, logData, ~, eventName)
%SAEFLIGHTEVENTPOINTS Flight Log Analyzer custom annotation, label type Point.
% Add this function with Annotate > Add Function. No selected signals needed.
% Optional fourth argument: "All" (default), "Liftoff", "FirstTurn",
% "Touchdown", "StopOnset", "StopConfirmation" or "TerminalStopAcceptance".
% Only non-provisional events
% from this imported log are returned. No current workspace data are read.
arguments
    ~
    logData (1,1) struct
    ~
    eventName (1,1) string = "All"
end
if ~isfield(logData,'FlightLogSchemaVersion') || logData.FlightLogSchemaVersion ~= 1
    error('FlightLog:InvalidLog','Import data prepared by prepareFlightLog.');
end
events = logData.Events;
if eventName=="FirstTurn" && any(events.EventLabels=="Turn1Start"), eventName="Turn1Start"; end
known=["All","Liftoff","FirstTurn","Touchdown","StopOnset","StopConfirmation", ...
    "TerminalStopAcceptance","RollStart","ClimbComplete","Return"];
if ~any(eventName==known) && isempty(regexp(eventName,'^Turn[1-9][0-9]*(Start|End)$','once'))
    error('FlightLog:UnknownEvent','Use All or an event name from logData.Events.EventLabels.');
end
selected = events.Status == "Detected";
if string(eventName) ~= "All", selected = selected & events.EventLabels == string(eventName); end
locations = unique(events.Properties.RowTimes(selected));
end
