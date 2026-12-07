function lines = flightEnvironmentSummary(configuration)
%FLIGHTENVIRONMENTSUMMARY Format recorded reference wind, not measured history.
% Uses only the supplied run-start configuration. Missing or invalid fields
% remain unavailable; no current workspace or preset defaults are substituted.
environment = struct;
if isstruct(configuration) && isscalar(configuration) && ...
        isfield(configuration,'Environment') && ...
        isstruct(configuration.Environment) && isscalar(configuration.Environment)
    environment = configuration.Environment;
end
name = "unavailable";
if isfield(environment,'Name') && ...
        (ischar(environment.Name) || isstring(environment.Name))
    candidate = string(environment.Name);
    if isscalar(candidate) && ~ismissing(candidate) && strlength(strtrim(candidate))>0
        name = regexprep(candidate,'[\r\n]+',' ');
    end
end
speed = NaN; direction = NaN;
if isfield(environment,'WindShear') && isstruct(environment.WindShear) && ...
        isscalar(environment.WindShear)
    speed = numericField(environment.WindShear,'Speed_6m_mps');
    direction = numericField(environment.WindShear,'Direction_deg');
end
speedText = "unavailable";
directionText = "unavailable";
if isfinite(speed) && speed>=0
    speedText = compose('%.1f m/s',speed);
end
if isfinite(direction)
    directionText = compose('%.1f deg',mod(round(direction,1),360));
end
if speed==0
    directionText = "not applicable (calm reference wind)";
end
lines = ["Environment: "+name; ...
    "Configured reference wind at 6 m: "+speedText+" | FROM "+directionText; ...
    "FROM = clockwise from North; reference settings, not measured wind history."];
end

function value = numericField(data,name)
value = NaN;
if isfield(data,name) && isnumeric(data.(name)) && isreal(data.(name)) && ...
        isscalar(data.(name)) && isfinite(data.(name))
    value = double(data.(name));
end
end
