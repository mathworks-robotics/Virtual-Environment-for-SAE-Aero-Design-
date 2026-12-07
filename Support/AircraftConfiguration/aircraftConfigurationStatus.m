function result = aircraftConfigurationStatus(configuration, aircraft, competition)
%AIRCRAFTCONFIGURATIONSTATUS Compare aircraft values, code/data and rule code.
% Status is recomputed; a saved Pass is never trusted after inputs change.
arguments
    configuration (1,1) struct
    aircraft (1,1) struct = configuration.Aircraft
    competition (1,1) struct = configuration.Competition
end
root=WorkflowSupportInternal.packageProjectRoot;
result=struct('Status',"NotValidated",'DesignStatus',"NotEvaluated", ...
    'Reasons',strings(0,1),'Fingerprint',configurationFingerprint(aircraft,competition));
validation=configuration.Validation;
if ~all(isfield(validation,{'Fingerprint','Report','RulesIdentity','SourceFiles'}))
    result.Reasons="Validate this configuration before submission."; return
end
if result.Fingerprint~=string(validation.Fingerprint)
    result.Reasons(end+1,1)="Aircraft, competition, class, payload or control configuration changed.";
end
if isfield(configuration,'BaseAircraft')
    try
        [resolved,selection] = resolveMissionLoading(configuration.BaseAircraft,configuration.Competition);
        if ~isfield(validation,'BaseAircraftFingerprint') || ...
                configurationFingerprint(configuration.BaseAircraft,struct,"design")~=configuration.BaseAircraftFingerprint || ...
                configuration.BaseAircraftFingerprint~=validation.BaseAircraftFingerprint || ...
                configurationFingerprint(resolved,selection)~=configuration.Fingerprint
            result.Reasons(end+1,1)="Base aircraft or resolved mission loading changed.";
        end
    catch exception
        result.Reasons(end+1,1)="Mission loading unavailable: "+string(exception.message);
    end
end
if ~isequal(configurationRulesIdentity(configuration.Competition),validation.RulesIdentity)
    result.Reasons(end+1,1)="Validation implementation changed.";
end
try
    paths=string(configuration.SourceFiles.Path);
    for index=1:numel(paths), WorkflowSupportInternal.configurationSourceFile(root,paths(index)); end
    if ~isequal(configuration.SourceFiles,validation.SourceFiles) || ...
            ~WorkflowSupportInternal.configurationSourcesMatch(root,validation) || ...
            (isfield(configuration,'SourceIdentity') && ...
            (~isfield(validation,'SourceIdentity') || ...
            ~isequal(configuration.SourceIdentity,validation.SourceIdentity)))
        result.Reasons(end+1,1)="Setup source files changed.";
    end
catch exception
    result.Reasons(end+1,1)="Setup source unavailable: "+string(exception.message);
end
if isempty(result.Reasons)
    result.Status="Current";
    result.DesignStatus=string(validation.Report.OverallStatus);
else
    result.Status="Needs revalidation";
end
end
