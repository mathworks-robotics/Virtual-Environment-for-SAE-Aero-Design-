function state = recordedModelSaveState(snapshot)
%RECORDEDMODELSAVESTATE Describe the save flag captured with this flight.
state = "Not recorded";
if ~isfield(snapshot,'Model') || ~isstruct(snapshot.Model) || ...
        ~isscalar(snapshot.Model) || ~isfield(snapshot.Model,'UnsavedChanges')
    return
end
flag = snapshot.Model.UnsavedChanges;
if isequal(flag,true)
    state = "Unsaved changes";
elseif isequal(flag,false)
    state = "No unsaved changes";
end
end
