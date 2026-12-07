% SETUPMISSIONLOADINGEXAMPLE Synthetic unloaded aircraft for loading tests.
% Open Virtual_Environment.prj first. Not a measured team aircraft.
aircraftSetupSession('clear');
[geometry,initial,aeroData,propulsionData,actuatorData] = FlightWorkflowTestSupport.createSubmissionExampleAircraft;
initial.Mass = struct('Empty',1.67,'Payload',0,'GrossTO',1.67);
initial.MassPropertiesReference = "Unloaded";
competitionName = "SAE AERO DESIGN";
setupAircraft = struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
recordAircraftSetup("Excel","Support/Tests/Fixtures/setupMissionLoadingExample.m",setupAircraft, ...
    SourceFiles="Example/Example_AircraftData.xlsx", ...
    Competition=competitionName);
