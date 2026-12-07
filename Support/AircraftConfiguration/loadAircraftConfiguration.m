function configuration = loadAircraftConfiguration(file)
%LOADAIRCRAFTCONFIGURATION Read a trusted local snapshot without selecting it.
arguments
    file {mustBeTextScalar}
end
root=WorkflowSupportInternal.packageProjectRoot;
file=WorkflowSupportInternal.packageRelativeFile(root,file);
if isempty(regexp(file,'^Configurations/Configuration_[A-Za-z0-9_-]+\.mat$','once'))
    error('AircraftConfiguration:InvalidPath','Select a saved file in Configurations/.');
end
loaded=load(fullfile(root,file),'aircraftConfiguration');
required={'SchemaVersion','ConfigurationID','Aircraft','Competition','SetupWorkflow','SourceFiles','Validation','Fingerprint'};
if ~isfield(loaded,'aircraftConfiguration') || ~isstruct(loaded.aircraftConfiguration) || ...
        ~isscalar(loaded.aircraftConfiguration) || ~all(isfield(loaded.aircraftConfiguration,required))
    error('AircraftConfiguration:InvalidFile','Unsupported aircraft configuration file.');
end
configuration=loaded.aircraftConfiguration;
[~,name]=fileparts(file);
if configuration.SchemaVersion~=1 || string(configuration.ConfigurationID)~=name || ...
        ~istable(configuration.SourceFiles) || ~all(ismember({'Path','Bytes','SHA256'},configuration.SourceFiles.Properties.VariableNames))
    error('AircraftConfiguration:InvalidFile','Configuration identity or source schema does not match its file.');
end
configuration.SavedFile=file;
end
