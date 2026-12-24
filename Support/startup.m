% A temporary packaging copy needs no software, runtime or Overview setup.
if isappdata(groot,'VirtualEnvironmentPackaging'), return; end
% Git does not retain empty working folders. Recreate the project skeleton.
ensureWorkspaceFolders;
% Initialize existing Java, or install missing OpenJDK automatically on Windows.
% Windows may request permission. Mode="install" retries failed setup.
checkProjectDependencies(Mode="startup");
% Missing Windows scene payload is downloaded/verified without running installers.
checkFlightHudRuntime(Mode="startup");
if ~batchStartupOptionUsed
    open(fullfile(currentProject().RootFolder,'Overview.mlx')) % Independent of current folder.
end

function ensureWorkspaceFolders
root = currentProject().RootFolder;
folders = projectWorkspaceFolders;
for folder = folders.'
    destination = fullfile(root,folder);
    if ~isfolder(destination), mkdir(destination); end
end
end
