function flights = listSubmissionFlights(configuration)
%LISTSUBMISSIONFLIGHTS List saved submission MAT files without selecting them.
arguments
    configuration (1,1) struct = struct
end
root = WorkflowSupportInternal.packageProjectRoot;
flights = table(false(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    'VariableNames',{'Selected','RunID','Environment','FlightStatus', ...
    'DesignStatus','ConfigurationMatch','File','Message'});
paths=submissionAssetPaths;
folder=WorkflowSupportInternal.submissionFolder(root,paths.FlightFolder);
files = dir(fullfile(folder,'*.mat'));
for k=1:numel(files)
    absolute = string(fullfile(files(k).folder,files(k).name));
    file = replace(extractAfter(absolute,strlength(root)+1),'\','/');
    [~,id] = fileparts(file);
    values = {false,string(id),"Unknown","Unavailable","NotEvaluated", ...
        "Not checked",file,""};
    try
        record = readSubmissionFlight(file);
        values{2} = string(record.RunID);
        values{3} = string(record.Configuration.Environment.Name);
        values{4} = string(record.Analysis.Status);
        values{5} = string(record.Configuration.DesignValidation.OverallStatus);
        if ~isempty(fieldnames(configuration))
            match = compareFlightConfiguration(configuration,record);
            values{6} = match.Status;
            values{8} = strjoin(match.Reasons,' ');
        end
        if isfield(record.Configuration,'LoadingProfile')
            loading=record.Configuration.LoadingProfile;
            values{8}=loading.Key+" | Payload: "+loading.PayloadMass_kg+" kg. "+values{8};
        end
        values{8}=submissionFlightOrigin(record)+". "+values{8};
    catch exception
        values{6} = "Invalid recording";
        values{8} = string(exception.message);
    end
    flights = [flights; cell2table(values,'VariableNames',flights.Properties.VariableNames)]; %#ok<AGROW>
end
flights = sortrows(flights,'RunID','descend');
end
