% Try java.lang.String('') first; offer OpenJDK in Add-Ons if initialization fails.
% Installation requires MATLAB's prompts. Mode="install" retries after install.
checkProjectDependencies(Mode="startup");
if ~batchStartupOptionUsed
    open(fullfile(currentProject().RootFolder,'Overview.mlx')) % Independent of current folder.
end
