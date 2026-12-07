function aircraft = missionAircraftInputs(aircraft)
%MISSIONAIRCRAFTINPUTS Read model-owned controls/contact inputs for a snapshot.
% Explicit setup values take precedence; otherwise read the current project
% model without changing/saving it. These inputs remain in the flight hash.
arguments
    aircraft (1,1) struct
end
root = submissionProjectRoot;
% Recognize explicit canonical values before looking for legacy aliases.
% Conversion checks conflicting aliases instead of silently picking one.
structuredInput=isfield(aircraft,'mass') || ...
    (isfield(aircraft,'initial') && isfield(aircraft.initial,'Actuators')) || ...
    (isfield(aircraft,'simulation') && any(isfield(aircraft.simulation,{'Contact','Protection'})));
aircraft=aircraftParameterSchema(aircraft,"legacy");
model = 'FlightSimualtion';
names = ["actuatorInitial","contactParams","flightProtection"];
resolvedNames = ["initial.Actuators","simulation.Contact","simulation.Protection"];
for index=1:numel(names)
    name=names(index);
    if isfield(aircraft,name), continue; end
    if ~bdIsLoaded(model), load_system(fullfile(root,'Simulation','FlightSimualtion.slx')); end
    if ~strcmpi(get_param(model,'FileName'),fullfile(root,'Simulation','FlightSimualtion.slx'))
        error('MissionLoading:WrongModel','Close the other FlightSimualtion copy and load the current project model.');
    end
    try
        value = slResolve(char(resolvedNames(index)),model);
    catch
        value = slResolve(char(name),model); % Original saved-model boundary.
    end
    if isa(value,'Simulink.Parameter'), value=value.Value; end
    aircraft.(name) = value;
end
if structuredInput
    aircraft=aircraftParameterSchema(aircraft,"structured");
end
end
