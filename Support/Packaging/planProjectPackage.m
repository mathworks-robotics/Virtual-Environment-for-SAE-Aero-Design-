function plan = planProjectPackage(kind, options)
%PLANPROJECTPACKAGE Preview an exact package file list without writing files.
% planProjectPackage("public") excludes all local flight recordings.
% planProjectPackage("submission",FlightFiles="Submission/SAE_East/Run_ID.mat")
% includes only the explicitly named saved-for-submission recordings.
% Final export additionally requires SubmissionInfoFile; file-only previews
% intentionally have ExportReady=false.
arguments
    kind {mustBeTextScalar,mustBeMember(kind,["public","submission","runtime"])} = "public"
    options.IncludeRuntime (1,1) logical = false
    options.FlightFiles {mustBeText} = strings(0,1)
    options.ConfigurationFile {mustBeTextScalar} = ""
    options.SubmissionInfoFile {mustBeTextScalar} = ""
end
[root,project] = WorkflowSupportInternal.packageProjectRoot;
kind = string(kind);
identity=virtualEnvironmentProjectInfo(root);
archiveName=identity.ArchivePrefix+"_"+kind+".zip";
submissionCompetition=struct;
packagingDate=datetime('now');
files = projectPackageAllowlist;
[runtimeFiles,runtimeManifest]=flightHudRuntimeFiles;
assert(~options.IncludeRuntime || kind=="public",'ProjectPackage:RuntimeOption', ...
    'IncludeRuntime is supported only for public packages.');
if kind=="runtime" || options.IncludeRuntime
    flightHudRuntimeInfo(VerifyHashes=true);
    if kind=="runtime"
        files=runtimeFiles;
        archiveName=identity.ArchivePrefix+"_Unreal_Windows_"+string(runtimeManifest.RuntimeVersion)+ ...
            "_Layout"+string(runtimeManifest.DistributionLayoutVersion)+".zip";
    else
        files=[files;runtimeFiles];
    end
else
    WorkflowSupportInternal.FlightHudInstaller.verifyLayout(root,runtimeManifest);
end
flights = string(options.FlightFiles);
flights = flights(:);
infoFile = string(options.SubmissionInfoFile);
configurationFile = string(options.ConfigurationFile);
metadataAttachment = strings(0,1);
if kind ~= "submission" && (~isempty(flights) || strlength(configurationFile)>0 || strlength(infoFile)>0)
    error('ProjectPackage:PublicFlightData','Public packages cannot include team configurations or flight recordings.');
end
if strlength(infoFile)>0
    info = loadSubmissionInfo(infoFile);
    selectedFlights = string({info.Flights.File}).';
    if (~isempty(flights) && ~isequal(sort(flights),sort(selectedFlights))) || ...
            (strlength(configurationFile)>0 && configurationFile~=info.Configuration.File)
        error('ProjectPackage:SelectionMismatch','Package arguments do not match the saved submission draft.');
    end
    readiness = validateSubmissionInfo(info);
    if ~readiness.Ready
        error('ProjectPackage:SubmissionNotReady','Submission requires attention: %s', ...
            strjoin(readiness.Issues.Field+": "+readiness.Issues.Message,' '));
    end
    flights = selectedFlights;
    configurationFile = info.Configuration.File;
    metadataAttachment = infoFile;
    metadataAttachment = [metadataAttachment;info.Assets.ReportFile];
    archiveName=submissionArchiveName(info,packagingDate);
    submissionCompetition=info.Competition;
end
configuration=struct;
configurationSummary=struct('Status',"Not selected",'DesignStatus',"NotEvaluated");
attachments=strings(0,1);
if strlength(configurationFile)>0
    configuration=loadAircraftConfiguration(configurationFile);
    configurationSummary=aircraftConfigurationStatus(configuration);
    if configurationSummary.Status~="Current"
        error('ProjectPackage:ConfigurationNotCurrent','Selected configuration needs revalidation: %s', ...
            strjoin(configurationSummary.Reasons,' '));
    end
    attachments=string(configuration.SourceFiles.Path);
    if isempty(aircraftSetupReference(configuration).InputFiles)
        error('ProjectPackage:MissingSetupAttachment', ...
            'Declare the aircraft input data files in SourceFiles before submission packaging.');
    end
    for index=1:numel(attachments), WorkflowSupportInternal.configurationSourceFile(root,attachments(index)); end
    attachments=[configuration.SavedFile;attachments];
end
if kind == "submission" && isempty(flights)
    error('ProjectPackage:SelectFlight','Name the saved submission flight files explicitly.');
end
if ~isempty(project.ProjectReferences)
    error('ProjectPackage:ExternalProject','Review external project references before packaging.');
