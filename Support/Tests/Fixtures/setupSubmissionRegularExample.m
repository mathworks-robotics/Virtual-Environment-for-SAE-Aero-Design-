% SETUPSUBMISSIONREGULAREXAMPLE Synthetic Regular-class packaging exercise.
% Open Virtual_Environment.prj first. This ordinary example script does not
% replace or edit either team Live Script. No simulation is started.
% Imported coefficients are reused to exercise file associations, not to
% establish flight-performance fidelity for this illustrative geometry.
aircraftSetupSession('clear');
[geometry,initial,aeroData,propulsionData,actuatorData] = FlightWorkflowTestSupport.createSubmissionExampleAircraft;
geometry.Span = 2.1;
geometry.Length = 1.3;
geometry.Area = 0.42;
geometry.MAC = 0.2;
geometry.AR = geometry.Span^2/geometry.Area;
initial.Mass = struct('Empty',3,'Payload',1.25,'GrossTO',4.25);
initial.Inertia = diag([0.4 0.5 0.7]);
setupAircraft = struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
recordAircraftSetup("Excel","Support/Tests/Fixtures/setupSubmissionRegularExample.m",setupAircraft, ...
    SourceFiles=["Example/Example_AircraftData.xlsx";"Support/Tests/+FlightWorkflowTestSupport/regularSubmissionInputs.m"], ...
    Competition="SAE AERO DESIGN");
