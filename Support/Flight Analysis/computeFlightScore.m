function scoring = computeFlightScore( ...
        competition, flightCriteriaPassed, context)
%COMPUTEFLIGHTSCORE Compute an official single-flight score candidate.
%
% scoring = computeFlightScore(competition, flightCriteriaPassed, context)
% supports SAE Aero Design 2027 Regular and Micro classes. Every call
% represents one flight; no multi-flight aggregation is performed.

arguments
    competition (1,1) struct
    flightCriteriaPassed (1,1) logical = true
    context (1,1) struct = struct
end

allRules = aeroRules2027();
[competitionName, competitionClass] = competitionSelection( ...
    competition, allRules);

scoring.Competition = competitionName;
scoring.CompetitionClass = competitionClass;
scoring.RuleVersion = "";
scoring.Implemented = false;
scoring.InputsAvailable = false;
scoring.PayloadConfigurationValid = false;
scoring.PayloadMassConsistent = NaN;
scoring.FlightCriteriaPassed = flightCriteriaPassed;
scoring.EligibleForScore = false;
scoring.RawFlightScore = NaN;
scoring.ValidatedFlightScore = NaN;
scoring.PredictionBonusCandidate = NaN;
scoring.Formula = "";
scoring.Message = "";

scoring.RuleVersion = allRules.Version;
switch competitionClass
    case "Regular"
        scoring = regularScore( ...
            scoring, competition, flightCriteriaPassed, context, ...
            allRules.Regular, allRules.Conversion, allRules.General);
    case "Micro"
        scoring = microScore( ...
            scoring, competition, flightCriteriaPassed, context, ...
            allRules.Micro, allRules.Conversion, allRules.General);
    otherwise
        scoring.Message = ...
            "Advanced Class mission scoring is deferred until delivery, " + ...
            "capture, autonomy, and payload-event data are available.";
end
end

function scoring = regularScore( ...
        scoring, competition, flightCriteriaPassed, context, ...
        rules, conversion, generalRules)
[emptyMasses, emptyAvailable] = numericVectorPath( ...
    competition, "Payload.EmptyBottleMasses_kg");
[filledMasses, filledAvailable] = numericVectorPath( ...
    competition, "Payload.FilledBottleMasses_kg");

inputSource = "Payload mass vectors";
if emptyAvailable && filledAvailable
    emptyBottleCount = numel(emptyMasses);
    filledBottleCount = numel(filledMasses);
    scoring.InputsAvailable = true;
    massesValid = all(emptyMasses > ...
        rules.EmptyBottleWeightMin_lb * conversion.LbToKg & ...
        emptyMasses < ...
        rules.EmptyBottleWeightMax_lb * conversion.LbToKg) && ...
        all(filledMasses >= ...
        rules.FilledBottleWeightMin_lb * conversion.LbToKg);
    totalPayloadMass = sum(emptyMasses) + sum(filledMasses);
    scoring.PayloadMassConsistent = payloadMassConsistency( ...
        context, totalPayloadMass, generalRules);
    scoring.PayloadConfigurationValid = massesValid && ...
        emptyBottleCount + filledBottleCount >= rules.PayloadCountMin && ...
        logicalOrUnknown(scoring.PayloadMassConsistent);
else
    [emptyBottleCount, emptyCountAvailable] = numericScalarPath( ...
        competition, "EmptyBottleCount");
    [filledBottleCount, filledCountAvailable] = numericScalarPath( ...
        competition, "FilledBottleCount");
    legacyCountsValid = emptyCountAvailable && filledCountAvailable && ...
        validCount(emptyBottleCount) && validCount(filledBottleCount);
    if legacyCountsValid
        inputSource = "Legacy count-only configuration";
        scoring.InputsAvailable = true;
        scoring.PayloadConfigurationValid = ...
            emptyBottleCount + filledBottleCount >= ...
            rules.PayloadCountMin;
    else
        emptyBottleCount = NaN;
        filledBottleCount = NaN;
    end
end

scoring.Implemented = true;
scoring.InputSource = inputSource;
scoring.EmptyBottleCount = emptyBottleCount;
scoring.FilledBottleCount = filledBottleCount;
scoring.Formula = "FS = 3*EB + 11*FB";
scoring.MeasuredCriteriaPassed = flightCriteriaPassed;
scoring.TakeoffLimit_m = ...
    rules.TakeoffDistanceMax_ft * conversion.FtToM;
scoring.UnverifiedRequirements = strings(0, 1);

if scoring.InputsAvailable
    scoring.RawFlightScore = ...
        rules.Scoring.EmptyBottlePoints * emptyBottleCount + ...
        rules.Scoring.FilledBottlePoints * filledBottleCount;
    scoring.PayloadScore = scoring.RawFlightScore;
    scoring.EligibleForScore = ...
        flightCriteriaPassed && scoring.PayloadConfigurationValid;
    if scoring.EligibleForScore
        scoring.ValidatedFlightScore = scoring.RawFlightScore;
    else
        scoring.ValidatedFlightScore = 0;
    end
    scoring.ProvisionalFlightScore = scoring.ValidatedFlightScore;
