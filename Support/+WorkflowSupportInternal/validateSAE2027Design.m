function report = validateSAE2027Design( ...
        geometry, initial, propulsionData, aeroData, competition)
%VALIDATEDESIGN Validate pre-simulation aircraft design data.
%
% report = validateDesign(geometry, initial, propulsionData, aeroData, ...
%     competition)
%
% competition.Name must be "SAE AERO DESIGN".
% For SAE Aero Design, competition.Year must be 2027 and
% competition.Class must be "Regular", "Advanced", or "Micro".
%
% Physical inspection and competition-history checks are outside this
% repository's scope. Flight rules are validated from post-simulation data
% by the analysis workflow.

arguments
    geometry (1,1) struct
    initial (1,1) struct
    propulsionData (1,1) struct
    aeroData (1,1) struct
    competition (1,1) struct
end

profile = resolveCompetition(competition);
report = initializeReport(profile);

allRules = aeroRules2027();
rules = allRules.(profile.Class);
conversion = allRules.Conversion;
report.Timing = timingMetadata(rules);

fprintf('\n=======================================================\n');
fprintf('  SAE AERO DESIGN %d - %s DESIGN VALIDATION\n', ...
    profile.Year, upper(char(profile.Class)));
fprintf('=======================================================\n\n');

report = addDesignChecks( ...
    report, geometry, initial, propulsionData, rules, conversion);
report = addPayloadChecks( ...
    report, initial, competition, rules, conversion, allRules.General);
report = addEngineeringAdvisories( ...
    report, geometry, initial, propulsionData, aeroData);
report = finalizeReport(report);
displayValidationResults(report);
end

function profile = resolveCompetition(competition)
if ~isfield(competition, 'Name')
    error('validateDesign:MissingCompetition', ...
        'competition.Name is required.');
end

name = upper(strtrim(string(competition.Name)));
if ~isscalar(name) || ismissing(name)
    error('validateDesign:InvalidCompetition', ...
        'competition.Name must be a scalar string.');
end
allowedCompetitions = "SAE AERO DESIGN";
if ~ismember(name, allowedCompetitions)
    error('validateDesign:InvalidCompetition', ...
        'competition.Name must be "SAE AERO DESIGN".');
end

profile.Name = name;
profile.Year = NaN;
profile.Class = "";

if ~isfield(competition, 'Year')
    error('validateDesign:MissingRuleYear', ...
        'competition.Year is required for SAE AERO DESIGN.');
end
validateattributes(competition.Year, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'integer'}, mfilename, ...
    'competition.Year');
if competition.Year ~= 2027
    error('validateDesign:UnsupportedRuleYear', ...
        'Only SAE AERO DESIGN 2027 rules are available.');
end
if ~isfield(competition, 'Class')
    error('validateDesign:MissingClass', ...
        'competition.Class is required for SAE AERO DESIGN.');
end

allowedClasses = ["Regular", "Advanced", "Micro"];
className = string(competition.Class);
match = find(strcmpi(strtrim(className), allowedClasses), 1);
if ~isscalar(className) || isempty(match)
    error('validateDesign:InvalidClass', ...
        'competition.Class must be Regular, Advanced, or Micro.');
end
profile.Year = double(competition.Year);
profile.Class = allowedClasses(match);
end

function report = initializeReport(profile)
report.Competition = profile.Name;
report.CompetitionClass = profile.Class;
report.RuleVersion = "";
if profile.Name == "SAE AERO DESIGN"
    report.RuleVersion = string(profile.Year) + ".0";
end
report.RuleChecks = emptyRuleCheckTable();
report.PassedChecks = emptyRuleCheckTable();
report.FailedChecks = emptyRuleCheckTable();
report.EvidenceRequired = emptyRuleCheckTable();
report.Advisories = strings(0, 1);
report.ValidationMessage = "";
report.Timing = emptyTimingMetadata;
report.violations = {};
report.warnings = {};
report.AutomatedPassed = false;
report.Complete = false;
report.OverallStatus = "NotEvaluated";
report.passed = false;
report.performance = struct;
end

function timing = emptyTimingMetadata()
timing.Available = false;
timing.TakeoffWindowMax_s = NaN;
timing.MissionTimeMax_s = NaN;
timing.MissionTimeBound = "";
timing.MissionTimeIsProjectDefault = false;
end

