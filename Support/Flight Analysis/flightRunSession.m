function value = flightRunSession(action, key, item)
%FLIGHTRUNSESSION In-memory run registry. Never creates files or folders.
arguments
    action {mustBeTextScalar}
    key {mustBeTextScalar} = ""
    item = []
end
persistent pending records latest latestAttempt initialized
if isempty(initialized)
    pending = containers.Map('KeyType','char','ValueType','any');
    records = containers.Map('KeyType','char','ValueType','any');
    latest = "";
    latestAttempt = "";
    initialized = true;
end
key = char(key);
value = [];
switch string(action)
    case "begin"
        pending(key) = item;
        latest = ""; % Never offer an older flight as the latest new attempt.
        latestAttempt = "";
        if isfield(item,'RunID'), latestAttempt=string(item.RunID); end
    case "pending"
        if isKey(pending,key), value = pending(key); end
    case "take"
        % Detach once: a delayed callback must not remove a newer pending run.
        if isKey(pending,key)
            value=pending(key);
            remove(pending,key);
        end
    case "retain"
        % First finalization wins. Do not replace newer attempts as latest.
        value=struct('Added',false,'Latest',false);
        if ~isKey(records,char(item.RunID))
            records(char(item.RunID))=item;
            value.Added=true;
            value.Latest=latestAttempt==string(item.RunID);
            if value.Latest, latest=string(item.RunID); end
        end
    case "finish"
        records(char(item.RunID)) = item;
        latest = string(item.RunID);
        latestAttempt = latest;
        if isKey(pending,key), remove(pending,key); end
    case "abandon"
        if isKey(pending,key), remove(pending,key); end
        latest = "";
        latestAttempt = "";
    case "get"
        if isempty(key), key = char(latest); end
        if isempty(key) || ~isKey(records,key)
            error('FlightRecord:RunUnavailable', ...
                'No selected flight is available. Run a simulation, then use listFlightRuns.');
        end
        value = records(key);
    case "list"
        value = values(records);
    case "remove"
        if isKey(records,key), remove(records,key); end
        if latest == string(key), latest = ""; end
    otherwise
        error('FlightRecord:InvalidSessionAction','Unknown run-registry action.');
end
end
