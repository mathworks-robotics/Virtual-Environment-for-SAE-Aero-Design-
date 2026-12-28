function file = submissionDraftPath(file)
%SUBMISSIONDRAFTPATH Validate a project-relative existing or new draft path.
arguments
    file (1,1) string
end
root = WorkflowSupportInternal.packageProjectRoot;
if ismissing(file) || isempty(regexp(file,'^Submission/[A-Za-z0-9_-]+\.json$','once'))
    error('Submission:InvalidMetadataPath','Use a JSON draft directly inside Submission/.');
end
expected = fullfile(root,file);
actual = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(expected)));
if ~strcmpi(actual,expected)
    error('Submission:RedirectedPath','Submission draft destination must not be redirected.');
end
if isfolder(expected)
    error('Submission:InvalidMetadataPath','The draft path names a folder, not a JSON file.');
end
% Also check existing parents when the draft has not been created yet.
parent = fileparts(expected);
if isfolder(parent)
    realParent = WorkflowSupportInternal.LocalRuntime.realPath(parent);
    if ~strcmpi(realParent,parent)
        error('Submission:RedirectedPath','Submission folder must not be linked or redirected.');
    end
end
if isfile(expected), WorkflowSupportInternal.packageRelativeFile(root,file); end
end
