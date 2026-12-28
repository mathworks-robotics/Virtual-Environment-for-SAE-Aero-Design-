function link = linkFlightConfiguration(aircraft,competition)
%LINKFLIGHTCONFIGURATION Bind actual model-resolved inputs to a selected snapshot.
% Called at flight start. Missing/stale setup is reported, never guessed.
arguments
    aircraft (1,1) struct
    competition (1,1) struct
end
link=struct('SchemaVersion',1,'ConfigurationID',"",'ConfigurationFile',"", ...
    'Fingerprint',"",'Status',"Unlinked",'DesignStatus',"NotEvaluated", ...
    'Reasons',"No saved aircraft configuration is selected.");
try
    link.Fingerprint=configurationFingerprint(aircraft,competition);
    configuration=aircraftConfigurationSession('get');
    if isempty(fieldnames(configuration)), return; end
    link.ConfigurationID=configuration.ConfigurationID;
    link.ConfigurationFile=configuration.SavedFile;
    status=aircraftConfigurationStatus(configuration,aircraft,competition);
    link.Status=status.Status; link.DesignStatus=status.DesignStatus; link.Reasons=status.Reasons;
    project=matlab.project.rootProject;
    if strlength(link.ConfigurationFile)==0 || ~isfile(fullfile(project.RootFolder,link.ConfigurationFile))
        link.Status="Unsaved configuration";
        link.Reasons(end+1,1)="Save the selected configuration before a submission flight.";
    end
catch exception
    link.Status="Unavailable"; link.Reasons=string(exception.message);
end
end
