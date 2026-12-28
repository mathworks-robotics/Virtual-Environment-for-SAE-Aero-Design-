function result = buildProjectPackage(kind, options)
%BUILDPROJECTPACKAGE Build a local archive only after explicit confirmation.
% Default is a read-only preview. Open Virtual_Environment.prj first.
% result = buildProjectPackage("public",Confirm="build")
% result = buildProjectPackage("submission", ...
%     SubmissionInfoFile="Submission/submissionInfo.json",Confirm="build")
% The project is briefly closed during copying, then reopened. Dirty source
% documents/models/dictionaries must be saved by the user first. No uploads.
arguments
    kind {mustBeTextScalar,mustBeMember(kind,["public","submission","runtime"])} = "public"
    options.IncludeRuntime (1,1) logical = false
    options.FlightFiles {mustBeText} = strings(0,1)
    options.ConfigurationFile {mustBeTextScalar} = ""
    options.SubmissionInfoFile {mustBeTextScalar} = ""
    options.ProgressFcn (1,1) function_handle = @(fraction,message) []
    options.CancelFcn (1,1) function_handle = @() false
    options.Confirm {mustBeTextScalar,mustBeMember(options.Confirm,["preview","build","cancel"])} = "preview"
    options.Replace (1,1) logical = false
    options.ExpectedArchiveSHA256 (1,1) string = ""
end
result = struct('Status',"Cancelled",'Archive',"");
if options.Confirm == "cancel", return; end
kind = string(kind);
result = planProjectPackage(kind,FlightFiles=options.FlightFiles, ...
    ConfigurationFile=options.ConfigurationFile,SubmissionInfoFile=options.SubmissionInfoFile, ...
    IncludeRuntime=options.IncludeRuntime);
if options.Confirm == "preview", return; end
if ~result.ExportReady
    error('ProjectPackage:SubmissionMetadataRequired', ...
        'Use prepareSubmission to save team metadata, then export with SubmissionInfoFile.');
end
checkpoint(options,0,"Checking saved sources");
[root,project] = WorkflowSupportInternal.packageProjectRoot;
assertSavedSources(root);
% App Designer documents are not returned by matlab.desktop.editor.getAll.
% MATLAB's project check covers these native editors as well.
checks = runChecks(project);
unsaved = checks(strcmp(string({checks.ID}),"Project:Checks:UnsavedProjectFiles"));
if any(~[unsaved.Passed])
    error('ProjectPackage:UnsavedSource', ...
        'Save and close modified project files (including App Designer apps) before packaging.');
end
% Custom lifecycle callbacks could change the candidate contents on close.
if ~isempty(project.ShutdownFiles)
    error('ProjectPackage:ShutdownCallback','Review project shutdown callbacks before packaging.');
end
if kind=="submission"
    packageRoot=WorkflowSupportInternal.submissionFolder(root,submissionAssetPaths().PackageFolder,true);
else
    packageRoot = fullfile(root,'Work','Packages');
end
assertLocalDestination(root,packageRoot,kind);
if ~isfolder(packageRoot), mkdir(packageRoot); end
id = string(datetime('now','Format','yyyyMMdd_HHmmss'))+"_"+string(WorkflowSupportInternal.LocalRuntime.uuid);
kindFolder=upper(extractBetween(kind,1,1))+extractAfter(kind,1);
buildRoot = fullfile(packageRoot,kindFolder+"_"+id);
archive=fullfile(buildRoot,result.ArchiveName);
if kind=="submission", archive=fullfile(packageRoot,result.ArchiveName); end
archiveHash="";
if isfile(archive)
    archiveHash=submissionFileHash(archive);
    if ~options.Replace
        error('ProjectPackage:DestinationExists','ZIP already exists: %s. Confirm replacement or retain the existing ZIP.',archive);
    end
    if archiveHash~=options.ExpectedArchiveSHA256
        error('ProjectPackage:ArchiveChanged','Existing ZIP changed or replacement was not reviewed. Preview and confirm again.');
    end
