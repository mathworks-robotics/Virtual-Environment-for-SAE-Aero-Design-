function value = aircraftSetupSession(action, provenance)
%AIRCRAFTSETUPSESSION In-memory provenance of the last completed setup.
% Beginning a new setup invalidates the previous selection, even if setup fails.
arguments
    action {mustBeTextScalar,mustBeMember(action,["get","set","clear","begin"])}
    provenance (1,1) struct = struct
end
root = submissionProjectRoot;
persistent selected selectedRoot
if isempty(selectedRoot) || ~strcmpi(selectedRoot,root)
    selected = struct; selectedRoot = root;
end
switch string(action)
    case "begin"
        selected = struct('Pending',true);
        aircraftConfigurationSession('clear');
    case "set", selected = provenance;
    case "clear"
        selected = struct;
        aircraftConfigurationSession('clear');
end
value = selected;
end
