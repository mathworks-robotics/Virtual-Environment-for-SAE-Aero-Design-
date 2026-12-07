function value = aircraftConfigurationSession(action, configuration)
%AIRCRAFTCONFIGURATIONSESSION Selected configuration, memory only, per project.
arguments
    action {mustBeTextScalar,mustBeMember(action,["get","set","clear"])}
    configuration (1,1) struct = struct
end
root=WorkflowSupportInternal.packageProjectRoot;
persistent selected selectedRoot
if isempty(selectedRoot) || ~strcmpi(selectedRoot,root)
    selected=struct; selectedRoot=root;
end
switch string(action)
    case "set", selected=configuration;
    case "clear", selected=struct;
end
value=selected;
end