else
    scoring.PayloadScore = NaN;
    scoring.ProvisionalFlightScore = NaN;
end

predictedScore = predictedRegularScore(competition);
scoring.PredictedMaximumFlightScore = predictedScore;
if scoring.EligibleForScore && isfinite(predictedScore)
    scoring.PredictionBonusCandidate = max( ...
        rules.Scoring.PredictionBonusMax - ...
        (scoring.RawFlightScore - predictedScore)^2, 0);
end
scoring.PredictionBonus = scoring.PredictionBonusCandidate;

if ~scoring.InputsAvailable
    scoring.Message = ...
        "Regular scoring requires empty and filled bottle mass vectors.";
elseif ~scoring.PayloadConfigurationValid
    scoring.Message = ...
        "The Regular payload configuration does not satisfy all payload " + ...
        "rules or the configured total payload mass.";
elseif ~flightCriteriaPassed
    scoring.Message = ...
        "The measured flight-rule checks did not all pass.";
end
end

function scoring = microScore( ...
        scoring, competition, flightCriteriaPassed, context, ...
        rules, conversion, generalRules)
[internalMass, internalAvailable] = numericScalarPath( ...
    competition, "Payload.InternalPayloadMass_kg");
[articleTypes, typesAvailable] = stringVectorPath( ...
    competition, "Payload.DragArticleTypes");
[articleMasses, massesAvailable] = numericVectorPath( ...
    competition, "Payload.DragArticleMasses_kg");

[canonicalTypes, typeKeys, typesValid] = canonicalArticleTypes( ...
    articleTypes, rules);
articleCount = numel(articleTypes);
countValid = typesAvailable && ...
    articleCount >= rules.PayloadCountMin && ...
    articleCount <= rules.PayloadCountMax;
vectorsAligned = typesAvailable && massesAvailable && ...
    articleCount == numel(articleMasses);
minimumMassesValid = false;
if vectorsAligned && typesValid
    minimumMasses = zeros(size(articleMasses));
    for articleIndex = 1:articleCount
        minimumMasses(articleIndex) = ...
            rules.DragArticleMinWeight_lb.(char(typeKeys(articleIndex))) * ...
            conversion.LbToKg;
    end
    minimumMassesValid = all(articleMasses >= minimumMasses);
end

scoring.Implemented = true;
scoring.InputsAvailable = internalAvailable && typesAvailable && ...
    massesAvailable;
scoring.InternalPayloadMass_kg = internalMass;
scoring.InternalPayloadWeight_lb = internalMass / conversion.LbToKg;
scoring.DragArticleTypes = canonicalTypes;
scoring.DragArticleMasses_kg = articleMasses;
scoring.DragArticleCount = articleCount;
scoring.Formula = "FS = 1.25*W_internal_lb*N";
scoring.MeasuredCriteriaPassed = flightCriteriaPassed;

if scoring.InputsAvailable && internalMass >= 0 && vectorsAligned
    configuredPayloadMass = internalMass + sum(articleMasses);
    scoring.PayloadMassConsistent = payloadMassConsistency( ...
        context, configuredPayloadMass, generalRules);
end
scoring.PayloadConfigurationValid = scoring.InputsAvailable && ...
    internalMass >= 0 && countValid && typesValid && vectorsAligned && ...
    minimumMassesValid && logicalOrUnknown( ...
    scoring.PayloadMassConsistent);

if internalAvailable && typesAvailable && countValid
    scoring.RawFlightScore = rules.Scoring.Multiplier * ...
        (internalMass / conversion.LbToKg) * articleCount;
    scoring.PayloadScore = scoring.RawFlightScore;
    scoring.EligibleForScore = ...
        flightCriteriaPassed && scoring.PayloadConfigurationValid;
    if scoring.EligibleForScore
        scoring.ValidatedFlightScore = scoring.RawFlightScore;
    else
        scoring.ValidatedFlightScore = 0;
    end
    scoring.ProvisionalFlightScore = scoring.ValidatedFlightScore;
else
    scoring.PayloadScore = NaN;
    scoring.ProvisionalFlightScore = NaN;
end

if ~scoring.InputsAvailable
    scoring.Message = ...
        "Micro scoring requires internal payload mass, drag-article " + ...
        "types, and drag-article masses.";
elseif ~scoring.PayloadConfigurationValid
    scoring.Message = ...
        "The Micro payload configuration does not satisfy all payload " + ...
        "rules or the configured total payload mass.";
