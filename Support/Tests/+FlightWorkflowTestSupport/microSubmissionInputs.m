function [inputs, loading] = microSubmissionInputs
%MICROSUBMISSIONINPUTS Illustrative Micro inputs, not measured aircraft data.
% One 0.25 kg Waffle and 1 kg internal payload. Full loaded mass properties
% below are a declared numerical example, not inferred from article type.
inputs = struct('InternalPayloadMass_kg',1,'DragArticleCount',1, ...
    'Article1Type',"Waffle",'Article1Mass_kg',0.25);
loading = struct('Mode',"Team supplied",'CGBody_m',[0.205 0 0.004], ...
    'Inertia_kgm2',[0.03 0 0.0007;0 0.09 0;0.0007 0 0.11]);
end