function timing = timingMetadata(rules)
timing.Available = true;
timing.TakeoffWindowMax_s = rules.TakeoffWindowMax_s;
timing.MissionTimeMax_s = rules.MissionTimeMax_s;
timing.MissionTimeBound = "<";
timing.MissionTimeIsProjectDefault = ...
    rules.MissionTimeIsProjectDefault;
end

function report = addDesignChecks( ...
        report, geometry, initial, propulsionData, rules, conversion)
classCode = extract(report.CompetitionClass, 1);
classRuleRef = classReference(report.CompetitionClass);

[value, available] = numericPath(geometry, "Span");
report = addNumericRule(report, "SAE-" + classCode + "-SPAN-MIN", ...
    "Wingspan minimum", "Design", "Gate", value, available, "m", ...
    rules.WingspanMinBound, rules.WingspanMin_in * conversion.InToM, ...
    dualUnitLimit(rules.WingspanMinBound, ...
    rules.WingspanMin_in * conversion.InToM, "m", ...
    rules.WingspanMin_in, "in"), ...
    classRuleRef, "NeedsInput");
report = addNumericRule(report, "SAE-" + classCode + "-SPAN-MAX", ...
    "Wingspan maximum", "Design", "Gate", value, available, "m", ...
    rules.WingspanMaxBound, rules.WingspanMax_in * conversion.InToM, ...
    dualUnitLimit(rules.WingspanMaxBound, ...
    rules.WingspanMax_in * conversion.InToM, "m", ...
    rules.WingspanMax_in, "in"), ...
    classRuleRef, "NeedsInput");

if rules.WingChordMin_in > 0
    [value, available] = numericPath(geometry, "MAC");
    report = addNumericRule(report, "SAE-R-CHORD-MIN", ...
        "Wing chord minimum", "Design", "Gate", value, available, "m", ...
        ">", rules.WingChordMin_in * conversion.InToM, ...
        dualUnitLimit(">", rules.WingChordMin_in * conversion.InToM, ...
        "m", rules.WingChordMin_in, "in"), "7.1", "NeedsInput");
end

if isfinite(rules.BodyLengthMax_in)
    [value, available] = numericPath(geometry, "Length");
    report = addNumericRule(report, "SAE-R-LENGTH-MAX", ...
        "Body-axis length maximum", "Design", "Gate", value, ...
        available, "m", "<", ...
        rules.BodyLengthMax_in * conversion.InToM, ...
        dualUnitLimit("<", rules.BodyLengthMax_in * conversion.InToM, ...
        "m", rules.BodyLengthMax_in, "in"), "7.1", "NeedsInput");
end

[value, available] = numericPath(initial, "Mass.GrossTO");
report = addNumericRule(report, "SAE-GEN-GTOW-MAX", ...
    "Gross takeoff mass maximum", "Design", "Indirect", value, ...
    available, "kg", "<=", rules.GrossMassMax_lb * conversion.LbToKg, ...
    dualUnitLimit("<=", rules.GrossMassMax_lb * conversion.LbToKg, ...
    "kg", rules.GrossMassMax_lb, "lb"), ...
    grossMassReference(report.CompetitionClass), "NeedsInput");

[motorCount, motorAvailable] = numericPath(propulsionData, "motorCount");
report = addNumericRule(report, "SAE-" + classCode + "-MOTOR-COUNT", ...
    "Motor count", "Design", "Indirect", motorCount, motorAvailable, ...
    "count", "in set", rules.MotorSet, ...
    "in {" + strjoin(string(rules.MotorSet), ", ") + "}", ...
    propulsionReference(report.CompetitionClass), "NeedsInput");

[propellerCount, propellerAvailable] = ...
    numericPath(propulsionData, "propellerCount");
if report.CompetitionClass == "Regular"
    if motorAvailable
        propellerLimit = motorCount;
        propellerLimitText = sprintf('= motor count (%g)', motorCount);
    else
        propellerLimit = NaN;
        propellerLimitText = "= motor count";
        propellerAvailable = false;
    end
    propellerBound = "==";
else
    propellerLimit = [rules.PropellerCountMin, rules.PropellerCountMax];
    propellerBound = "rangeInclusive";
    propellerLimitText = sprintf('[%g, %g]', propellerLimit);
