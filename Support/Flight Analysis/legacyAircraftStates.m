function states=legacyAircraftStates(states)
%LEGACYAIRCRAFTSTATES Decode the v2 bus for existing readers without defaults.
if ~isstruct(states), return; end
spec=flightSignalContract().Signals;
spec=spec(spec.Bus=="ACStates",:);
for k=1:height(spec)
    if ~isfield(states,spec.Name(k)), continue; end
    if isfield(states,spec.LegacyName(k)) && ...
            ~isequaln(states.(spec.Name(k)),states.(spec.LegacyName(k)))
        error('FlightAnalysis:ConflictingSignals','Conflicting %s and %s.',spec.Name(k),spec.LegacyName(k));
    end
    states.(spec.LegacyName(k))=states.(spec.Name(k));
    states=rmfield(states,spec.Name(k));
end
end
