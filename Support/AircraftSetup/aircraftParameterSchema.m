function aircraft = aircraftParameterSchema(aircraft, format)
%AIRCRAFTPARAMETERSCHEMA Convert explicit aircraft data at a compatibility boundary.
% No workspace/model reads, defaults, loading calculations or file writes.
% Structured parameters have one mass owner. Legacy records retain their
% original representation; call this on a working copy, never rewrite a run.
arguments
    aircraft (1,1) struct
    format (1,1) string {mustBeMember(format,["structured","legacy"])} = "structured"
end
if ~isfield(aircraft,'initial'), aircraft.initial=struct; end
if ~isstruct(aircraft.initial) || ~isscalar(aircraft.initial)
    error('AircraftParameters:Initial','initial must be a scalar structure.');
end
if format=="structured"
    if isfield(aircraft.initial,'Mass')
        if ~isfield(aircraft,'mass'), aircraft.mass=struct; end
        aircraft.mass=combine(aircraft.mass,aircraft.initial.Mass,"mass");
        aircraft.initial=rmfield(aircraft.initial,'Mass');
    end
    if isfield(aircraft.initial,'Inertia')
        if ~isfield(aircraft,'mass'), aircraft.mass=struct; end
        aircraft.mass=combine(aircraft.mass,struct('Inertia',aircraft.initial.Inertia),"mass");
        aircraft.initial=rmfield(aircraft.initial,'Inertia');
    end
    if isfield(aircraft,'actuatorInitial')
        if ~isfield(aircraft.initial,'Actuators'), aircraft.initial.Actuators=struct; end
        aircraft.initial.Actuators=combine(aircraft.initial.Actuators,aircraft.actuatorInitial,"initial.Actuators");
        aircraft=rmfield(aircraft,'actuatorInitial');
    end
    for pair=["contactParams","flightProtection";"Contact","Protection"]
        if isfield(aircraft,pair(1))
            if ~isfield(aircraft,'simulation'), aircraft.simulation=struct; end
            if ~isfield(aircraft.simulation,pair(2)), aircraft.simulation.(pair(2))=struct; end
            aircraft.simulation.(pair(2))=combine(aircraft.simulation.(pair(2)),aircraft.(pair(1)),"simulation."+pair(2));
            aircraft=rmfield(aircraft,pair(1));
        end
    end
else
    if isfield(aircraft,'mass')
        values=aircraft.mass;
        if isfield(values,'Inertia')
            aircraft.initial=combine(aircraft.initial,struct('Inertia',values.Inertia),"initial");
            values=rmfield(values,'Inertia');
        end
        if ~isfield(aircraft.initial,'Mass'), aircraft.initial.Mass=struct; end
        aircraft.initial.Mass=combine(aircraft.initial.Mass,values,"initial.Mass");
        aircraft=rmfield(aircraft,'mass');
    end
    if isfield(aircraft.initial,'Actuators')
        if ~isfield(aircraft,'actuatorInitial'), aircraft.actuatorInitial=struct; end
        aircraft.actuatorInitial=combine(aircraft.actuatorInitial,aircraft.initial.Actuators,"actuatorInitial");
        aircraft.initial=rmfield(aircraft.initial,'Actuators');
    end
    if isfield(aircraft,'simulation')
        for pair=["Contact","Protection";"contactParams","flightProtection"]
            if isfield(aircraft.simulation,pair(1))
                if ~isfield(aircraft,pair(2)), aircraft.(pair(2))=struct; end
                aircraft.(pair(2))=combine(aircraft.(pair(2)),aircraft.simulation.(pair(1)),pair(2));
                aircraft.simulation=rmfield(aircraft.simulation,pair(1));
            end
        end
        if isempty(fieldnames(aircraft.simulation)), aircraft=rmfield(aircraft,'simulation'); end
    end
end
end

function target=combine(target,source,label)
if ~isstruct(target) || ~isscalar(target) || ~isstruct(source) || ~isscalar(source)
    error('AircraftParameters:Structure','%s must be a scalar structure.',label);
end
for field=string(fieldnames(source)).'
    if isfield(target,field) && ~isequaln(target.(field),source.(field))
        error('AircraftParameters:Conflict','Conflicting legacy and structured values for %s.%s.',label,field);
    end
    target.(field)=source.(field);
end
end
