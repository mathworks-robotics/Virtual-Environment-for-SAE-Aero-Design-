% SETUPSUBMISSIONEXAMPLE Synthetic packaging exercise, not a team aircraft.
% Open Virtual_Environment.prj first. This deterministic Excel setup is intentionally
% separate from the editable team Live Scripts and does not start a flight.
aircraftSetupSession('clear');
competitionName = "SAE AERO DESIGN";
[geometry,initial,aeroData,propulsionData,actuatorData] = FlightWorkflowTestSupport.createSubmissionExampleAircraft;
setupAircraft = struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
recordAircraftSetup("Excel",mfilename('fullpath'),setupAircraft, ...
    SourceFiles="Example/Example_AircraftData.xlsx",Competition=competitionName);
