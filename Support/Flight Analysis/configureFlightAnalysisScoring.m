function scoring = configureFlightAnalysisScoring( ...
        emptyBottleCount, filledBottleCount, predictedScore)
%CONFIGUREFLIGHTANALYSISSCORING Set 2027 Regular Class scoring inputs.
%
% configureFlightAnalysisScoring(EB, FB, PS) stores the inputs for the
% single flight represented by the next simulation. Call with no inputs to
% enter the values in a dialog.

if nargin == 0
    answers = inputdlg({ ...
        'Empty bottle count (EB):', ...
        'Filled bottle count (FB):', ...
        'Predicted flight score (PS, optional):'}, ...
        '2027 Regular Class Single-Flight Scoring', 1, {'0', '0', ''});
    if isempty(answers)
        scoring = struct;
        return;
    end
    emptyBottleCount = str2double(answers{1});
    filledBottleCount = str2double(answers{2});
    predictedScore = optionalScalar(answers{3});
elseif nargin < 2
    error('FlightAnalysis:MissingBottleCounts', ...
        'Provide both empty and filled bottle counts.');
else
    if nargin < 3 || isempty(predictedScore)
        predictedScore = NaN;
    end
end

validateattributes(emptyBottleCount, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'nonnegative'}, ...
    mfilename, 'emptyBottleCount');
validateattributes(filledBottleCount, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer', 'nonnegative'}, ...
    mfilename, 'filledBottleCount');
if ~isnan(predictedScore)
    validateattributes(predictedScore, {'numeric'}, ...
        {'real', 'finite', 'scalar', 'nonnegative'}, ...
        mfilename, 'predictedScore');
end

scoring.EmptyBottleCount = double(emptyBottleCount);
scoring.FilledBottleCount = double(filledBottleCount);
scoring.PredictedMaximumFlightScore = double(predictedScore);
simulation=struct;
if evalin('base','exist(''simulation'',''var'')'), simulation=evalin('base','simulation'); end
simulation.Analysis.LegacyScoring=scoring;
assignin('base','simulation',simulation);

fprintf('Single-flight scoring configured: EB=%d, FB=%d, PS=%s.\n', ...
    scoring.EmptyBottleCount, scoring.FilledBottleCount, ...
    formattedOptionalNumber(scoring.PredictedMaximumFlightScore));
end

function value = optionalScalar(text)
if strlength(strtrim(string(text))) == 0
    value = NaN;
else
    value = str2double(text);
end
end

function text = formattedOptionalNumber(value)
if isnan(value)
    text = 'not set';
else
    text = sprintf('%.3g', value);
end
end
