function info = loadSubmissionInfo(file)
%LOADSUBMISSIONINFO Read a local submission draft without applying setup data.
arguments
    file {mustBeTextScalar} = "Submission/submissionInfo.json"
end
root = WorkflowSupportInternal.packageProjectRoot;
file = WorkflowSupportInternal.packageRelativeFile(root,submissionDraftPath(string(file)));
if isempty(regexp(file,'^Submission/[A-Za-z0-9_-]+\.json$','once'))
    error('Submission:InvalidMetadataPath','Select a JSON draft directly inside Submission/.');
end
info = WorkflowSupportInternal.normalizeSubmissionInfo(jsondecode(fileread(fullfile(root,file))));
end