end
for index=1:numel(files), WorkflowSupportInternal.packageRelativeFile(root,files(index)); end
% Registered runtime files remain separate from the core/submission payload.
% Only the exact runtime manifest is an exception, never a folder or label rule.
registeredRuntime=false;
for index=1:numel(project.Files)*(kind~="runtime")
    member = string(project.Files(index).Path);
    if isfolder(member), continue; end
    relative = replace(extractAfter(member,strlength(root)+1),'\','/');
    if ismember(relative,runtimeFiles)
        registeredRuntime=true;
    elseif ~ismember(relative,files)
        error('ProjectPackage:UnreviewedMember', ...
            'Project file is not on the reviewed package allowlist: %s',relative);
    end
end
flightSummary = struct('Path',{},'RunID',{},'FlightStatus',{},'DesignStatus',{},'DataOrigin',{});
for index=1:numel(flights)
    file = WorkflowSupportInternal.packageRelativeFile(root,flights(index));
    if ~ismember(file,submissionAssetPaths().MissionFiles) && ...
            isempty(regexp(file,'^Submission/[A-Za-z][A-Za-z0-9_-]{0,63}/[A-Za-z0-9_-]{1,128}\.mat$','once'))
        error('ProjectPackage:InvalidFlightPath','Select a saved MAT file in Submission/<environment>/.');
    end
    record = readSubmissionFlight(file);
    if ~isempty(fieldnames(configuration))
        match=compareFlightConfiguration(configuration,record);
        if match.Status~="Match"
            error('ProjectPackage:FlightConfigurationMismatch','%s: %s',file,strjoin(match.Reasons,' '));
        end
        flightConfiguration=submissionFlightConfiguration(configuration,record);
        flightSources=string(flightConfiguration.SourceFiles.Path);
        for sourceIndex=1:numel(flightSources), WorkflowSupportInternal.configurationSourceFile(root,flightSources(sourceIndex)); end
        attachments=[attachments;flightConfiguration.SavedFile;flightSources]; %#ok<AGROW>
        if ~isfield(record.Configuration,'Model') || ~isfield(record.Configuration.Model,'FileSHA256')
            error('ProjectPackage:MissingModelIdentity','Recording lacks saved model identity: %s',file);
        end
        currentModel=WorkflowSupportInternal.packageFileInfo(root,"Simulation/FlightSimualtion.slx");
        if string(record.Configuration.Model.FileSHA256)~=currentModel.SHA256
            error('ProjectPackage:ModelChanged','The saved simulation model changed after this flight: %s',file);
        end
    end
    flightSummary(end+1) = struct('Path',file,'RunID',string(record.RunID), ...
        'FlightStatus',string(record.Analysis.Status), ...
        'DesignStatus',string(record.Configuration.DesignValidation.OverallStatus), ...
        'DataOrigin',submissionFlightOrigin(record)); %#ok<AGROW>
    flights(index) = file;
end
if numel(unique(lower(flights)))~=numel(flights)
    error('ProjectPackage:DuplicateFlight','Select each flight file only once.');
end
metadata = dir(fullfile(root,'resources','project','**','*.xml'));
if kind=="runtime", metadata=metadata([]); end
metadataPaths = strings(numel(metadata),1);
for index=1:numel(metadata)
    absolute = string(fullfile(metadata(index).folder,metadata(index).name));
    metadataPaths(index) = replace(extractAfter(absolute,strlength(root)+1),'\','/');
end
if isempty(metadataPaths) && kind~="runtime", error('ProjectPackage:MissingMetadata','MATLAB project definition is missing.'); end
projectMetadata=struct('Mode',"CopySource",'SourceFiles',table);
workspaceFolders=projectWorkspaceFolders;
emptyFolders=strings(0,1);
if kind=="public", emptyFolders=workspaceFolders; end
if kind=="runtime"
    projectMetadata.Mode="None";
    workspaceFolders=strings(0,1);
elseif registeredRuntime && ~options.IncludeRuntime
    % Preview remains read-only. MATLAB generates filtered native definitions
    % during build; the final manifest records their actual names and hashes.
    projectMetadata.Mode="FilteredExport";
    projectMetadata.SourceFiles=WorkflowSupportInternal.packageFileInfo(root,metadataPaths);
    metadataPaths=strings(0,1);
end
plan = struct('SchemaVersion',1,'Kind',string(kind),'RootFolder',root, ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC')), ...
    'Files',WorkflowSupportInternal.packageFileInfo(root,sort(unique([files; metadataPaths; flights; attachments; metadataAttachment]))), ...
    'FlightFiles',flights,'FlightSummary',flightSummary, ...
    'ConfigurationFile',configurationFile,'ConfigurationSummary',configurationSummary, ...
    'SubmissionInfoFile',infoFile,'ExportReady',kind~="submission" || strlength(infoFile)>0, ...
    'IncludesRuntime',kind=="runtime" || options.IncludeRuntime, ...
    'RuntimeVersion',string(runtimeManifest.RuntimeVersion), ...
    'RuntimeDistributionLayoutVersion',runtimeManifest.DistributionLayoutVersion, ...
    'RuntimeScene',string(runtimeManifest.ScenePath), ...
    'ProjectMetadata',projectMetadata, ...
    'WorkspaceFolders',workspaceFolders,'EmptyFolders',emptyFolders, ...
    'Status',"Preview",'Archive',"",'ArchiveName',archiveName, ...
    'PackagingDateLocal',string(packagingDate,'yyyy-MM-dd'), ...
    'SubmissionCompetition',submissionCompetition, ...
    'SubmissionReadiness',"Draft preview: save team metadata and select a matching configuration before export.");
if plan.ExportReady
    plan.SubmissionReadiness = "Ready for local export. Recorded design and flight outcomes are preserved.";
end
fprintf('%s package preview: %d files, %.1f MiB, %d selected flights. No files written.\n', ...
    kind,height(plan.Files),sum(plan.Files.Bytes)/1024^2,numel(flights));
if projectMetadata.Mode=="FilteredExport"
    fprintf('Project definitions will be generated by MATLAB without runtime membership; final metadata hashes are recorded at build.\n');
end
end
