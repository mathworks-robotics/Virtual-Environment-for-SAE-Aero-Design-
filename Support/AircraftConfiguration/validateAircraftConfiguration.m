function configuration = validateAircraftConfiguration(configuration)
%VALIDATEAIRCRAFTCONFIGURATION Validate an explicit snapshot without saving it.
arguments
    configuration (1,1) struct
end
root=WorkflowSupportInternal.packageProjectRoot;
aircraft=configuration.Aircraft;
if isfield(configuration,'BaseAircraft')
    [resolved,selection] = resolveMissionLoading(configuration.BaseAircraft,configuration.Competition);
    if configurationFingerprint(configuration.BaseAircraft,struct,"design")~=configuration.BaseAircraftFingerprint || ...
            configurationFingerprint(resolved,selection)~=configurationFingerprint(aircraft,configuration.Competition)
        error('MissionLoading:ConfigurationMismatch','Base aircraft, loading profile and resolved aircraft do not agree.');
    end
end
report=validateDesign(aircraft.geometry,aircraft.initial, ...
    aircraft.propulsionData,aircraft.aeroData,configuration.Competition);
% Never refresh meaningful source identity from an older aircraft snapshot.
sources=string(configuration.SourceFiles.Path);
for index=1:numel(sources), WorkflowSupportInternal.configurationSourceFile(root,sources(index)); end
currentSources=WorkflowSupportInternal.packageFileInfo(root,sources);
[sourcesMatch,currentIdentity]=WorkflowSupportInternal.configurationSourcesMatch(root,configuration);
if ~sourcesMatch
    error('AircraftConfiguration:SourceChanged', ...
        'Setup source files changed. Rerun setup and create a fresh configuration before validation.');
end
configuration.SourceFiles=currentSources;
configuration.SourceIdentity=currentIdentity;
configuration.Fingerprint=configurationFingerprint(aircraft,configuration.Competition);
configuration.Validation=struct('Status',string(report.OverallStatus), ...
    'Report',report,'Fingerprint',configuration.Fingerprint, ...
    'DesignFingerprint',configurationFingerprint(aircraft,configuration.Competition,"design"), ...
    'SourceFiles',currentSources,'SourceIdentity',configuration.SourceIdentity, ...
    'RulesIdentity',configurationRulesIdentity(configuration.Competition), ...
    'ValidatedUTC',string(datetime('now','TimeZone','UTC')));
if isfield(configuration,'BaseAircraft')
    configuration.Validation.BaseAircraftFingerprint = configuration.BaseAircraftFingerprint;
end
end
