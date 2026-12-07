function result = validateSubmissionInfo(info, options)
%VALIDATESUBMISSIONINFO Check metadata and configuration/flight associations.
% Readiness concerns consistency and required metadata, not rule compliance.
arguments
    info (1,1) struct
    options.CheckFiles (1,1) logical = true
end
info = WorkflowSupportInternal.normalizeSubmissionInfo(info);
issues = strings(0,2);
assets=validateSubmissionAssets(info,CheckFiles=options.CheckFiles);
issues=[issues;string(assets.Issues{:,:})];
for field = ["Name","University","Country","Number"]
    if strlength(info.Team.(field))==0
        issues(end+1,:) = ["Team."+field,"Enter the team's "+lower(field)+"."]; %#ok<AGROW>
    end
end
if info.Competition.Name~="SAE AERO DESIGN"
    issues(end+1,:) = ["Competition","This project accepts SAE AERO DESIGN submissions only."];
else
    if ~ismember(info.Competition.Event,["East","West"])
        issues(end+1,:) = ["Competition.Event","Select SAE Aero Design East or SAE Aero Design West."];
    end
    if info.Competition.Year~=2027 || ~ismember(info.Competition.Class,["Regular","Advanced","Micro"])
        issues(end+1,:) = ["Competition","Select a supported SAE 2027 class."];
    end
end
archiveName="";
if ~any(startsWith(issues(:,1),"Team.") | startsWith(issues(:,1),"Competition"))
    try
        archiveName=submissionArchiveName(info);
    catch exception
        issues(end+1,:)=["Team.PackageName",string(exception.message)];
    end
end
configurationStatus = struct('Status',"Not selected",'DesignStatus',"NotEvaluated");
flightSummary = struct('Path',{},'RunID',{},'FlightStatus',{},'DesignStatus',{},'DataOrigin',{});
if strlength(info.Configuration.File)==0 || strlength(info.Configuration.ID)==0
    issues(end+1,:) = ["AircraftSetup","Select the saved aircraft setup and complete class validation."];
end
if strlength(info.AircraftSetup.File)==0
    issues(end+1,:)=["AircraftSetup.File","Select the Excel or DATCOM setup script used for the aircraft."];
end
if isempty(info.Flights)
    issues(end+1,:) = ["Flights","Select one Sea Level Standard flight and one flight for the chosen competition site."];
elseif numel(unique(lower(string({info.Flights.File}))))~=numel(info.Flights) || ...
        numel(unique(string({info.Flights.RunID})))~=numel(info.Flights)
    issues(end+1,:) = ["Flights","Select each flight only once."];
end
configuration = struct;
if options.CheckFiles
    root = WorkflowSupportInternal.packageProjectRoot;
    if strlength(info.Configuration.File)>0
        try
            configuration = loadAircraftConfiguration(info.Configuration.File);
            configurationStatus = aircraftConfigurationStatus(configuration);
            if configurationStatus.Status~="Current"
                issues(end+1,:) = ["Configuration",strjoin(configurationStatus.Reasons,' ')];
            end
            if string(configuration.ConfigurationID)~=info.Configuration.ID
                issues(end+1,:) = ["Configuration.ID","Configuration ID does not match the selected file."];
            end
            selected = configuration.Competition;
            expectedSetup=aircraftSetupReference(configuration);
            if ~isequal(info.AircraftSetup,expectedSetup)
                issues(end+1,:)=["AircraftSetup","Setup, input files or model reference does not match the validation record."];
            end
            if ~strcmpi(string(selected.Name),info.Competition.Name) || ...
                    info.Competition.Name=="SAE AERO DESIGN" && ...
                    (~strcmpi(string(selected.Class),info.Competition.Class) || selected.Year~=info.Competition.Year)
                issues(end+1,:) = ["Competition","Team selection does not match the aircraft configuration."];
            end
            if isempty(expectedSetup.InputFiles)
                issues(end+1,:) = ["Configuration.SourceFiles","Declare the aircraft input files used by setup."];
            end
        catch exception
            issues(end+1,:) = ["Configuration",string(exception.message)];
            configuration = struct;
        end
    end
    for k=1:numel(info.Flights)
        entry = info.Flights(k);
        try
            record = readSubmissionFlight(entry.File);
            if string(record.RunID)~=entry.RunID
                issues(end+1,:) = [entry.File,"Run ID does not match the selected flight file."]; %#ok<AGROW>
            end
            if ~isempty(fieldnames(configuration))
                match = compareFlightConfiguration(configuration,record);
                if match.Status~="Match", issues(end+1,:) = [entry.File,strjoin(match.Reasons,' ')]; end %#ok<AGROW>
            end
            model = WorkflowSupportInternal.packageFileInfo(root,"Simulation/FlightSimualtion.slx");
            if ~isfield(record.Configuration,'Model') || ...
                    ~isfield(record.Configuration.Model,'FileSHA256') || ...
                    string(record.Configuration.Model.FileSHA256)~=model.SHA256
                issues(end+1,:) = [entry.File,"Saved simulation model changed or its identity was not recorded."]; %#ok<AGROW>
            end
            flightSummary(end+1) = struct('Path',entry.File,'RunID',entry.RunID, ...
                'FlightStatus',string(record.Analysis.Status), ...
                'DesignStatus',string(record.Configuration.DesignValidation.OverallStatus), ...
                'DataOrigin',submissionFlightOrigin(record)); %#ok<AGROW>
        catch exception
            issues(end+1,:) = [entry.File,string(exception.message)]; %#ok<AGROW>
        end
    end
end
result = struct('Ready',isempty(issues),'Issues',array2table(issues, ...
    'VariableNames',{'Field','Message'}),'ConfigurationSummary',configurationStatus, ...
    'FlightSummary',flightSummary,'ArchiveName',archiveName);
end
