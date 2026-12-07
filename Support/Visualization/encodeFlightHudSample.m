function packet = encodeFlightHudSample(time_s,sessionID,sequence,airspeed,euler,commands)
%ENCODEFLIGHTHUDSAMPLE Versioned v1 HUD message; no workspace or model writes.
% 1x12 double: version, session, sequence, time, valid, guarded airspeed m/s,
% heading deg, roll deg, throttle %, elevator deg, aileron deg, rudder deg.
% Pass existing pre-actuator commands, not raw stick axes or actuator outputs.
% The session ID must be a new exactly representable positive integer per run.
% This encoder does not implement or claim a live Unreal connection.
arguments
    time_s (1,1) double {mustBeReal,mustBeFinite,mustBeNonnegative}
    sessionID (1,1) double {mustBeReal,mustBeFinite,mustBeInteger,mustBePositive}
    sequence (1,1) double {mustBeReal,mustBeFinite,mustBeInteger,mustBeNonnegative}
    airspeed (1,1) double {mustBeReal}
    euler (1,3) double {mustBeReal}
    commands (1,1) struct
end
assert(sessionID<=flintmax && sequence<=flintmax,'FlightHUD:IntegerRange', ...
    'Session and sequence must be exactly representable double integers.');
names={'Throttle','Elevator','Aileron','Rudder'};
assert(all(isfield(commands,names)),'FlightHUD:MissingCommand', ...
    'Supply pre-actuator Throttle, Elevator, Aileron and Rudder commands.');
values=zeros(1,4);
for k=1:numel(names)
    validateattributes(commands.(names{k}),{'double'}, ...
        {'scalar','real'},mfilename,names{k});
    values(k)=commands.(names{k});
end
valid=all(isfinite([airspeed euler values])) && airspeed>=0 && ...
    values(1)>=0 && values(1)<=100;
payload=nan(1,7);
if valid
    payload=[airspeed mod(rad2deg(euler(3)),360) rad2deg(euler(1)) values];
end
packet=[1 sessionID sequence time_s double(valid) payload];
end