end
report = addNumericRule(report, "SAE-" + classCode + "-PROPELLER-COUNT", ...
    "Propeller count", "Design", "Indirect", propellerCount, ...
    propellerAvailable, "count", propellerBound, propellerLimit, ...
    propellerLimitText, propulsionReference(report.CompetitionClass), ...
    "NeedsInput");

if report.CompetitionClass == "Regular"
    [value, available] = ...
        numericPath(propulsionData, "motorToPropRPMRatio");
    report = addNumericRule(report, "SAE-R-RPM-RATIO", ...
        "Motor-to-propeller RPM ratio", "Design", "Indirect", ...
        value, available, "ratio", "==", rules.MotorToPropRPMRatio, ...
        "= 1:1", "7.3", "NeedsInput");
end

[batteryCells, batteryCellsAvailable] = ...
    numericPath(propulsionData, "batteryCells");
report = addNumericRule(report, "SAE-" + classCode + "-BATTERY-CELLS", ...
    "Battery cell count", "Design", "Indirect", batteryCells, ...
    batteryCellsAvailable, "count", "==", rules.BatteryCells, ...
    sprintf('= %d', rules.BatteryCells), ...
    propulsionReference(report.CompetitionClass), "NeedsInput");

[value, available] = deal(NaN, false);
if batteryCellsAvailable
    value = batteryCells * 3.7;
    available = true;
end
report = addNumericRule(report, "SAE-" + classCode + "-BATTERY-VOLTAGE", ...
    "Battery nominal voltage", "Design", "Indirect", value, ...
    available, "V", "==", rules.BatteryNominalVoltage_V, ...
    sprintf('= %.1f V', rules.BatteryNominalVoltage_V), ...
    propulsionReference(report.CompetitionClass), "NeedsInput");

[capacityMah, available] = ...
    numericPath(propulsionData, "batteryCapacity_mAh");
capacityC = capacityMah * conversion.MAhToC;
report = addNumericRule(report, "SAE-" + classCode + "-BATTERY-CAPACITY", ...
    "Battery capacity maximum", "Design", "Indirect", capacityC, ...
    available, "C", "<=", ...
    rules.BatteryCapacityMax_mAh * conversion.MAhToC, ...
    dualUnitLimit("<=", ...
    rules.BatteryCapacityMax_mAh * conversion.MAhToC, "C", ...
    rules.BatteryCapacityMax_mAh, "mAh"), ...
    propulsionReference(report.CompetitionClass), "NeedsInput");
report = addNumericRule(report, ...
    "SAE-" + classCode + "-BATTERY-CAPACITY-MIN", ...
    "Battery capacity minimum", "Design", "Indirect", capacityC, ...
    available, "C", ">=", ...
    rules.BatteryCapacityMin_mAh * conversion.MAhToC, ...
    dualUnitLimit(">=", ...
    rules.BatteryCapacityMin_mAh * conversion.MAhToC, "C", ...
    rules.BatteryCapacityMin_mAh, "mAh"), ...
    propulsionReference(report.CompetitionClass), "NeedsInput");

[radius, radiusAvailable] = numericPath(geometry, "PropRadius_m");
diameter = 2 * radius;
report = addNumericRule(report, ...
    "SAE-" + classCode + "-PROP-DIAMETER-MIN", ...
    "Propeller diameter minimum", "Design", "Indirect", diameter, ...
    radiusAvailable, "m", ">=", ...
    rules.PropellerDiameterMin_in * conversion.InToM, ...
    dualUnitLimit(">=", ...
    rules.PropellerDiameterMin_in * conversion.InToM, "m", ...
    rules.PropellerDiameterMin_in, "in"), ...
    propulsionReference(report.CompetitionClass), "NeedsInput");
diameterLimitIn = propellerDiameterLimit( ...
    rules, report.CompetitionClass, motorCount, motorAvailable);
if isfinite(diameterLimitIn)
    report = addNumericRule(report, ...
        "SAE-" + classCode + "-PROP-DIAMETER", ...
        "Propeller diameter maximum", "Design", "Indirect", diameter, ...
        radiusAvailable, "m", "<=", ...
        diameterLimitIn * conversion.InToM, ...
        dualUnitLimit("<=", diameterLimitIn * conversion.InToM, "m", ...
        diameterLimitIn, "in"), ...
        propulsionReference(report.CompetitionClass), "NeedsInput");