elseif ~flightCriteriaPassed
    scoring.Message = ...
        "The measured flight-rule checks did not all pass.";
end
end

function [name, className] = competitionSelection(competition, rules)
if ~isfield(competition, 'Name')
    error('FlightAnalysis:MissingCompetition', ...
        'competition.Name is required.');
end
name = upper(strtrim(string(competition.Name)));
if ~isscalar(name) || ismissing(name) || ...
        ~isequal(name, rules.Competition)
    error('FlightAnalysis:InvalidCompetition', ...
        'This project supports SAE AERO DESIGN only.');
end

if ~isfield(competition, 'Year') || ...
        ~isnumeric(competition.Year) || ...
        ~isscalar(competition.Year) || ...
        ~isfinite(competition.Year) || competition.Year ~= 2027
    error('FlightAnalysis:UnsupportedRuleYear', ...
        'Only SAE AERO DESIGN 2027 scoring rules are available.');
end
if ~isfield(competition, 'Class')
    error('FlightAnalysis:MissingCompetitionClass', ...
        'competition.Class is required.');
end
requestedClass = string(competition.Class);
classIndex = find(strcmpi(strtrim(requestedClass), rules.Classes), 1);
if ~isscalar(requestedClass) || isempty(classIndex)
    error('FlightAnalysis:InvalidCompetitionClass', ...
        'SAE Aero Design Class must be Regular, Advanced, or Micro.');
end
className = rules.Classes(classIndex);
end

function value = predictedRegularScore(competition)
[value, available] = numericScalarPath( ...
    competition, "Scoring.PredictedMaximumFlightScore");
if ~available
    [value, available] = numericScalarPath( ...
        competition, "PredictedMaximumFlightScore");
end
if ~available || value < 0
    value = NaN;
end
end

function consistency = payloadMassConsistency( ...
        context, configuredPayloadMass, generalRules)
[modelPayloadMass, available] = numericScalarPath( ...
    context, "PayloadMass_kg");
if ~available
    consistency = NaN;
    return;
end
consistency = abs(modelPayloadMass - configuredPayloadMass) <= ...
    generalRules.PayloadMassConsistencyTolerance_kg;
end

function tf = logicalOrUnknown(value)
tf = (islogical(value) && isscalar(value) && value) || ...
    (isnumeric(value) && isscalar(value) && isnan(value));
end

function tf = validCount(value)
tf = isfinite(value) && value >= 0 && value == fix(value);
end

function [canonical, keys, valid] = canonicalArticleTypes(values, rules)
canonical = strings(size(values));
keys = strings(size(values));
valid = true;
allowedKeys = string(fieldnames(rules.DragArticleMinWeight_lb));
allowedLabels = regexprep(allowedKeys, ...
    "([a-z])([A-Z])", "$1 $2");
for valueIndex = 1:numel(values)
    compactValue = regexprep(lower(strip(values(valueIndex))), ...
        "[^a-z]", "");
    keyIndex = find(lower(allowedKeys) == compactValue, 1);
    if isempty(keyIndex)
        valid = false;
        canonical(valueIndex) = values(valueIndex);
        keys(valueIndex) = "";
    else
        canonical(valueIndex) = allowedLabels(keyIndex);
        keys(valueIndex) = allowedKeys(keyIndex);
    end
end
valid = valid && all(~ismissing(values)) && ...
    all(strlength(strip(values)) > 0);
end

function [value, available] = numericScalarPath(data, path)
[value, present] = valuePath(data, path);
available = present && isnumeric(value) && isscalar(value) && ...
    isreal(value) && isfinite(value);
if available
    value = double(value);
else
    value = NaN;
end
end

function [value, available] = numericVectorPath(data, path)
[value, present] = valuePath(data, path);
available = present && isnumeric(value) && ...
    (isempty(value) || isvector(value)) && ...
    isreal(value) && all(isfinite(value));
if available
    value = double(value(:)).';
else
    value = zeros(1, 0);
end
end

function [value, available] = stringVectorPath(data, path)
[value, present] = valuePath(data, path);
available = present && (isstring(value) || ischar(value) || ...
    iscellstr(value)) && (isempty(value) || isvector(value));
if available
    if ischar(value)
        value = string(value);
    else
        value = string(value(:)).';
    end
    available = all(~ismissing(value)) && ...
        all(strlength(strip(value)) > 0);
end
if ~available
    value = strings(1, 0);
end
end

function [value, available] = valuePath(data, path)
value = data;
available = isstruct(value) && isscalar(value);
parts = split(string(path), ".");
for partIndex = 1:numel(parts)
    fieldName = char(parts(partIndex));
    if ~available || ~isfield(value, fieldName)
        value = [];
        available = false;
        return;
    end
    value = value.(fieldName);
    if partIndex < numel(parts)
        available = isstruct(value) && isscalar(value);
    end
end
end
