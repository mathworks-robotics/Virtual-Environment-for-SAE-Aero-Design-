function file = saveAircraftConfiguration(configuration, options)
%SAVEAIRCRAFTCONFIGURATION Explicit immutable local save; never replaces a file.
arguments
    configuration (1,1) struct
    options.Confirm {mustBeTextScalar,mustBeMember(options.Confirm,["ask","save","cancel"])} = "ask"
end
file="";
root=WorkflowSupportInternal.packageProjectRoot;
if options.Confirm=="cancel", return; end
status=aircraftConfigurationStatus(configuration);
if status.Status~="Current"
    error('AircraftConfiguration:NotCurrent','%s: %s',status.Status,strjoin(status.Reasons,' '));
end
id=string(configuration.ConfigurationID);
if isempty(regexp(id,'^Configuration_[A-Za-z0-9_-]{1,128}$','once'))
    error('AircraftConfiguration:InvalidID','Invalid configuration identifier.');
end
if options.Confirm=="ask"
    if ~WorkflowSupportInternal.LocalRuntime.hasDesktop
        error('AircraftConfiguration:ConfirmationRequired','Review the configuration, then explicitly use Confirm="save".');
    end
    answer=questdlg(sprintf('Save %s?\nDesign result: %s',id,status.DesignStatus), ...
        'Save Aircraft Configuration','Save','Cancel','Cancel');
    if ~strcmp(answer,'Save'), return; end
end
folder=fullfile(root,'Configurations');
resolved=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
if ~strcmpi(resolved,folder)
    error('AircraftConfiguration:RedirectedPath','Configuration destination must not be redirected.');
end
if ~isfolder(folder), mkdir(folder); end
realFolder=WorkflowSupportInternal.LocalRuntime.realPath(folder,'AircraftConfiguration:RedirectedPath');
if ~strcmpi(realFolder,folder)
    error('AircraftConfiguration:RedirectedPath','Configuration destination must not be linked.');
end
file=fullfile(folder,id+'.mat');
if isfile(file), error('AircraftConfiguration:AlreadySaved','Existing configurations are immutable: %s',file); end
configuration.SavedFile="Configurations/"+id+'.mat';
configuration.SavedUTC=string(datetime('now','TimeZone','UTC'));
aircraftConfiguration=configuration;
temporary=string(tempname(folder))+'.mat';
save(temporary,'aircraftConfiguration','-v7.3');
WorkflowSupportInternal.LocalRuntime.moveNew(temporary,file);
aircraftConfigurationSession('set',configuration);
fprintf('Configuration saved: %s\n',file);
end