end
end

function report = addPayloadChecks( ...
        report, initial, competition, rules, conversion, generalRules)
switch report.CompetitionClass
    case "Regular"
        report = addRegularPayloadChecks( ...
            report, initial, competition, rules, conversion, ...
            generalRules);
    case "Micro"
        report = addMicroPayloadChecks( ...
            report, initial, competition, rules, conversion, ...
            generalRules);
end
end

function report = addRegularPayloadChecks( ...
        report, initial, competition, rules, conversion, generalRules)
[emptyMasses, emptyState] = numericVectorInput( ...
    competition, "Payload.EmptyBottleMasses_kg");
[filledMasses, filledState] = numericVectorInput( ...
    competition, "Payload.FilledBottleMasses_kg");

emptyMinimum = rules.EmptyBottleWeightMin_lb * conversion.LbToKg;
emptyMaximum = rules.EmptyBottleWeightMax_lb * conversion.LbToKg;
emptyLimit = sprintf('> %.6g kg (%g lb) and < %.6g kg (%g lb)', ...
    emptyMinimum, rules.EmptyBottleWeightMin_lb, ...
    emptyMaximum, rules.EmptyBottleWeightMax_lb);
report = addInputRule(report, "SAE-R-PAYLOAD-EMPTY-MASS", ...
    "Empty bottle masses", "Direct", emptyMasses, "kg", ...
    emptyLimit, "openRange", emptyState, ...
    all(emptyMasses > emptyMinimum & emptyMasses < emptyMaximum), ...
    "7.4", ...
    "Set competition.Payload.EmptyBottleMasses_kg to a numeric vector.", ...
    "Every empty bottle must satisfy the strict mass range.");

filledMinimum = rules.FilledBottleWeightMin_lb * conversion.LbToKg;
filledLimit = dualUnitLimit(">=", filledMinimum, "kg", ...
    rules.FilledBottleWeightMin_lb, "lb");
report = addInputRule(report, "SAE-R-PAYLOAD-FILLED-MASS", ...
    "Filled bottle masses", "Direct", filledMasses, "kg", ...
    filledLimit, ">=", filledState, ...
    all(filledMasses >= filledMinimum), "7.4", ...
    "Set competition.Payload.FilledBottleMasses_kg to a numeric vector.", ...
    "Every filled bottle must meet the minimum mass.");

combinedState = combineInputStates([emptyState, filledState]);
bottleCount = numel(emptyMasses) + numel(filledMasses);
report = addInputRule(report, "SAE-R-PAYLOAD-COUNT", ...
    "Bottle count for this flight", "Direct", bottleCount, "count", ...
    sprintf('>= %g', rules.PayloadCountMin), ">=", combinedState, ...
    bottleCount >= rules.PayloadCountMin, "7.4", ...
    "Provide both Regular bottle-mass vectors.", ...
    "At least one bottle must be carried on this flight.");

[modelPayloadMass, modelPayloadState] = numericScalarInput( ...
    initial, "Mass.Payload");
consistencyState = combineInputStates( ...
    [emptyState, filledState, modelPayloadState]);
configuredPayloadMass = sum(emptyMasses) + sum(filledMasses);
massTolerance = generalRules.PayloadMassConsistencyTolerance_kg;
massLimit = sprintf( ...
    '= bottle-mass sum within %.6g kg (%.6g lb)', ...
    massTolerance, massTolerance / conversion.LbToKg);
massValue = sprintf('initial %.6g; configured %.6g', ...
    modelPayloadMass, configuredPayloadMass);
report = addInputRule(report, "SAE-R-PAYLOAD-TOTAL", ...
    "Total payload mass consistency", "Indirect", massValue, "kg", ...
    massLimit, "approximatelyEqual", consistencyState, ...
    abs(modelPayloadMass - configuredPayloadMass) <= massTolerance, ...
    "Project data contract", ...
    "Provide both bottle-mass vectors and initial.Mass.Payload.", ...
    "initial.Mass.Payload must equal the sum of all bottle masses.");
end

function report = addMicroPayloadChecks( ...
        report, initial, competition, rules, conversion, generalRules)
[internalMass, internalState] = numericScalarInput( ...
    competition, "Payload.InternalPayloadMass_kg");