elseif strlength(options.ExpectedArchiveSHA256)>0
    error('ProjectPackage:ArchiveChanged','The ZIP selected for replacement is no longer present. Preview again.');
end
mkdir(buildRoot);
staging = fullfile(buildRoot,'Project');
filteredMetadata=result.ProjectMetadata.Mode=="FilteredExport";
if ~filteredMetadata, mkdir(staging); end
identity = virtualEnvironmentProjectInfo(root);
projectFile = identity.ProjectPath;
reopener = onCleanup(@() reopenProject(projectFile));
stagingCleaner = onCleanup(@() removeUnpublishedStaging(staging,buildRoot));
if filteredMetadata
    checkpoint(options,0.02,"Exporting filtered project definitions");
    selected=string({project.Files.Path}).';
    relative=replace(extractAfter(selected,strlength(root)+1),'\','/');
    selected=selected(ismember(relative,projectPackageAllowlist));
    metadataArchive=fullfile(buildRoot,'filtered-project.mlproj');
    exportDefinitions(project,metadataArchive,selected);
    assertMetadataUnchanged(root,result.ProjectMetadata.SourceFiles);
end
close(project);
% Closing the project removes managed paths. Keep only the shared backend
% available during this transaction, then return ownership to the project.
supportPath=fullfile(root,'Support');
addpath(supportPath);
supportCleaner=onCleanup(@()releaseTransactionPath(supportPath,root));
if filteredMetadata
    stageCloser=onCleanup(@()closeStagingProject(staging));
    extracted=extractStagingProject(metadataArchive,staging);
    for folder=result.WorkspaceFolders.'
        destination=fullfile(staging,folder);
        if ~isfolder(destination), mkdir(destination); end
    end
    addFile(extracted,fullfile(staging,result.WorkspaceFolders));
    close(extracted);
    closeStagingDocuments(staging);
    clear stageCloser
    delete(metadataArchive);
end
for index=1:height(result.Files)
    checkpoint(options,0.75*(index-1)/height(result.Files), ...
        "Copying "+result.Files.Path(index));
    relative = result.Files.Path(index);
    source = WorkflowSupportInternal.packageRelativeFile(root,relative);
    target = fullfile(staging,relative);
    if ~isfolder(fileparts(target)), mkdir(fileparts(target)); end
    copyfile(fullfile(root,source),target);
end
copied = WorkflowSupportInternal.packageFileInfo(staging,result.Files.Path);
if ~isequal(copied,result.Files)
    error('ProjectPackage:SourceChanged','Files changed after preview. No final archive published.');
end
if filteredMetadata
    assertMetadataUnchanged(root,result.ProjectMetadata.SourceFiles);
    metadata=dir(fullfile(staging,'resources','project','**','*.xml'));
    metadataPaths=strings(numel(metadata),1);
    for index=1:numel(metadata)
        file=string(fullfile(metadata(index).folder,metadata(index).name));
        metadataPaths(index)=replace(extractAfter(file,strlength(string(staging))+1),'\','/');
    end
    assert(~isempty(metadataPaths),'ProjectPackage:MissingMetadata', ...
        'MATLAB filtered export did not create native project definitions.');
    result.Files=[result.Files;WorkflowSupportInternal.packageFileInfo(staging,metadataPaths)];
    result.Files=sortrows(result.Files,'Path');
end
manifest = rmfield(result,{'RootFolder','Archive'});
manifest.Status = "Packaged";
manifest.Files = table2struct(manifest.Files);
manifest.ProjectMetadata.SourceFiles=table2struct(manifest.ProjectMetadata.SourceFiles);
manifestName="packageManifest.json";
if kind=="runtime", manifestName="runtimePackageManifest.json"; end
writeManifest(fullfile(staging,manifestName),manifest);
partialArchive = fullfile(buildRoot,'package.partial.zip');
checkpoint(options,0.8,"Compressing selected files");
zip(partialArchive,cellstr([result.Files.Path;manifestName]),staging);
WorkflowSupportInternal.LocalRuntime.addArchiveFolders(partialArchive,result.WorkspaceFolders);
verifyArchive(partialArchive,[result.Files.Path;manifestName]);
verifyWorkspaceFolders(partialArchive,result.WorkspaceFolders,result.EmptyFolders);
checkpoint(options,0.95,"Verifying archive");
latestHash="";
if isfile(archive), [~,latestHash]=WorkflowSupportInternal.submissionSourceFile(archive); end
if latestHash~=archiveHash, error('ProjectPackage:ArchiveChanged','ZIP destination changed during export. Nothing was replaced.'); end
if strlength(archiveHash)==0
    WorkflowSupportInternal.LocalRuntime.moveNew(partialArchive,archive);
else
    movefile(partialArchive,archive,'f');
end

% The ZIP is the retained artifact. Leaving another Virtual_Environment.prj inside this
% project would make MATLAB report an unreferenced nested project.
removeStaging(staging,buildRoot,archive,packageRoot);
result.Status = "Packaged";
result.Archive = archive;
clear reopener
clear supportCleaner
clear stagingCleaner
options.ProgressFcn(1,"Package complete");
fprintf('Local package: %s\nNo files uploaded. Temporary staging removed after verification.\n',archive);
end

function assertMetadataUnchanged(root,expected)
current=WorkflowSupportInternal.packageFileInfo(root,expected.Path);
if ~isequal(current,expected)
    error('ProjectPackage:SourceChanged','Source project definitions changed during export. No final archive published.');
end
end

function exportDefinitions(project,file,selected)
% MATLAB lists names used only by the shipped optional tests as missing. The
% allowlist, manifest and archive checks decide the package contents instead.
previous=warning('off','MATLAB:project:api:ExportWithMissingDependencies');
restore=onCleanup(@()warning(previous));
export(project,file,Files=selected,ArchiveReferences=false);
end

function project=extractStagingProject(file,folder)
% Extraction opens the temporary copy. Skip its startup work, which would
% otherwise try to download the Unreal runtime into that copy.
setappdata(groot,'VirtualEnvironmentPackaging',true);
restore=onCleanup(@()rmappdata(groot,'VirtualEnvironmentPackaging'));
project=matlab.project.extractProject(file,folder);
end

function closeStagingProject(folder)
active=matlab.project.rootProject;
if ~isempty(active) && strcmpi(active.RootFolder,folder), close(active); end
closeStagingDocuments(folder);
end

function closeStagingDocuments(folder)
documents=matlab.desktop.editor.getAll;
for index=1:numel(documents)
    if startsWith(lower(string(documents(index).Filename)),lower(string(folder)+filesep))
        if documents(index).Modified
            error('ProjectPackage:UnsavedSource','Generated project document is modified; retained: %s',documents(index).Filename);
        end
        close(documents(index));
    end
end
end

function releaseTransactionPath(folder,root)
active=matlab.project.rootProject;
if isempty(active) || ~strcmpi(active.RootFolder,root)
    if any(strcmp(strsplit(path,pathsep),folder)), rmpath(folder); end
end
end

function checkpoint(options,fraction,message)
options.ProgressFcn(fraction,message);
drawnow limitrate;
if options.CancelFcn()
    error('ProjectPackage:Cancelled','Package cancelled. No final archive was published.');
end
end

function removeUnpublishedStaging(staging,buildRoot)
resolved = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(staging)));
expected = fullfile(string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(buildRoot))),'Project');
if ~strcmpi(resolved,expected), return; end
documents=matlab.desktop.editor.getAll;
for index=1:numel(documents)
    if documents(index).Modified && ...
            startsWith(lower(string(documents(index).Filename)),lower(string(staging)+filesep))
        return; % Preserve any user edits made in an opened staging document.
    end
