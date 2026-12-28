function inputs = regularSubmissionInputs
%REGULARSUBMISSIONINPUTS Illustrative bottle loading for the Regular example.
% Counts and per-item masses are inputs; the existing class builder calculates
% the total. These are synthetic practice values, not a team's declaration.
inputs = struct('EmptyBottleCount',2,'EmptyBottleMass_kg',0.625, ...
    'FilledBottleCount',0,'FilledBottleMass_kg',2.0);
end