report = addInputRule(report, "SAE-M-PAYLOAD-INTERNAL-MASS", ...
    "Internal payload mass", "Direct", internalMass, "kg", ...
    ">= 0 kg (0 lb)", ">=", internalState, internalMass >= 0, ...
    "9.4/9.5", ...
    "Set competition.Payload.InternalPayloadMass_kg.", ...
    "Internal payload mass must be nonnegative.");

[articleTypes, typesState] = stringVectorInput( ...
    competition, "Payload.DragArticleTypes");
[canonicalTypes, typeKeys, typesValid] = ...
    canonicalArticleTypes(articleTypes, rules);
allowedTypes = strjoin(displayArticleTypes(rules), ", ");
report = addInputRule(report, "SAE-M-PAYLOAD-ARTICLE-TYPES", ...
    "Drag article types", "Direct", canonicalTypes, "", ...
    "one of: " + allowedTypes, "in set", typesState, typesValid, ...
    "9.3", ...
    "Set competition.Payload.DragArticleTypes to a string vector.", ...
    "Every drag article type must be one of the supported 2027 types.");

articleCount = numel(articleTypes);
report = addInputRule(report, "SAE-M-PAYLOAD-ARTICLE-COUNT", ...
    "Drag article count for this flight", "Direct", articleCount, ...
    "count", sprintf('[%g, %g]', rules.PayloadCountMin, ...
    rules.PayloadCountMax), "rangeInclusive", typesState, ...
    articleCount >= rules.PayloadCountMin && ...
    articleCount <= rules.PayloadCountMax, "9.3", ...
    "Provide the drag article type vector.", ...
    "Each flight must carry between one and three drag articles.");

[articleMasses, massesState] = numericVectorInput( ...
    competition, "Payload.DragArticleMasses_kg");
alignmentState = combineInputStates([typesState, massesState]);
vectorsAligned = numel(articleTypes) == numel(articleMasses);
report = addInputRule(report, "SAE-M-PAYLOAD-ARTICLE-MASS-COUNT", ...
    "Drag article mass entries", "Indirect", numel(articleMasses), ...
    "count", "= drag article count", "==", alignmentState, ...
    vectorsAligned, "9.3", ...
    "Provide one mass for every drag article type.", ...
    "DragArticleMasses_kg must have one entry per drag article.");

minimumMassesValid = false;
minimumMassLimit = ...
    "type-specific minimum in kg (source minimum in lb)";
if alignmentState == "Available" && typesValid && vectorsAligned
    minimumMasses = zeros(size(articleMasses));
    limitParts = strings(size(articleMasses));
    for articleIndex = 1:numel(articleMasses)
        minimumLb = ...
            rules.DragArticleMinWeight_lb.(char(typeKeys(articleIndex)));
        minimumKg = minimumLb * conversion.LbToKg;
        minimumMasses(articleIndex) = minimumKg;
        limitParts(articleIndex) = sprintf( ...
            '%s >= %.6g kg (%g lb)', canonicalTypes(articleIndex), ...
            minimumKg, minimumLb);
    end
    minimumMassesValid = all(articleMasses >= minimumMasses);
    minimumMassLimit = strjoin(limitParts, "; ");
elseif alignmentState == "Available" && ~typesValid
    alignmentState = "Invalid";
end
report = addInputRule(report, "SAE-M-PAYLOAD-ARTICLE-MASS", ...
    "Drag article minimum masses", "Indirect", articleMasses, "kg", ...
    minimumMassLimit, ">=", alignmentState, minimumMassesValid, ...
    "9.3", ...
    "Provide supported article types and one numeric mass per article.", ...
    "Every drag article must meet its type-specific minimum mass.");

[modelPayloadMass, modelPayloadState] = numericScalarInput( ...
    initial, "Mass.Payload");
consistencyState = combineInputStates( ...
    [internalState, massesState, modelPayloadState]);
configuredPayloadMass = internalMass + sum(articleMasses);
massTolerance = generalRules.PayloadMassConsistencyTolerance_kg;
massLimit = sprintf( ...
    '= internal plus article masses within %.6g kg (%.6g lb)', ...
    massTolerance, massTolerance / conversion.LbToKg);
massValue = sprintf('initial %.6g; configured %.6g', ...
    modelPayloadMass, configuredPayloadMass);
