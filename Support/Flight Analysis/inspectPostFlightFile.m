function candidates = inspectPostFlightFile(file)
%INSPECTPOSTFLIGHTFILE List supported variables without loading their values.
% Only import trusted local MAT/CSV files. MAT loading can instantiate objects.
arguments
    file {mustBeTextScalar}
end
file = postFlightSourceFile(file);
if ~isfile(file)
    error('PostFlight:FileNotFound','Flight data file does not exist: %s',file);
end
[~,~,extension] = fileparts(file);
if strcmpi(extension,'.csv')
    candidates = table("flightData","table",'VariableNames',{'Variable','Type'});
elseif strcmpi(extension,'.mat')
    info = whos('-file',file);
    names = string({info.name})';
    types = string({info.class})';
    known = ["flightRecord","postFlightResults","simulationOutput","out", ...
        "ACStates","flightData"];
    supported = ismember(names,known) & ismember(types, ...
        ["struct","table","Simulink.SimulationOutput"]);
    candidates = table(names(supported),types(supported), ...
        'VariableNames',{'Variable','Type'});
    if isempty(candidates)
        error('PostFlight:NoTelemetry', ...
            'No supported flightRecord, simulationOutput, out, ACStates or flightData variable was found. Commands alone are not flight telemetry.');
    end
else
    error('PostFlight:FileType','Select a trusted MAT file or flight telemetry CSV.');
end
end
