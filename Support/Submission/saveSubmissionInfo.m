function [file, info] = saveSubmissionInfo(info, options)
%SAVESUBMISSIONINFO Explicitly save a local draft; never changes flight records.
% An incomplete draft may be saved. Final export performs readiness checks.
arguments
    info (1,1) struct
    options.Confirm {mustBeMember(options.Confirm,["ask","save","cancel"])} = "ask"
    options.ExpectedSHA256 {mustBeTextScalar} = ""
    options.RequireNew (1,1) logical = false
    options.File {mustBeTextScalar} = "Submission/submissionInfo.json"
end
file = "";
if options.Confirm == "cancel", return; end
root = WorkflowSupportInternal.packageProjectRoot;
info = WorkflowSupportInternal.normalizeSubmissionInfo(info);
relative = submissionDraftPath(string(options.File));
if isempty(regexp(relative,'^Submission/[A-Za-z0-9_-]+\.json$','once'))
    error('Submission:InvalidMetadataPath','Save a JSON draft directly inside Submission/.');
end
destination = fullfile(root,relative);
resolved = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(destination)));
expected = fullfile(string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root))),relative);
observedSHA256 = "";
if ~strcmpi(resolved,expected)
    error('Submission:RedirectedPath','Submission draft destination must not be redirected.');
end
if isfile(destination)
    if options.RequireNew
        error('Submission:DraftChanged','A draft was created outside this app. Reload it before saving.');
    end
    WorkflowSupportInternal.packageRelativeFile(root,relative);
    current = WorkflowSupportInternal.packageFileInfo(root,relative);
    observedSHA256 = current.SHA256;
    if strlength(string(options.ExpectedSHA256))>0 && current.SHA256~=string(options.ExpectedSHA256)
        error('Submission:DraftChanged','The saved draft changed outside this app. Reload it before saving.');
    end
elseif strlength(string(options.ExpectedSHA256))>0
    error('Submission:DraftChanged','The saved draft was removed. Reload before saving.');
end
if options.Confirm == "ask"
    if ~WorkflowSupportInternal.LocalRuntime.hasDesktop
        error('Submission:ConfirmationRequired','Specify Confirm="save" to explicitly save this draft.');
    end
    answer = questdlg(char("Save team information and selected references to "+relative+"?"), ...
        'Save Submission Draft','Save','Cancel','Cancel');
    if ~strcmp(answer,'Save'), return; end
end
directory = fileparts(destination);
if ~isfolder(directory), mkdir(directory); end
% Check physical links after creation as well as lexical path normalization.
realDirectory = WorkflowSupportInternal.LocalRuntime.realPath(directory);
if ~strcmpi(realDirectory,directory)
    error('Submission:RedirectedPath','Submission folder must not be linked or redirected.');
end
info.SavedUTC = string(datetime('now','TimeZone','UTC'));
temporary = string(tempname(directory))+".json";
temporaryCleaner = onCleanup(@() removeTemporary(temporary));
fid = fopen(temporary,'w','n','UTF-8');
if fid<0, error('Submission:WriteFailed','Cannot create the staged draft.'); end
closer = onCleanup(@() fclose(fid));
fprintf(fid,'%s\n',jsonencode(info,PrettyPrint=true));
clear closer
WorkflowSupportInternal.normalizeSubmissionInfo(jsondecode(fileread(temporary)));
if isfile(destination)
    latest = WorkflowSupportInternal.packageFileInfo(root,relative);
    if strlength(observedSHA256)==0 || latest.SHA256~=observedSHA256
        error('Submission:DraftChanged','The draft changed while saving. Reload it before saving.');
    end
elseif strlength(observedSHA256)>0
    error('Submission:DraftChanged','The draft was removed while saving. Reload it before saving.');
end
if isfile(destination)
    % Keep one previous draft for recovery; it is never included in a package.
    [~,name] = fileparts(relative);
    recoveryRelative = "Submission/"+name+".previous.json";
    recovery = fullfile(root,recoveryRelative);
    if isfile(recovery), WorkflowSupportInternal.packageRelativeFile(root,recoveryRelative); end
    copyfile(destination,recovery);
end
[ok,message] = movefile(temporary,destination,'f');
if ~ok, error('Submission:WriteFailed','Draft was not published: %s',message); end
file = relative;
end

function removeTemporary(file)
if isfile(file), delete(file); end
end