report = addInputRule(report, "SAE-M-PAYLOAD-TOTAL", ...
    "Total payload mass consistency", "Indirect", massValue, "kg", ...
    massLimit, "approximatelyEqual", consistencyState, ...
    abs(modelPayloadMass - configuredPayloadMass) <= massTolerance, ...
    "Project data contract", ...
    "Provide internal mass, drag article masses, and initial.Mass.Payload.", ...
    "initial.Mass.Payload must equal internal plus drag article masses.");
end

function report = addInputRule( ...
        report, id, name, type, value, unit, limit, bound, inputState, ...
        passed, ruleReference, missingMessage, failureMessage)
switch inputState
    case "Available"
        if passed
            status = "Pass";
            message = "";
        else
            status = "Fail";
            message = string(failureMessage);
        end
    case "Missing"
        status = "NeedsInput";
        message = string(missingMessage);
        value = "";
    otherwise
        status = "Fail";
        message = string(missingMessage);
end
report = appendRule(report, id, name, "Design", type, ...
    formatValue(value), unit, limit, bound, status, ruleReference, message);
end

function report = addEngineeringAdvisories( ...
        report, geometry, initial, propulsionData, aeroData)
[grossMass, hasGrossMass] = numericPath(initial, "Mass.GrossTO");
[area, hasArea] = numericPath(geometry, "Area");
if hasGrossMass && hasArea && area > 0
    report = addRangeAdvisory(report, "Wing loading", ...
        grossMass / area, [7.3, 19.5], "kg/m^2");
end
[value, available] = numericPath(geometry, "AR");
if available
    report = addRangeAdvisory(report, "Aspect ratio", value, [4, 10], "");
end
[value, available] = numericPath(geometry, "CG_percentMAC");
if available
    report = addRangeAdvisory(report, "CG position", value, [15, 35], "%MAC");
end
[value, available] = numericPath(aeroData, "CLmax");
if available
    report = addRangeAdvisory(report, "CLmax", value, [0.8, 2.0], "");
end
[value, available] = numericPath(aeroData, "CLalpha_perDeg");
if available
    label="CLalpha (legacy summary)";
    if isfield(aeroData,'Summary') && isfield(aeroData.Summary,'SlopeMethod')
        label="Local CLalpha near alpha=0";
    end
    report = addRangeAdvisory(report, ...
        label, value, [0.05, 0.15], "/deg");
end
[value, available] = numericPath(aeroData, "CD0");
if available
    label="CD0 (legacy definition)";
    if isfield(aeroData,'CD_atZeroLift'), label="CD at zero lift"; end
    report = addRangeAdvisory(report, label, value, [0.015, 0.060], "");
end

[thrust, hasThrust] = numericPath(propulsionData, "maxThrust_N");
if hasThrust && hasGrossMass && grossMass > 0
    thrustToWeight = thrust / (grossMass * 9.80665);
    report.performance.TW = thrustToWeight;
    if thrustToWeight < 0.30
        report = addAdvisory(report, sprintf( ...
            'Thrust-to-weight %.3g is below the project heuristic of 0.30.', ...
            thrustToWeight));
    end
end
if hasGrossMass && hasArea && area > 0
    report.performance.wingLoading_kgm2 = grossMass / area;
end
if isfield(geometry, 'AR')
    report.performance.AR = geometry.AR;
end
if hasThrust
    report.performance.maxThrust_N = thrust;
end
if isfield(aeroData, 'stallCaptured') && ~aeroData.stallCaptured
    report = addAdvisory(report, ...
        'Aerodynamic data does not demonstrate a captured stall.');
end
if isfield(propulsionData, 'Throttle') && ...
        ~isempty(propulsionData.Throttle) && ...
        propulsionData.Throttle(end) < 100
    report = addAdvisory(report, sprintf( ...
        'Propulsion table reaches only %.0f percent throttle.', ...
        propulsionData.Throttle(end)));
end
end

function report = addNumericRule( ...
        report, id, name, scope, type, value, available, unit, bound, ...
        limit, limitEnglish, ruleReference, missingStatus)
if available
    passed = compareNumeric(value, bound, limit);
else
    passed = false;
end
report = addEvaluatedRule(report, id, name, scope, type, value, ...
    available, unit, limitEnglish, bound, passed, ruleReference, ...
    missingStatus);
end

function report = addEvaluatedRule( ...
        report, id, name, scope, type, value, available, unit, limit, ...
        bound, passed, ruleReference, missingStatus)
