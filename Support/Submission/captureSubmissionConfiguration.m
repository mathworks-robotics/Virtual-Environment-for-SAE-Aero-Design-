function file = captureSubmissionConfiguration(parent)
%CAPTURESUBMISSIONCONFIGURATION Explicit UI snapshot of already validated setup.
% Does not import files or run a setup script. Select the actual input files
% used for the current Excel/DATCOM setup; their hashes travel with the record.
arguments
    parent (1,1) matlab.ui.Figure
end
file = "";
root = submissionProjectRoot;
workflow = uiconfirm(parent, ...
    'Complete setup and Competition Design Validation first. Which setup created the current aircraft?', ...
    'Save Current Configuration','Options',{'Excel','DATCOM','Cancel'}, ...
    'DefaultOption',3,'CancelOption',3);
if strcmp(workflow,'Cancel'), return; end
[names,folder] = uigetfile({'*.xlsx;*.xls;*.csv;*.mat;*.out;*.dat','Aircraft input files'}, ...
    'Select the actual aircraft and propulsion input files used by setup', ...
    char(root),'MultiSelect','on');
if isequal(names,0), return; end
names = string(names);
sources = strings(numel(names),1);
for k=1:numel(names)
    sources(k) = submissionRelativePath(fullfile(folder,names(k)));
end
configuration = validateCurrentAircraft(string(workflow),SourceFiles=sources);
file = saveAircraftConfiguration(configuration);
end