end
if isfolder(staging), rmdir(staging,'s'); end
partial = fullfile(buildRoot,'package.partial.zip');
if isfile(partial), delete(partial); end
metadataArchive=fullfile(buildRoot,'filtered-project.mlproj');
if isfile(metadataArchive), delete(metadataArchive); end
if isfolder(buildRoot) && numel(dir(buildRoot))==2, rmdir(buildRoot); end
end

function assertSavedSources(root)
documents = matlab.desktop.editor.getAll;
for index=1:numel(documents)
    if documents(index).Modified && startsWith(lower(string(documents(index).Filename)),lower(root+filesep))
        error('ProjectPackage:UnsavedSource','Save the open source document first: %s',documents(index).Filename);
    end
end
models = find_system('type','block_diagram');
for index=1:numel(models)
    file = string(get_param(models{index},'FileName'));
    if startsWith(lower(file),lower(root+filesep)) && ...
            (~strcmp(get_param(models{index},'Dirty'),'off') || ...
            ~strcmp(get_param(models{index},'SimulationStatus'),'stopped'))
        error('ProjectPackage:UnsavedModel','Stop and save the model first: %s',models{index});
    end
end
dictionaries = Simulink.data.dictionary.getOpenDictionaryPaths();
for index=1:numel(dictionaries)
    if startsWith(lower(string(dictionaries{index})),lower(root+filesep))
        dictionary = Simulink.data.dictionary.open(dictionaries{index});
        if dictionary.HasUnsavedChanges
            error('ProjectPackage:UnsavedDictionary','Save the dictionary first: %s',dictionaries{index});
        end
    end
