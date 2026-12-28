function stageMissionConfiguration(model)
%STAGEMISSIONCONFIGURATION Stage explicit prepared inputs at model init.
% Only the new mission-loading workflow is staged. Legacy workflows retain
% their behavior. No model file is saved; run-start capture verifies the
% actual resolved inputs. Never substitute a configuration for edited data.
arguments
    model {mustBeTextScalar}
end
configuration = aircraftConfigurationSession('get');
receipt = aircraftSetupSession('get');
if isfield(receipt,'Pending') && receipt.Pending
    error('MissionLoading:SetupIncomplete','Aircraft setup has not completed. Correct the setup error, save and Run All before simulation.');
end
if isempty(fieldnames(configuration))
    error('MissionLoading:PrepareAgain','Run aircraft setup and SAE Aero Design class validation before simulation.');
end
competitionValidationFile(configuration.Competition.Name);
if ~isfield(configuration,'BaseAircraft')
    return
end
if ~strcmpi(get_param(model,'FileName'),fullfile(submissionProjectRoot,'Simulation','FlightSimualtion.slx'))
    error('MissionLoading:WrongModel','Mission loading can only stage this project''s FlightSimualtion model.');
end
[aircraft,competition,missing] = readAircraftSetup;
status = aircraftConfigurationStatus(configuration,aircraft,competition);
if ~isempty(missing) || status.Status~="Current"
    error('MissionLoading:PrepareAgain', ...
        'Prepare and validate the selected mission after changing aircraft or loading inputs. %s',strjoin(status.Reasons,' '));
end
% Page edits require a new preparation for the NEXT flight. They do not
% invalidate historical configurations, whose resolved inputs are retained.
if strlength(configuration.ValidationPage)>0 && ...
        ~isequal(WorkflowSupportInternal.configurationSourceIdentity(submissionProjectRoot,configuration.ValidationPage), ...
        configuration.PreparationPageIdentity)
    error('MissionLoading:PrepareAgain','The validation page changed. Save and Run All to prepare the next flight.');
end
workspace = get_param(model,'ModelWorkspace');
if ~isfield(aircraft,'actuatorData') || ~isfield(aircraft.propulsionData,'Dynamics')
    error('ActuatorParameters:RunSetup','Run the updated aircraft setup and class validation to supply explicit actuator and propulsion dynamics.');
end
validateActuatorParameters(aircraft.actuatorData,aircraft.propulsionData);
dirty = get_param(model,'Dirty');
cleanup = onCleanup(@()set_param(model,'Dirty',dirty));
parameters=aircraftParameterSchema(aircraft,"structured");
% Report/UI state is not a model parameter and must not be duplicated here.
parameters.simulation=rmfield(parameters.simulation,setdiff( ...
    fieldnames(parameters.simulation),{'Contact','Protection','Scene'}));
for field = string(fieldnames(parameters)).'
    workspace.assignin(char(field),parameters.(field));
end
end
