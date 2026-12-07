function reference = aircraftSetupReference(configuration)
%AIRCRAFTSETUPREFERENCE Portable setup/model declaration for a submission.
% The project model is fixed; no separate per-flight models are created.
arguments
    configuration (1,1) struct = struct
end
reference=struct('Workflow',"",'File',"",'InputFiles',strings(0,1), ...
    'ModelFile',"Simulation/FlightSimualtion.slx",'Subsystem',"Aircraft Dynamics");
if isempty(fieldnames(configuration)), return; end
reference.Workflow=string(configuration.SetupWorkflow);
if isfield(configuration,'SetupFile')
    reference.File=string(configuration.SetupFile);
elseif reference.Workflow=="Excel"
    reference.File="SETUP/setupData_Excel_Template.mlx";
else
    reference.File="SETUP/setupData_DATCOM.mlx";
end
paths=string(configuration.SourceFiles.Path);
validationPages=["SETUP/validateAircraftDesign.mlx", ...
    "SETUP/validateSAEAeroDesign.mlx","Validation/validateSAEAeroDesign.mlx"];
reference.InputFiles=paths(paths~=reference.File & ~ismember(paths,validationPages));
end
