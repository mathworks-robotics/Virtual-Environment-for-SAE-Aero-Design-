classdef SubmissionModel < handle
    %SUBMISSIONMODEL Data and backend operations; no UI or base-workspace state.
    properties (SetObservable, SetAccess=private)
        Info struct
        Dirty (1,1) logical = false
        SavedFile (1,1) string = ""
        DraftFile (1,1) string = "Submission/submissionInfo.json"
        DraftSHA256 (1,1) string = ""
        Configuration struct = struct
        ConfigurationText string = "Select the saved Excel or DATCOM aircraft setup script."
        RuleChecks table = table
        Flights table = table
        Preview struct = struct
        AssetText string = "Select the two mission files and engineering report."
    end
    properties (SetAccess=private)
        Root (1,1) string
    end
    methods
        function obj = SubmissionModel(draftFile)
            arguments
                draftFile (1,1) string = ""
            end
            obj.Root = submissionProjectRoot;
            obj.Info = newSubmissionInfo;
            if ismissing(draftFile) || draftFile~=""
                obj.reloadDraft(draftFile);
                return
            end
            % Opening the wizard never restores team data implicitly. Pick an
            % unused destination without creating or overwriting any file.
            file = obj.DraftFile;
            while isfile(fullfile(obj.Root,file)) || isfolder(fullfile(obj.Root,file))
                file = "Submission/submissionInfo_"+ ...
                    erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".json";
            end
            obj.DraftFile = submissionDraftPath(file);
            obj.refreshConfiguration;
            obj.refreshFlights;
        end
        function reloadDraft(obj,file)
            arguments
                obj
                file (1,1) string = obj.DraftFile
            end
            obj.assertProject;
            file = submissionDraftPath(file);
            if isfile(fullfile(obj.Root,file))
                info = loadSubmissionInfo(file);
                obj.Info = info;
                obj.SavedFile = file;
                obj.DraftSHA256 = submissionFileHash(file);
            else
                obj.Info = newSubmissionInfo;
                obj.SavedFile = "";
                obj.DraftSHA256 = "";
            end
            obj.DraftFile = file;
            obj.Dirty = false;
            obj.Preview = struct;
            obj.refreshConfiguration;
            obj.refreshFlights;
        end
        function setTeam(obj,field,value)
            arguments
                obj
                field (1,1) string {mustBeMember(field,["Name","University","Country","Number"])}
                value (1,1) string
            end
            info = obj.Info;
            info.Team.(field) = strip(value);
            obj.updateInfo(info);
        end
        function setCompetition(obj,name,className)
            arguments
                obj
                name (1,1) string
                className (1,1) string
            end
            if className=="Select class", className=""; end
            switch upper(strip(name))
                case "SAE AERO DESIGN EAST"
                    eventName="East";
                case "SAE AERO DESIGN WEST"
                    eventName="West";
                case {"SELECT COMPETITION","SAE AERO DESIGN",""}
                    eventName="";
                otherwise
                    error('Submission:UnsupportedCompetition','Select SAE Aero Design East or West.');
            end
            info = obj.Info;
            info.Competition = struct('Name',"SAE AERO DESIGN",'Year',2027, ...
                'Class',className,'Event',eventName);
            obj.updateInfo(info);
        end
        function chooseConfiguration(obj,file)
            obj.assertProject;
            file = submissionRelativePath(file);
            configuration = loadAircraftConfiguration(file);
            info = obj.Info;
            info.Configuration = struct('File',file,'ID',string(configuration.ConfigurationID));
            info.AircraftSetup = aircraftSetupReference(configuration);
            obj.updateInfo(info);
            obj.refreshConfiguration;
            obj.refreshFlights;
        end
        function chooseSetup(obj,file)
            obj.assertProject;
            file=submissionRelativePath(file);
            info=obj.Info;
            info.AircraftSetup=aircraftSetupReference;
            info.AircraftSetup.File=file;
            info.Configuration=struct('File',"",'ID',"");
            obj.updateInfo(info);
            obj.refreshConfiguration;
            obj.refreshFlights;
            obj.useValidatedSetup;
        end
        function useValidatedSetup(obj)
            obj.assertProject;
            file=obj.Info.AircraftSetup.File;
            if strlength(file)==0
                provenance=aircraftSetupSession('get');
                if isempty(fieldnames(provenance))
                    error('AircraftSetup:RunSetupFirst','Run setup and validation first, or select the saved setup script.');
                end
                file=provenance.File;
            end
            cfg=findValidatedAircraftSetup(file,obj.Info.Competition);
            obj.chooseConfiguration(cfg.SavedFile);
        end
        function refreshConfiguration(obj)
            obj.assertProject;
            obj.Configuration = struct;
            obj.RuleChecks = table;
            obj.ConfigurationText = ["Setup: "+obj.Info.AircraftSetup.File; ...
                "Model: Simulation/FlightSimualtion.slx | Aircraft Dynamics"; ...
                "Save and run setup, then SAE Aero Design Validation; validation records are automatic."];
            if strlength(obj.Info.Configuration.File)==0, return; end
            try
                cfg = loadAircraftConfiguration(obj.Info.Configuration.File);
                status = aircraftConfigurationStatus(cfg);
                obj.Configuration = cfg;
                ref=aircraftSetupReference(cfg);
                text = ["Setup: "+ref.File+" ("+ref.Workflow+")"; ...
                    "Model: "+ref.ModelFile+" | "+ref.Subsystem; ...
                    "Competition: "+string(cfg.Competition.Name); ...
                    "Freshness: "+status.Status+" | Design: "+status.DesignStatus];
                if isfield(cfg.Competition,'Class'), text(end+1)="Class: "+string(cfg.Competition.Class); end
                if isfield(cfg,'BaseAircraftFingerprint')
                    text(end+1)="Base aircraft: "+extractBefore(cfg.BaseAircraftFingerprint,17);
                    text(end+1)="Each selected flight retains its own mission loading and validation.";
                    text(end+1)="Prepared payload: "+cfg.Competition.LoadingProfile.PayloadMass_kg+" kg";
                end
                text(end+1)="Input files: "+strjoin(ref.InputFiles,", ");
                text(end+1)="Validation record: managed automatically.";
                if isfield(cfg.Competition,'Payload')
                    text(end+1)="Class payload: "+string(jsonencode(cfg.Competition.Payload));
                end
                if ~isempty(status.Reasons), text=[text;status.Reasons]; end
                obj.ConfigurationText = text;
                if isfield(cfg.Validation,'Report')
                    obj.RuleChecks = cfg.Validation.Report.RuleChecks;
                    failed=obj.RuleChecks(obj.RuleChecks.Status=="Fail",:);
                    if ~isempty(failed)
                        obj.ConfigurationText=[obj.ConfigurationText; ...
                            "Design failures: "+strjoin(failed.Check,", ")+"."; ...
                            "Design compliance is separate from recording/model identity and packaging readiness."];
                    end
                end
            catch exception
                obj.ConfigurationText = string(exception.message);
            end
        end
        function refreshFlights(obj)
            obj.assertProject;
            flights = listSubmissionFlights(obj.Configuration);
            selected = string({obj.Info.Flights.File});
            flights.Selected = ismember(flights.File,selected);
            for k=1:numel(obj.Info.Flights)
                entry = obj.Info.Flights(k);
                if ~ismember(entry.File,flights.File)
                    values = {true,entry.RunID,"Unknown","Missing file","NotEvaluated", ...
                        "Legacy or missing selection",entry.File,"Use the two mission selectors to replace legacy references. Original files are preserved."};
                    flights = [flights;cell2table(values,'VariableNames',flights.Properties.VariableNames)]; %#ok<AGROW>
                end
            end
            obj.Flights = flights;
            text=strings(0,1);
            for mission=1:2
                file=submissionAssetPaths().MissionFiles(mission);
                selected=any(string({obj.Info.Flights.File})==file);
                text(end+1,1)="Mission "+compose('%02d',mission)+": not selected"; %#ok<AGROW>
                if selected
                    try
                        record=readSubmissionFlight(file);
                        text(end)="Mission "+compose('%02d',mission);
                        text=[text;submissionFlightSummary(record,obj.Info.Assets.(sprintf('Mission%02dSource',mission)))]; %#ok<AGROW>
                    catch exception
                        text(end+1,1)=string(exception.message); %#ok<AGROW>
                    end
                end
            end
            report=obj.Info.Assets.ReportFile;
            if strlength(report)==0
                try
                    report="Not selected. Expected: "+submissionIdentityName(obj.Info)+".pdf";
                catch
                    report="Not selected. Enter team, event and class to determine its filename.";
                end
            end
            text(end+1,1)="Engineering report: "+report;
            obj.AssetText=text;
        end
        function preview = inspectMission(obj,mission,file)
            obj.assertProject;
            preview=inspectSubmissionMission(obj.Info,mission,file);
        end
        function chooseMission(obj,mission,file,preview,replace)
            obj.assertProject;
            info=importSubmissionMission(obj.Info,mission,file,Confirm="copy",Replace=replace, ...
                ExpectedSourceSHA256=preview.SHA256,ExpectedDestinationSHA256=preview.DestinationSHA256);
            obj.updateInfo(info);
            obj.refreshFlights;
        end
        function preview = inspectReport(obj,file)
            obj.assertProject;
            [~,preview]=importSubmissionReport(obj.Info,file);
        end
        function chooseReport(obj,file,preview,replace)
            obj.assertProject;
            info=importSubmissionReport(obj.Info,file,Confirm="copy",Replace=replace, ...
                ExpectedSourceSHA256=preview.SHA256,ExpectedDestinationSHA256=preview.DestinationSHA256);
            obj.updateInfo(info);
            obj.refreshFlights;
        end
        function selectFlight(obj,row,selected)
            arguments
                obj
                row (1,1) double {mustBeInteger,mustBePositive}
                selected (1,1) logical
            end
            obj.assertProject;
            if row>height(obj.Flights), error('Submission:InvalidSelection','Refresh the flight list.'); end
            file = obj.Flights.File(row);
            info = obj.Info;
            references = info.Flights;
            if ~isempty(references), references = references(string({references.File})~=file); end
            if selected
                record = readSubmissionFlight(file);
                references(end+1) = struct('RunID',string(record.RunID),'File',file);
            end
            info.Flights = references;
            obj.updateInfo(info);
            flights = obj.Flights;
            flights.Selected(row) = selected;
            obj.Flights = flights;
        end
        function file = saveReviewedRun(obj,runID,environmentFolder)
            arguments
                obj
                runID (1,1) string
                environmentFolder (1,1) string = ""
            end
            obj.assertProject;
            file = saveFlightForSubmission(runID,EnvironmentFolder=environmentFolder);
            if strlength(file)==0, return; end
            file = submissionRelativePath(file);
            obj.refreshFlights;
            % Saving creates a candidate, not a mission selection. The team
            % explicitly chooses its mission slot in the submission app.
        end
        function result = check(obj)
            obj.assertProject;
            result = validateSubmissionInfo(obj.Info);
        end
        function saveDraft(obj)
            obj.assertProject;
            [file,info] = saveSubmissionInfo(obj.Info,Confirm="save", ...
                File=obj.DraftFile, ...
                ExpectedSHA256=obj.DraftSHA256,RequireNew=strlength(obj.SavedFile)==0);
            obj.Info = info;
            obj.SavedFile = file;
            obj.DraftSHA256 = submissionFileHash(file);
            obj.Dirty = false;
            obj.Preview = struct;
        end
        function preview(obj)
            obj.assertProject;
            obj.requireSavedDraft;
            obj.refreshConfiguration;
            obj.refreshFlights;
            obj.Preview = planProjectPackage("submission",SubmissionInfoFile=obj.SavedFile);
        end
        function result = export(obj,progress,cancel,replace,archiveHash)
            arguments
                obj
                progress (1,1) function_handle
                cancel (1,1) function_handle
                replace (1,1) logical = false
                archiveHash (1,1) string = ""
            end
            obj.requireSavedDraft;
            obj.assertProject;
            result = buildProjectPackage("submission",SubmissionInfoFile=obj.SavedFile, ...
                Confirm="build",ProgressFcn=progress,CancelFcn=cancel, ...
                Replace=replace,ExpectedArchiveSHA256=archiveHash);
            obj.Preview = result;
        end
    end
    methods
        function assertProject(obj)
            project = matlab.project.rootProject;
            if isempty(project) || ~strcmpi(string(project.RootFolder),obj.Root)
                error('Submission:ProjectChanged', ...
                    'This submission app belongs to %s. Reopen that project or close this app before using another project.',obj.Root);
            end
            assertSubmissionDependencies;
        end
    end
    methods (Access=private)
        function updateInfo(obj,info)
            obj.Info = info;
            obj.Dirty = true;
            obj.Preview = struct;
        end
        function requireSavedDraft(obj)
            if obj.Dirty || strlength(obj.SavedFile)==0
                error('Submission:SaveDraftFirst','Save the draft before previewing or exporting it.');
            end
            if submissionFileHash(obj.SavedFile)~=obj.DraftSHA256
                error('Submission:DraftChanged','The draft changed outside this app. Reload it before exporting.');
            end
        end
    end
end
