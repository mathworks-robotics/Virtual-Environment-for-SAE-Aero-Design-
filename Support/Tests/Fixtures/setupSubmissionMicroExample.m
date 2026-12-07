% SETUPSUBMISSIONMICROEXAMPLE Separate illustrative Micro packaging aircraft.
% Retains the small reference geometry, but declares one motor/propeller and
% a 3S 1000 mAh battery. Original team Live Scripts/model are never changed.
% Empty mass/inertia and imported coefficients/thrust tables are retained as
% numerical fixtures. They have NOT been verified for the changed propulsion.
% Do not fly this packaging fixture as a validated aircraft design.
aircraftSetupSession('clear');
[geometry,initial,aeroData,propulsionData,actuatorData] = FlightWorkflowTestSupport.createSubmissionExampleAircraft;
initial.Mass = struct('Empty',1.67,'Payload',0,'GrossTO',1.67);
initial.MassPropertiesReference = "Current setup";
propulsionData.motorCount = 1;
propulsionData.propellerCount = 1;
propulsionData.batteryCells = 3;
propulsionData.batteryCapacity_mAh = 1000;
propulsionData.NominalVoltage = 11.1;
setupAircraft = struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
recordAircraftSetup("Excel","Support/Tests/Fixtures/setupSubmissionMicroExample.m",setupAircraft, ...
    SourceFiles=["Example/Example_AircraftData.xlsx"; ...
    "Support/Tests/+FlightWorkflowTestSupport/microSubmissionInputs.m"],Competition="SAE AERO DESIGN");
