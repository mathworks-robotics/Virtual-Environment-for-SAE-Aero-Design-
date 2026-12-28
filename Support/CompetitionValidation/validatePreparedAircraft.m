function [report,preparedAircraft,competition] = validatePreparedAircraft(workspaceInputs,teamInfo,classPayload,loadingProfile)
%validatePreparedAircraft - Validate the explicit setup and class inputs
%   REPORT = validatePreparedAircraft(workspaceInputs,teamInfo,classPayload,loadingProfile)
%   checks setup completeness and runs the existing class-validation flow.
%
%   [REPORT,preparedAircraft] = validatePreparedAircraft(...) also returns
%   the prepared loading without writing aircraft data into the workspace.
%
%   [REPORT,preparedAircraft,COMPETITION] = validatePreparedAircraft(...)
%   also returns the resolved competition. Existing validation-record
%   persistence and console reporting are retained.
%
%   See also readAircraftSetup, reportCompetitionValidation

[aircraft,~,missingInputs]=readAircraftSetup(workspaceInputs);
if ~isfield(teamInfo,'Competition'), teamInfo.Competition="SAE AERO DESIGN"; end
if ~isempty(missingInputs(missingInputs~="competition"))
    error('validateDesign:MissingSetupData','Run a complete aircraft setup first.');
end
validateAerodynamicTables(aircraft.aeroData,aircraft.geometry);
competition=buildCompetitionValidationInput( ...
    struct('Competition',teamInfo.Competition,'Class',teamInfo.Class),classPayload);
competition.LoadingProfile=loadingProfile;
configuration=completeAircraftValidation(aircraft,competition);
report=showAircraftValidation(configuration,aircraft);
preparedAircraft=configuration.Aircraft;
competition=configuration.Competition;
end
