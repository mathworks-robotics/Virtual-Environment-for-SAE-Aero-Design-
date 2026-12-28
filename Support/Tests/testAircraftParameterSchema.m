function tests=testAircraftParameterSchema
tests=functiontests(localfunctions);
end

function testRoundTripAndSingleOwner(testCase)
old=fixture;
current=aircraftParameterSchema(old);
verifyEqual(testCase,current.mass.Empty,old.initial.Mass.Empty);
verifyEqual(testCase,current.mass.Inertia,old.initial.Inertia);
verifyFalse(testCase,isfield(current.initial,'Mass'));
verifyFalse(testCase,isfield(current.initial,'Inertia'));
verifyFalse(testCase,isfield(current,'actuatorInitial'));
verifyEqual(testCase,current.initial.Actuators,old.actuatorInitial);
verifyEqual(testCase,current.simulation.Contact,old.contactParams);
verifyEqual(testCase,current.simulation.Protection,old.flightProtection);
verifyEqual(testCase,aircraftParameterSchema(current,"legacy"),old);
verifyEqual(testCase,aircraftParameterSchema(current),current);
verifyEqual(testCase,current.geometry,old.geometry); % Opaque, untouched geometry.
end

function testConflictingAliasesRejected(testCase)
old=fixture;
old.mass=old.initial.Mass;
old.mass.Payload=9;
verifyError(testCase,@()aircraftParameterSchema(old),'AircraftParameters:Conflict');
end

function testNoInventedHistoricalParameters(testCase)
data=struct('initial',struct,'geometry',struct);
verifyEqual(testCase,aircraftParameterSchema(data),data);
verifyFalse(testCase,isfield(aircraftParameterSchema(data),'actuatorData'));
end

function testApprovedActuatorDefaults(testCase)
data=defaultActuatorData;
verifyEqual(testCase,data.Elevator.TimeConstant_s,0.05);
verifyEqual(testCase,data.Rudder.FallRate_degps,-300);
verifyEqual(testCase,data.Throttle.TimeConstant_s,0.05);
verifyFalse(testCase,isfield(data.Throttle,'Limits_pct'));
verifyFalse(testCase,isfield(data.Throttle,'ImmediateZeroCommand'));
verifyEqual(testCase,defaultPropulsionDynamics().ThrustTimeConstant_s,0.2);
end

function testFingerprintCompatibilityAndDynamics(testCase)
old=fixture;
legacyHash=configurationFingerprint(old,struct);
current=aircraftParameterSchema(old);
verifyEqual(testCase,configurationFingerprint(current,struct),legacyHash);
current.simulation.Results=struct('RunID',"presentation-only");
verifyEqual(testCase,configurationFingerprint(current,struct),legacyHash);
current.actuatorData=defaultActuatorData;
newHash=configurationFingerprint(current,struct);
verifyNotEqual(testCase,newHash,legacyHash);
current.actuatorData.Throttle.TimeConstant_s=0.1;
verifyNotEqual(testCase,configurationFingerprint(current,struct),newHash);
end

function testParameterValidation(testCase)
data=defaultActuatorData;
prop=struct('Dynamics',defaultPropulsionDynamics);
verifyWarningFree(testCase,@()validateActuatorParameters(data,prop));
data.Throttle.Limits_pct=[0 100]; % Historical snapshots remain readable.
before=data;
verifyWarningFree(testCase,@()validateActuatorParameters(data,prop));
verifyEqual(testCase,data,before); % No historical metadata normalization.
data.Throttle.Limits_pct=[0 1];
verifyError(testCase,@()validateActuatorParameters(data,prop),'ActuatorParameters:ThrottleUnits');
data=defaultActuatorData; data.Throttle.TimeConstant_s=0;
verifyError(testCase,@()validateActuatorParameters(data,prop),'MATLAB:validateActuatorParameters:expectedPositive');
verifyError(testCase,@()validateActuatorParameters(struct,prop),'ActuatorParameters:Missing');
end

function testLegacyCutoffMetadataRemainsReadable(testCase)
data=defaultActuatorData;
prop=struct('Dynamics',defaultPropulsionDynamics);
data.Throttle.ImmediateZeroCommand=false;
verifyWarningFree(testCase,@()validateActuatorParameters(data,prop));
data.Throttle.ImmediateZeroCommand=1;
verifyError(testCase,@()validateActuatorParameters(data,prop),'ActuatorParameters:Cutoff');
data.Throttle=rmfield(data.Throttle,'ImmediateZeroCommand');
verifyWarningFree(testCase,@()validateActuatorParameters(data,prop));
end

function data=fixture
data=struct('geometry',struct('UnchangedMarker',17), ...
    'initial',struct('Mass',struct('Empty',2,'Payload',1,'GrossTO',3), ...
    'Inertia',diag([1 2 3]),'Heading',0), ...
    'actuatorInitial',struct('Aileron_deg',0,'Elevator_deg',0,'Rudder_deg',0), ...
    'contactParams',struct('Kz_Npm',5000), ...
    'flightProtection',struct('VMin_mps',2));
end