if available
    if passed
        status = "Pass";
        message = "";
    else
        status = "Fail";
        message = name + " does not satisfy " + limit + ".";
    end
    valueText = formatValue(value);
else
    status = missingStatus;
    message = name + " requires an aircraft/setup value.";
    valueText = "";
end
report = appendRule(report, id, name, scope, type, valueText, unit, ...
    limit, bound, status, ruleReference, message);
end

function report = appendRule( ...
        report, id, name, scope, type, value, unit, limit, bound, ...
        status, ruleReference, message)
row = table(string(id), string(name), string(scope), string(type), ...
    string(value), string(unit), string(limit), string(bound), ...
    string(status), string(ruleReference), string(message), ...
    'VariableNames', report.RuleChecks.Properties.VariableNames);
report.RuleChecks = [report.RuleChecks; row];
end

function report = addRangeAdvisory(report, name, value, range, unit)
if value < range(1) || value > range(2)
    report = addAdvisory(report, sprintf( ...
        '%s %.4g %s is outside the project range %.4g to %.4g.', ...
        name, value, unit, range(1), range(2)));
end
end

function report = addAdvisory(report, message)
report.Advisories(end + 1, 1) = string(message);
report.warnings{end + 1} = char(message);
end

function report = finalizeReport(report)
status = report.RuleChecks.Status;
failed = status == "Fail";
awaiting = startsWith(status, "Needs");
report.PassedChecks = report.RuleChecks(status == "Pass", :);
report.FailedChecks = report.RuleChecks(failed, :);
report.EvidenceRequired = report.RuleChecks(awaiting, :);
report.AutomatedPassed = ~any(failed);
report.Complete = ~any(awaiting);
if any(failed)
    report.OverallStatus = "Fail";
elseif any(awaiting)
    report.OverallStatus = "Incomplete";
else
    report.OverallStatus = "Pass";
end
report.passed = report.OverallStatus == "Pass";
report.violations = cellstr(report.RuleChecks.Message(failed));
end

function displayValidationResults(report)
fprintf('  Status: %s\n', report.OverallStatus);
fprintf('  Pass: %d | Fail: %d | Awaiting input: %d\n', ...
    height(report.PassedChecks), height(report.FailedChecks), ...
    height(report.EvidenceRequired));

fprintf('\nPASSED CHECKS (%d)\n', height(report.PassedChecks));
if isempty(report.PassedChecks)
    fprintf('  None.\n');
else
    disp(report.PassedChecks(:, ...
        ["RuleID", "Check", "Value", "Unit", "Limit", "RuleReference"]));
end

fprintf('\nFAILED CHECKS (%d)\n', height(report.FailedChecks));
if isempty(report.FailedChecks)
    fprintf('  None.\n');
else
    disp(report.FailedChecks(:, ...
        ["RuleID", "Check", "Value", "Unit", "Limit", ...
        "RuleReference", "Message"]));
end

fprintf('\nMISSING DESIGN INPUTS (%d)\n', height(report.EvidenceRequired));
if isempty(report.EvidenceRequired)
    fprintf('  None.\n');
else
    disp(report.EvidenceRequired(:, ...
        ["RuleID", "Check", "Scope", "Status", ...
        "RuleReference", "Message"]));
end
fprintf('\n');
end

function checks = emptyRuleCheckTable()
checks = table(strings(0, 1), strings(0, 1), strings(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
    strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), ...
    'VariableNames', {'RuleID', 'Check', 'Scope', 'Type', 'Value', ...
    'Unit', 'Limit', 'BoundType', 'Status', 'RuleReference', 'Message'});
end

function passed = compareNumeric(value, bound, limit)
switch bound
    case "<"
        passed = value < limit;
    case "<="
        passed = value <= limit;
    case ">"
        passed = value > limit;
    case ">="
        passed = value >= limit;
    case "=="
        tolerance = 100 * eps(max([1, abs(value), abs(limit)]));
        passed = abs(value - limit) <= tolerance;
    case "in set"
        passed = ismember(value, limit);
    case "rangeInclusive"
        passed = value >= limit(1) && value <= limit(2);
    otherwise
        error('validateDesign:UnknownBound', ...
            'Unknown rule bound "%s".', bound);
end
passed = isscalar(passed) && logical(passed);
end

