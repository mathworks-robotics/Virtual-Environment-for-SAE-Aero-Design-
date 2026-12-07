% SETUPSUBMISSIONMICROCURRENT Saved-input snapshot for a Micro rejection test.
% Numeric inputs mirror the Excel template inspected on 2026-10-14, including
% its zero payload, two motors and 4S battery. This is NOT a Micro-compliant
% aircraft declaration. It does not execute or edit the original Live Script.
aircraftSetupSession('clear');
[geometry,initial,aeroData,propulsionData,actuatorData] = FlightWorkflowTestSupport.createSubmissionExampleAircraft;
initial.Mass = struct('Empty',1.67,'Payload',0,'GrossTO',1.67);
initial.MassPropertiesReference = "Current setup";
setupAircraft = struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
recordAircraftSetup("Excel","Support/Tests/Fixtures/setupSubmissionMicroCurrent.m",setupAircraft, ...
    SourceFiles="Example/Example_AircraftData.xlsx",Competition="SAE AERO DESIGN");
