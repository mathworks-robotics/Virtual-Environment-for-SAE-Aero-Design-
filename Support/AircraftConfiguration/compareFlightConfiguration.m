function match = compareFlightConfiguration(configuration,flightRecord)
%COMPAREFLIGHTCONFIGURATION Verify an explicit flight/configuration association.
arguments
    configuration (1,1) struct
    flightRecord (1,1) struct
end
match=struct('Status',"Mismatch",'Reasons',strings(0,1));
status=aircraftConfigurationStatus(configuration);
if status.Status~="Current", match.Reasons=[match.Reasons;status.Reasons]; end
if ~isfield(flightRecord,'Configuration') || ...
        ~isfield(flightRecord.Configuration,'ConfigurationLink')
    match.Status="Unlinked recording";
    match.Reasons(end+1,1)="This recording predates explicit configuration linking. Run a new flight for submission.";
    return
end
snapshot=flightRecord.Configuration;
link=snapshot.ConfigurationLink;
try
    configuration=submissionFlightConfiguration(configuration,flightRecord);
    status=aircraftConfigurationStatus(configuration);
    if status.Status~="Current", match.Reasons=[match.Reasons;status.Reasons]; end
catch exception
    match.Reasons(end+1,1)=string(exception.message);
    return
end
actual=configurationFingerprint(snapshot.Aircraft,snapshot.Competition);
expected=configurationFingerprint(configuration.Aircraft,configuration.Competition);
if actual~=expected || actual~=string(link.Fingerprint)
    match.Reasons(end+1,1)="The recorded model inputs do not match the selected configuration.";
end
if string(link.ConfigurationID)~=string(configuration.ConfigurationID) || string(link.Status)~="Current"
    match.Reasons(end+1,1)="This configuration was not current and selected when the flight began.";
end
% SAE 2027 retains the run-start save flag for offline review.
competition=configuration.Competition;
reviewSaveStateOffline=isfield(competition,'Year') && isequal(competition.Year,2027) && ...
    isfield(competition,'Name') && strcmpi(competition.Name,"SAE AERO DESIGN");
if ~reviewSaveStateOffline && isfield(snapshot,'Model') && ...
        isfield(snapshot.Model,'UnsavedChanges') && snapshot.Model.UnsavedChanges
    match.Reasons(end+1,1)="The flight used unsaved model changes; its on-disk model cannot reproduce them.";
end
if isempty(match.Reasons), match.Status="Match"; end
end
