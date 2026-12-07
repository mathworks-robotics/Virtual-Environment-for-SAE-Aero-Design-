function [aircraft, profile] = resolveAircraftLoading(baseAircraft, payloadMass, profile)
%RESOLVEAIRCRAFTLOADING Resolve one physical loading, independently of rules.
% The baseline is the saved SETUP loading, not necessarily an empty aircraft.
% Use setup is an explicit declaration that payload placement also matches.
arguments
    baseAircraft (1,1) struct
    payloadMass (1,1) {mustBeNumeric,mustBeReal,mustBeFinite,mustBeNonnegative}
    profile (1,1) struct
end
if isfield(baseAircraft.initial,'MassPropertiesReference') && ...
        string(baseAircraft.initial.MassPropertiesReference)=="Unconfirmed"
    error('MissionLoading:UnconfirmedReference','Confirm the setup CG and inertia describe its declared payload loading, save and rerun setup.');
end
checkAircraftLoading(baseAircraft);
if ~isfield(profile,'Mode')
    error('MissionLoading:MissingProperties','Select Use setup (same loading) or Team supplied.');
end
aircraft = baseAircraft;
switch string(profile.Mode)
    case "Use setup (same loading)"
        if abs(payloadMass-baseAircraft.initial.Mass.Payload)>1e-6
            error('MissionLoading:SetupPayloadMismatch', ...
                'Selected payload is %.6g kg, but setup carries %.6g kg. Select Team supplied and enter this flight''s CG and inertia.', ...
                payloadMass,baseAircraft.initial.Mass.Payload);
        end
    case "Unloaded" % Compatibility with previously saved, confirmed baselines.
        if payloadMass~=0
            error('MissionLoading:LoadedPropertiesRequired','A nonzero payload cannot use unloaded mass properties.');
        end
        if baseAircraft.initial.Mass.Payload~=0 || ...
                ~isfield(baseAircraft.initial,'MassPropertiesReference') || ...
                string(baseAircraft.initial.MassPropertiesReference)~="Unloaded"
            error('MissionLoading:LoadedBase','Unloaded mode requires a confirmed zero-payload setup; otherwise supply the unloaded CG and inertia.');
        end
    case "Team supplied"
        if ~all(isfield(profile,{'CGBody_m','Inertia_kgm2'}))
            error('MissionLoading:MissingProperties','Provide this flight''s complete-aircraft CG and inertia.');
        end
        cg = profile.CGBody_m;
        if ~isnumeric(cg) || ~isreal(cg) || numel(cg)~=3 || any(~isfinite(cg),'all')
            error('MissionLoading:MissingProperties','Enter the loaded CG [X,Y,Z] in metres using the setup datum/axes.');
        end
        cg = reshape(double(cg),1,3);
        aircraft.geometry.CGBody = struct('X',cg(1),'Y',cg(2),'Z',cg(3));
        aircraft.geometry.CG_percentMAC = baseAircraft.geometry.CG_percentMAC + ...
            100*(cg(1)-baseAircraft.geometry.CGBody.X)/baseAircraft.geometry.MAC;
        aircraft.initial.Inertia = profile.Inertia_kgm2;
    otherwise
        error('MissionLoading:MissingProperties', ...
            'Confirm Use setup (same loading), including payload placement, or select Team supplied for changed loading.');
end
% Replace the baseline payload; never add the new payload to its gross mass.
aircraft.initial.Mass.Payload = payloadMass;
aircraft.initial.Mass.GrossTO = baseAircraft.initial.Mass.Empty+payloadMass;
for axis = ["X","Y","Z"]
    aircraft.geometry.("PropArm"+axis) = aircraft.geometry.Prop.(axis)-aircraft.geometry.CGBody.(axis);
end
checkAircraftLoading(aircraft);
g = aircraft.geometry;
profile = struct('SchemaVersion',1,'Mode',string(profile.Mode), ...
    'PayloadMass_kg',payloadMass,'CGBody_m',[g.CGBody.X,g.CGBody.Y,g.CGBody.Z], ...
    'CG_percentMAC',g.CG_percentMAC,'Inertia_kgm2',aircraft.initial.Inertia);
end