end
end

function assertLocalDestination(root,destination,kind)
canonicalRoot = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
resolved = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(destination)));
expected=fullfile(canonicalRoot,'Work','Packages');
if kind=="submission", expected=fullfile(canonicalRoot,submissionAssetPaths().PackageFolder); end
if ~strcmpi(resolved,expected)
    error('ProjectPackage:RedirectedPath','Package output folder must not be redirected.');
end
end

function reopenProject(file)
active = matlab.project.rootProject;
if isempty(active), openProject(file); end
end

function writeManifest(file,manifest)
fid = fopen(file,'w','n','UTF-8');
if fid<0, error('ProjectPackage:WriteFailed','Cannot write package manifest.'); end
closer = onCleanup(@() fclose(fid));
fprintf(fid,'%s\n',jsonencode(manifest,PrettyPrint=true));
end

function verifyArchive(file,expected)
actual = WorkflowSupportInternal.LocalRuntime.archiveEntries(file);
if ~isequal(sort(actual),sort(expected))
    error('ProjectPackage:ArchiveMismatch','Archive contains missing or unexpected files. Do not distribute it.');
end
end

function verifyWorkspaceFolders(file,folders,emptyFolders)
actualFolders=WorkflowSupportInternal.LocalRuntime.archiveFolders(file);
if ~all(ismember(folders+"/",actualFolders))
    error('ProjectPackage:ArchiveFolders','Package is missing a designated workspace folder.');
end
actualFiles=WorkflowSupportInternal.LocalRuntime.archiveEntries(file);
for folder=emptyFolders.'
    if any(startsWith(actualFiles,folder+"/"))
        error('ProjectPackage:NonemptyWorkspace','Public workspace folder contains files: %s',folder);
    end
end
end

function removeStaging(staging,buildRoot,archive,packageRoot)
resolved = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(staging)));
expected = fullfile(string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(buildRoot))),'Project');
archiveRoot = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fileparts(archive))));
validArchive=strcmpi(archiveRoot,string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(buildRoot)))) || ...
    strcmpi(archiveRoot,string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(packageRoot))));
if ~strcmpi(resolved,expected) || ~validArchive || ...
        ~isfile(archive)
    error('ProjectPackage:CleanupTarget','Staging retained because its cleanup target was unexpected.');
end
rmdir(staging,'s');
end
