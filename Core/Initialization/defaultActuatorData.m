function data = defaultActuatorData
%DEFAULTACTUATORDATA Configurable actuator-response example, not SAE rule data.
% Surface values preserve the existing model (0.05 s, +/-300 deg/s).
% Throttle lag is the approved RC modeling assumption, not measured ESC data.
% No extra throttle slew limiter: propulsion already limits thrust slew.
% Throttle's 0-100 percent bounds are fixed literals in the model, not data.
surface=struct('TimeConstant_s',0.05,'RiseRate_degps',300,'FallRate_degps',-300);
data=struct('SchemaVersion',1,'Aileron',surface,'Elevator',surface,'Rudder',surface);
data.Throttle=struct('TimeConstant_s',0.05);
end
