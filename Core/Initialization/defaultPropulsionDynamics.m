function data = defaultPropulsionDynamics
%DEFAULTPROPULSIONDYNAMICS Preserve the existing thrust response parameters.
% Two distinct operations used 0.2 s in the original blocks. They are not
% inferred from throttle-actuator response, battery capacity or flight rules.
data=struct('ThrustTimeConstant_s',0.2,'FullScaleRiseTime_s',0.2, ...
    'FullScaleFallTime_s',0.2,'InitialThrust_N',0);
end
