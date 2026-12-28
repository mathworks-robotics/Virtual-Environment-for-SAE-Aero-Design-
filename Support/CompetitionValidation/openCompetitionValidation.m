function file = openCompetitionValidation(name)
%OPENCOMPETITIONVALIDATION Open SAE class validation after a complete setup.
arguments
    name {mustBeTextScalar} = "SAE AERO DESIGN"
end
root = submissionProjectRoot;
requireCompetitionSetup(name);
file = competitionValidationFile(name);
matlab.desktop.editor.openDocument(fullfile(root,file));
end
