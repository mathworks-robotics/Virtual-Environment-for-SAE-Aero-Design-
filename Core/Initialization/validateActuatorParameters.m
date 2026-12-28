function validateActuatorParameters(actuatorData, propulsionData)
%VALIDATEACTUATORPARAMETERS Check explicit response data without side effects.
% Dynamics belong to the model; this validates their setup-owned parameters.
arguments
    actuatorData (1,1) struct
    propulsionData (1,1) struct
end
for name = ["Aileron","Elevator","Rudder"]
    requireFields(actuatorData,name,"actuatorData");
    surface = actuatorData.(name);
    requireFields(surface,["TimeConstant_s","RiseRate_degps","FallRate_degps"],"actuatorData."+name);
    positive(surface.TimeConstant_s,name+".TimeConstant_s");
    positive(surface.RiseRate_degps,name+".RiseRate_degps");
    positive(-surface.FallRate_degps,name+".negative FallRate_degps");
end
requireFields(actuatorData,"Throttle","actuatorData");
throttle = actuatorData.Throttle;
requireFields(throttle,"TimeConstant_s","actuatorData.Throttle");
positive(throttle.TimeConstant_s,"Throttle.TimeConstant_s");
% Old snapshots may still carry this field. Accept the historical convention
% but do not require it, insert it or use it to configure the model bounds.
if isfield(throttle,'Limits_pct') && ~isequal(throttle.Limits_pct,[0 100])
    error('ActuatorParameters:ThrottleUnits', ...
        'Throttle is fixed at 0-100 percent. Legacy Limits_pct must be [0 100] or omitted.');
end
% Historical metadata is accepted but no longer controls the actuator model.
if isfield(throttle,'ImmediateZeroCommand') && ...
        (~islogical(throttle.ImmediateZeroCommand) || ~isscalar(throttle.ImmediateZeroCommand))
    error('ActuatorParameters:Cutoff','ImmediateZeroCommand must be a scalar logical.');
end
requireFields(propulsionData,"Dynamics","propulsionData");
dynamics = propulsionData.Dynamics;
requireFields(dynamics,["ThrustTimeConstant_s","FullScaleRiseTime_s","FullScaleFallTime_s","InitialThrust_N"],"propulsionData.Dynamics");
for name = ["ThrustTimeConstant_s","FullScaleRiseTime_s","FullScaleFallTime_s"]
    positive(dynamics.(name),"Dynamics."+name);
end
validateattributes(dynamics.InitialThrust_N,{'double'},{'real','finite','scalar','nonnegative'},mfilename,'InitialThrust_N');
end

function positive(value,name)
validateattributes(value,{'double'},{'real','finite','scalar','positive'},mfilename,char(name));
end

function requireFields(value,names,label)
if ~isstruct(value) || ~isscalar(value)
    error('ActuatorParameters:Structure','%s must be a scalar structure.',label);
end
missing = names(~isfield(value,names));
if ~isempty(missing)
    error('ActuatorParameters:Missing','Missing %s.%s. Run the updated aircraft setup.',label,strjoin(missing,', '));
end
end
