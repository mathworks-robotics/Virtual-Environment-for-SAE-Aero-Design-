function file = configurationSourceFile(root,file)
% Restrict explicit setup attachments; never admit excluded local directories.
file=WorkflowSupportInternal.packageRelativeFile(root,file);
parts=split(lower(file),'/');
forbidden=["evaluator","cad","work","work_mw","parkedwork","parking lot","publication", ...
    "results","results_1","submission",".git",".agents",".codex"];
[~,~,extension]=fileparts(file);
if any(ismember(parts,forbidden)) || ...
        ~ismember(lower(extension),[".mlx",".m",".xlsx",".xls",".csv",".txt",".out",".dat"])
    error('AircraftConfiguration:SourceNotAllowed','This file is not an allowed setup attachment: %s',file);
end
end
