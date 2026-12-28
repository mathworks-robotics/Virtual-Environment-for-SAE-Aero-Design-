function runs = listFlightRuns()
%LISTFLIGHTRUNS List in-memory flights available for an explicit save action.
records = flightRunSession('list');
runs = table(strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    'VariableNames',{'RunID','Environment','FlightStatus','DataStatus'});
for index = 1:numel(records)
    record = records{index};
    runs(end+1,:) = {string(record.RunID), ...
        string(record.Configuration.Environment.Name), ...
        string(record.Analysis.Status),string(record.DataStatus)}; %#ok<AGROW>
end
runs = sortrows(runs,'RunID');
end