function [value, available] = numericPath(data, path)
[value, available] = valuePath(data, path);
available = available && isnumeric(value) && isscalar(value) && ...
    isreal(value) && isfinite(value);
if available
    value = double(value);
else
    value = NaN;
end
end

function [value, state] = numericScalarInput(data, path)
[value, present] = valuePath(data, path);
if ~present
    value = NaN;
    state = "Missing";
elseif isnumeric(value) && isscalar(value) && isreal(value) && ...
        isfinite(value)
    value = double(value);
    state = "Available";
else
    value = NaN;
    state = "Invalid";
end
end

function [value, state] = numericVectorInput(data, path)
[value, present] = valuePath(data, path);
if ~present
    value = zeros(1, 0);
    state = "Missing";
elseif isnumeric(value) && (isempty(value) || isvector(value)) && ...
        isreal(value) && all(isfinite(value))
    value = double(value(:)).';
    state = "Available";
else
    value = zeros(1, 0);
    state = "Invalid";
end
end

function [value, state] = stringVectorInput(data, path)
[value, present] = valuePath(data, path);
if ~present
    value = strings(1, 0);
    state = "Missing";
elseif (isstring(value) || ischar(value) || iscellstr(value)) && ...
        (isempty(value) || isvector(value))
    if ischar(value)
        value = string(value);
    else
        value = string(value(:)).';
    end
    if all(~ismissing(value)) && all(strlength(strip(value)) > 0)
        state = "Available";
    else
        value = strings(1, 0);
        state = "Invalid";
    end
else
    value = strings(1, 0);
    state = "Invalid";
end
end

function state = combineInputStates(states)
if any(states == "Invalid")
    state = "Invalid";
elseif any(states == "Missing")
    state = "Missing";
else
    state = "Available";
end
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
    else
        canonical(valueIndex) = allowedLabels(keyIndex);
        keys(valueIndex) = allowedKeys(keyIndex);
    end
end
valid = valid && all(~ismissing(values)) && ...
    all(strlength(strip(values)) > 0);
end

function labels = displayArticleTypes(rules)
labels = regexprep(string(fieldnames( ...
    rules.DragArticleMinWeight_lb)), ...
    "([a-z])([A-Z])", "$1 $2");
end

function [value, available] = valuePath(data, path)
value = data;
available = isstruct(value) && isscalar(value);
parts = split(string(path), ".");
for index = 1:numel(parts)
    field = char(parts(index));
    if ~available || ~isfield(value, field)
        available = false;
        value = [];
        return;
    end
    value = value.(field);
    if index < numel(parts)
        available = isstruct(value) && isscalar(value);
    end
end
end

function limit = propellerDiameterLimit( ...
        rules, competitionClass, motorCount, motorAvailable)
if competitionClass == "Regular"
    if ~motorAvailable
        limit = NaN;
        return;
    end
    index = find(rules.MotorSet == motorCount, 1);
    if isempty(index)
        limit = NaN;
    else
        limit = rules.PropellerDiameterMax_in(index);
    end
else
    limit = rules.PropellerDiameterMax_in;
end
end

function reference = classReference(competitionClass)
switch competitionClass
    case "Regular"
        reference = "7.1";
    case "Advanced"
        reference = "8.1";
    otherwise
        reference = "9.1";
end
end

function reference = propulsionReference(competitionClass)
switch competitionClass
    case "Regular"
        reference = "7.3";
    case "Advanced"
        reference = "8.2";
    otherwise
        reference = "9.2";
end
end

function reference = grossMassReference(competitionClass)
if competitionClass == "Advanced"
    reference = "2.5/8.1";
else
    reference = "2.5";
end
end

function text = dualUnitLimit( ...
        bound, siValue, siUnit, englishValue, englishUnit)
text = sprintf('%s %.6g %s (%g %s)', bound, siValue, siUnit, ...
    englishValue, englishUnit);
end

function text = formatValue(value)
if isstring(value)
    if isscalar(value)
        text = value;
    elseif isempty(value)
        text = "[]";
    else
        text = "[" + strjoin(value, ", ") + "]";
    end
elseif ischar(value)
    text = string(value);
elseif islogical(value)
    text = string(value);
elseif isnumeric(value)
    text = string(mat2str(value, 6));
else
    text = string(value);
end
end
