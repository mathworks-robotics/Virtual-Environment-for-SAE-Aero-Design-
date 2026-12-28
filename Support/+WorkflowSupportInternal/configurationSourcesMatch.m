function [tf, current] = configurationSourcesMatch(root, snapshot)
% New records compare code/data identities; legacy records remain byte-strict.
paths = string(snapshot.SourceFiles.Path);
current = WorkflowSupportInternal.configurationSourceIdentity(root,paths);
if isfield(snapshot,'SourceIdentity')
    tf = isequal(current,snapshot.SourceIdentity);
else
    % Never invent a code identity for a file that changed since an old run.
    tf = isequal(WorkflowSupportInternal.packageFileInfo(root,paths),snapshot.SourceFiles);
end
end
