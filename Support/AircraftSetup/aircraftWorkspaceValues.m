function [geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation] = aircraftWorkspaceValues(aircraft)
%AIRCRAFTWORKSPACEVALUES Explicit single-owner values for setup and validation.
% No workspace writes, default aircraft data, or model changes. Legacy names
% are accepted only here at the boundary and removed from returned structures.
arguments
    aircraft (1,1) struct
end
data=aircraftParameterSchema(aircraft,"structured");
geometry=data.geometry;
mass=data.mass;
initial=data.initial;
aeroData=data.aeroData;
propulsionData=data.propulsionData;
actuatorData=data.actuatorData;
simulation=struct;
if isfield(data,'simulation'), simulation=data.simulation; end
if ~isfield(simulation,'Analysis')
    % Resolve environment-dependent defaults at run start, not during setup.
    simulation.Analysis=struct('Options',struct);
end
end
