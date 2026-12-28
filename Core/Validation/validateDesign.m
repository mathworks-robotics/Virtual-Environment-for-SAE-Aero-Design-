function report = validateDesign(geometry, initial, propulsionData, aeroData, competition)
%VALIDATEDESIGN Run SAE Aero Design preflight checks for the selected class.
% Team identity is collected during submission, not required for validation.
% Flight checks remain in post-flight analysis.
arguments
    geometry (1,1) struct
    initial (1,1) struct
    propulsionData (1,1) struct
    aeroData (1,1) struct
    competition (1,1) struct
end
if ~isfield(competition,'Name')
    error('validateDesign:MissingCompetition','competition.Name is required.');
end
name = upper(strip(string(competition.Name)));
if ~isscalar(name) || ismissing(name) || name~="SAE AERO DESIGN"
    error('validateDesign:InvalidCompetition', ...
        'This project supports SAE AERO DESIGN only.');
end
report = WorkflowSupportInternal.validateSAE2027Design( ...
    geometry,initial,propulsionData,aeroData,competition);
end
