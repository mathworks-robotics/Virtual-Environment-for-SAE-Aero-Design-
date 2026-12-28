function configuration = submissionFlightConfiguration(selected, record)
%SUBMISSIONFLIGHTCONFIGURATION Resolve each flight's own immutable loading.
% Multiple loadings may share one setup; different base aircraft may not.
arguments
    selected (1,1) struct
    record (1,1) struct
end
configuration = selected;
if ~isfield(selected,'BaseAircraftFingerprint') || ...
        ~isfield(record,'Configuration') || ~isfield(record.Configuration,'ConfigurationLink')
    return
end
link = record.Configuration.ConfigurationLink;
if string(link.ConfigurationID)==string(selected.ConfigurationID), return; end
if ~isfield(link,'ConfigurationFile') || strlength(string(link.ConfigurationFile))==0
    error('MissionLoading:MissingFlightConfiguration','The flight has no saved loading configuration.');
end
candidate = loadAircraftConfiguration(link.ConfigurationFile);
if ~isfield(candidate,'BaseAircraftFingerprint') || ...
        candidate.BaseAircraftFingerprint~=selected.BaseAircraftFingerprint || ...
        ~isequal(aircraftSetupReference(candidate),aircraftSetupReference(selected)) || ...
        ~strcmpi(candidate.Competition.Name,selected.Competition.Name) || ...
        candidate.Competition.Year~=selected.Competition.Year || ...
        (strcmpi(selected.Competition.Name,'SAE AERO DESIGN') && ...
        ~strcmpi(candidate.Competition.Class,selected.Competition.Class))
    error('MissionLoading:DifferentAircraft','This flight belongs to a different base aircraft, setup, competition or SAE class.');
end
configuration = candidate;
end
