function hash = submissionFileHash(file)
%SUBMISSIONFILEHASH Identity for detecting edits to an explicitly saved draft.
arguments
    file {mustBeTextScalar}
end
entry = WorkflowSupportInternal.packageFileInfo(WorkflowSupportInternal.packageProjectRoot,submissionRelativePath(file));
hash = entry.SHA256;
end
