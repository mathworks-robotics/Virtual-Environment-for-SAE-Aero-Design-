function signals = postFlightPlotSignals(source)
%POSTFLIGHTPLOTSIGNALS Preserve original logged channels for viewing only.
signals = struct('Name',{},'Time_s',{},'Data',{},'Units',{});
if isa(source,'Simulink.SimulationOutput')
    available = string(who(source));
    for name = ["ACStates","FlightParameters","PilotCommands"]
        if any(available == name)
            signals = [signals, collect(source.get(name),name)]; %#ok<AGROW>
        end
    end
elseif isstruct(source) && isscalar(source)
    if (isfield(source,'Xe') && isfield(source,'Ve')) || ...
            all(isfield(source,{'PositionNEAltitude_m','VelocityNED_mps'}))
        signals = collect(source,"ACStates");
    else
        for name = ["ACStates","FlightParameters","PilotCommands"]
            if isfield(source,name)
                signals = [signals, collect(source.(name),name)]; %#ok<AGROW>
            end
        end
    end
end
end

function signals = collect(source,name)
signals = struct('Name',{},'Time_s',{},'Data',{},'Units',{});
if isa(source,'timeseries') && isnumeric(source.Data)
    % Retain native sample timing; malformed optional channels are reported
    % by the viewer, not silently repaired, interpolated or extrapolated.
    units = source.DataInfo.Units;
    if isa(units,'Simulink.SimulationData.Unit'), units = units.Name; end
    if isempty(units), units = ""; end
    time = source.Time;
    if ~strcmpi(source.TimeInfo.Units,'seconds')
        units = "Unsupported time unit: " + string(source.TimeInfo.Units);
    end
    signals = struct('Name',name,'Time_s',time,'Data',source.Data, ...
        'Units',string(units));
elseif isstruct(source) && isscalar(source)
    for child = string(fieldnames(source))'
        signals = [signals, collect(source.(child),name+"."+child)]; %#ok<AGROW>
    end
end
end
