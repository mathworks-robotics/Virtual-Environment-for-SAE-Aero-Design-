function [file, name] = competitionValidationFile(name)
%COMPETITIONVALIDATIONFILE Resolve SAE Aero Design to its native validation page.
% Returns a project-relative path. Does not open or execute a script.
arguments
    name {mustBeTextScalar} = "SAE AERO DESIGN"
end
if ~strcmpi(strtrim(string(name)),"SAE AERO DESIGN")
    error('AircraftSetup:UnsupportedCompetition', ...
        'This project supports SAE AERO DESIGN only. Run the Excel or DATCOM setup, then select an SAE class.');
end
name = "SAE AERO DESIGN";
file = "Validation/validateSAEAeroDesign.mlx";
end
