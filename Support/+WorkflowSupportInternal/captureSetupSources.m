function source = captureSetupSources(workflow,setupFile,inputFiles)
%captureSetupSources - Capture source identity without a configuration record
%   SOURCE = captureSetupSources(WORKFLOW,setupFile,inputFiles) resolves and
%   hashes the saved script and its declared inputs. No IDs or files created.

root=WorkflowSupportInternal.packageProjectRoot;
if workflow=="Excel", setup="SETUP/setupData_Excel_Template.mlx";
else, setup="SETUP/setupData_DATCOM.mlx"; end
if strlength(string(setupFile))>0
    setup=submissionRelativePath(setupFile);
    [~,~,extension]=fileparts(setup);
    if ~ismember(lower(extension),[".m",".mlx"])
        error('AircraftSetup:NotScript','SetupFile must reference a saved MATLAB script.');
    end
end
paths=unique([setup;string(inputFiles(:))],'stable');
for index=1:numel(paths)
    paths(index)=WorkflowSupportInternal.configurationSourceFile(root,paths(index));
end
identity=WorkflowSupportInternal.configurationSourceIdentity(root,paths);
source=struct('SetupFile',setup,'SourceFiles', ...
    WorkflowSupportInternal.packageFileInfo(root,paths),'SourceIdentity',identity);
end
