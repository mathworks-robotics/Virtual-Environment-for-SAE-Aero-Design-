function [competition, teamChecks] = ...
        buildCompetitionValidationInput(teamInfo, classPayload)
%BUILDCOMPETITIONVALIDATIONINPUT Build class-specific validation metadata.
%
% [competition, teamChecks] = buildCompetitionValidationInput( ...
%     teamInfo, classPayload)
% creates the competition structure consumed by validateDesign. Only
% payload fields belonging to the selected SAE Aero Design class are
% copied. Payload item counts are converted into per-item mass vectors.

arguments
    teamInfo (1,1) struct
    classPayload (1,1) struct = struct
end

[~,competition.Name] = competitionValidationFile(requiredText(teamInfo,"Competition"));
% Identity is optional legacy metadata. Preflight validation needs only the
% competition/class; the submission workflow owns team completeness checks.
identityFields = ["TeamName","University","Country","TeamNumber"];
teamChecks = table(strings(0,1),strings(0,1),strings(0,1), ...
    'VariableNames',{'Field','Value','Status'});
if any(isfield(teamInfo,cellstr(identityFields)))
competition.Team.Name = textField(teamInfo, "TeamName");
competition.Team.University = textField(teamInfo, "University");
competition.Team.Country = textField(teamInfo, "Country");
competition.Team.Number = textField(teamInfo, "TeamNumber");

teamLabels = [ ...
    "Team name"; "University"; "Country"; "Team number"];
teamValues = [ ...
    string(competition.Team.Name); ...
    string(competition.Team.University); ...
    string(competition.Team.Country); ...
    string(competition.Team.Number)];
placeholderValues = [ ...
    "Team name"; "University"; "Country"; "Team number"];
complete = ~ismissing(teamValues) & strlength(strip(teamValues)) > 0 & ...
    ~strcmpi(strip(teamValues), placeholderValues);
status = repmat("NeedsInput", size(teamValues));
status(complete) = "Pass";
teamChecks = table(teamLabels, teamValues, status, ...
    'VariableNames', {'Field', 'Value', 'Status'});
end

competition.Year = 2027;
competition.Class = requiredText(teamInfo, "Class");

switch canonicalClass(competition.Class)
    case "Regular"
        emptyCount = numericField(classPayload, "EmptyBottleCount");
        emptyMass = numericField(classPayload, "EmptyBottleMass_kg");
        filledCount = numericField(classPayload, "FilledBottleCount");
        filledMass = numericField(classPayload, "FilledBottleMass_kg");
        competition.Payload.EmptyBottleMasses_kg = ...
            repeatedMasses(emptyCount, emptyMass);
        competition.Payload.FilledBottleMasses_kg = ...
            repeatedMasses(filledCount, filledMass);

    case "Micro"
        competition.Payload.InternalPayloadMass_kg = ...
            numericField(classPayload, "InternalPayloadMass_kg");
        articleCount = numericField(classPayload, "DragArticleCount");
        articleTypes = [ ...
            textField(classPayload, "Article1Type"), ...
            textField(classPayload, "Article2Type"), ...
            textField(classPayload, "Article3Type")];
        articleMasses = [ ...
            numericField(classPayload, "Article1Mass_kg"), ...
            numericField(classPayload, "Article2Mass_kg"), ...
            numericField(classPayload, "Article3Mass_kg")];
        if isValidCount(articleCount, 1, 3)
            competition.Payload.DragArticleTypes = ...
                articleTypes(1:articleCount);
            competition.Payload.DragArticleMasses_kg = ...
                articleMasses(1:articleCount);
        else
            competition.Payload.DragArticleTypes = missing;
            competition.Payload.DragArticleMasses_kg = NaN;
        end
    case "Advanced"
        if isfield(classPayload,'TotalMass_kg')
            competition.Payload.TotalMass_kg = numericField(classPayload,"TotalMass_kg");
        end
end
end

function value = requiredText(data, field)
if ~isfield(data, field)
    error('validateDesign:MissingWorkflowInput', ...
        'teamInfo.%s is required.', field);
end
value = string(data.(field));
if ~isscalar(value) || ismissing(value)
    error('validateDesign:InvalidWorkflowInput', ...
        'teamInfo.%s must be scalar text.', field);
end
end

function value = textField(data, field)
if ~isfield(data, field)
    value = missing;
    return;
end
value = string(data.(field));
if ~isscalar(value)
    value = missing;
end
end

function value = numericField(data, field)
if ~isfield(data, field) || ~isnumeric(data.(field)) || ...
        ~isscalar(data.(field)) || ~isreal(data.(field))
    value = NaN;
else
    value = double(data.(field));
end
end

function values = repeatedMasses(count, itemMass)
if ~isValidCount(count, 0, Inf) || ~isfinite(itemMass)
    values = NaN;
else
    values = repmat(itemMass, 1, count);
end
end

function valid = isValidCount(value, minimum, maximum)
valid = isfinite(value) && value == fix(value) && ...
    value >= minimum && value <= maximum;
end

function className = canonicalClass(value)
classes = ["Regular", "Advanced", "Micro"];
match = find(strcmpi(strtrim(string(value)), classes), 1);
if isempty(match)
    className = "";
else
    className = classes(match);
end
end
