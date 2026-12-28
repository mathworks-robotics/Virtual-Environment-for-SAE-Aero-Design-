function [geometry,initial,aeroData,propulsionData,actuatorData] = createSubmissionExampleAircraft
%createSubmissionExampleAircraft - Load the common synthetic example aircraft
%   GEOMETRY = createSubmissionExampleAircraft returns the fixed geometry
%   used by the packaging examples, not the current editable team setup.
%
%   [GEOMETRY,INITIAL] = createSubmissionExampleAircraft also returns mass
%   and inertia in the examples' legacy setup format.
%
%   [GEOMETRY,INITIAL,aeroData] = createSubmissionExampleAircraft also loads
%   the example workbook's aerodynamic tables.
%
%   [GEOMETRY,INITIAL,aeroData,propulsionData] = createSubmissionExampleAircraft
%   also returns the reference two-motor, 4S propulsion fixture.
%
%   [GEOMETRY,INITIAL,aeroData,propulsionData,actuatorData] = createSubmissionExampleAircraft
%   also returns the default actuators. No setup receipt is recorded here.
%   These numerical fixtures do not establish physical flight fidelity.
%
%   See also createSubmissionExample, recordAircraftSetup

geometry=struct('Span',0.95,'Length',0.84,'Area',0.185,'MAC',0.195, ...
    'PropArm',0.0001,'CG_percentMAC',28,'ThrustIncidence_deg',0.01, ...
    'PropRadius_m',0.127,'ElevatorLimit',[-25 25], ...
    'AileronLimit',[-25 20],'RudderLimit',[-25 25]);
geometry.CGBody=struct('X',0.205,'Y',0,'Z',0.004);
geometry.Prop=struct('X',0,'Y',0,'Z',0);
geometry.CP=geometry.CGBody;
geometry.AR=geometry.Span^2/geometry.Area;
geometry.PropArmX=geometry.Prop.X-geometry.CGBody.X;
geometry.PropArmY=0;
geometry.PropArmZ=geometry.Prop.Z-geometry.CGBody.Z;
initial=struct('Mass',struct('Empty',1.67,'Payload',1.25,'GrossTO',2.92), ...
    'Inertia',[0.026 0 0.0007;0 0.072 0;0.0007 0 0.096]);
aeroDataFile=fullfile(submissionProjectRoot,'Example','Example_AircraftData.xlsx');
aeroData=struct;
aeroData.elevatorData=importAeroData(aeroDataFile,'Elevator');
aeroData.rudderData=importAeroData(aeroDataFile,'Rudder');
aeroData.aileronData=importAeroData(aeroDataFile,'Aileron');
aeroData.stabilityDerivatives=importAeroData(aeroDataFile,'StabilityDerivatives');
aeroData=extractAeroSummary(aeroData);
propulsionData=struct('motorCount',2,'propellerCount',2, ...
    'motorToPropRPMRatio',1,'batteryCells',4,'batteryCapacity_mAh',2200, ...
    'NominalVoltage',14.8);
propulsionData=importPropulsionData(aeroDataFile,'Propulsion',propulsionData);
propulsionData.maxThrust_N=propulsionData.Thrust_Newtons(end);
actuatorData=defaultActuatorData;
propulsionData.Dynamics=defaultPropulsionDynamics;
end
