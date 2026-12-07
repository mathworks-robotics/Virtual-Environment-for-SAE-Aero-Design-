classdef SubmissionViewModel < handle
    %SUBMISSIONVIEWMODEL Observable wizard state, independent of UI controls.
    properties (SetObservable, SetAccess=private)
        Step (1,1) double = 1
        Busy (1,1) logical = false
        StatusMessage (1,1) string = "Enter team details, then select the aircraft setup and model."
        Revision (1,1) double = 0
        Issues table = table
    end
    properties (SetAccess=private)
        Model SubmissionWorkflow.Models.SubmissionModel
    end
    properties (Access=private)
        ModelListeners = event.listener.empty
    end
    methods
        function obj = SubmissionViewModel(model)
            arguments
                model (1,1) SubmissionWorkflow.Models.SubmissionModel
            end
            obj.Model = model;
            for name = ["Info","Dirty","DraftFile","ConfigurationText","RuleChecks","Flights","Preview","AssetText"]
                obj.ModelListeners(end+1) = addlistener(model,name,'PostSet',@(~,~) obj.changed);
            end
        end
        function delete(obj)
            delete(obj.ModelListeners);
        end
        function state = displayState(obj)
            state = struct('Info',obj.Model.Info,'Dirty',obj.Model.Dirty, ...
                'DraftFile',obj.Model.DraftFile, ...
                'ConfigurationText',obj.Model.ConfigurationText, ...
                'RuleChecks',obj.Model.RuleChecks,'Flights',obj.Model.Flights, ...
                'AssetText',obj.Model.AssetText,'Step',obj.Step,'Busy',obj.Busy,'Status',obj.StatusMessage, ...
                'Issues',obj.Issues,'CanExport',false,'PackageFiles',table,'ArchiveName',"");
            if isfield(obj.Model.Preview,'Files')
                state.PackageFiles = obj.Model.Preview.Files;
                state.ArchiveName = obj.Model.Preview.ArchiveName;
                state.CanExport = obj.Model.Preview.ExportReady && ~obj.Model.Dirty && ~obj.Busy;
            end
        end
        function setTeam(obj,field,value)
            obj.assertIdle; obj.Model.setTeam(field,string(value));
        end
        function setCompetition(obj,name,className)
            obj.assertIdle; obj.Model.setCompetition(string(name),string(className));
        end
        function chooseConfiguration(obj,file)
            obj.assertIdle; obj.Model.chooseConfiguration(file);
            obj.StatusMessage = "Shared configuration selected. It has not been applied to the aircraft model.";
        end
        function chooseSetup(obj,file)
            obj.assertIdle; obj.Model.chooseSetup(file);
            obj.StatusMessage="Validated aircraft setup selected. No script was executed or model changed.";
        end
        function useValidatedSetup(obj)
            obj.assertIdle; obj.Model.useValidatedSetup;
            obj.StatusMessage="Setup and automatic validation record linked.";
        end
        function selectFlight(obj,row,selected)
            obj.assertIdle; obj.Model.selectFlight(row,selected);
        end
        function preview=inspectMission(obj,mission,file)
            obj.assertIdle;
            preview=obj.Model.inspectMission(mission,file);
        end
        function chooseMission(obj,mission,file,preview,replace)
            obj.assertIdle;
            obj.Model.chooseMission(mission,file,preview,replace);
            obj.StatusMessage="Mission file copied unchanged. Save the draft to retain its selection.";
        end
        function preview=inspectReport(obj,file)
            obj.assertIdle;
            preview=obj.Model.inspectReport(file);
        end
        function target=exportTarget(obj)
            obj.assertIdle;
            file=fullfile(obj.Model.Root,submissionAssetPaths().PackageFolder,submissionArchiveName(obj.Model.Info));
            hash="";
            if isfile(file), hash=submissionFileHash(file); end
            target=struct('File',file,'SHA256',hash);
        end
        function chooseReport(obj,file,preview,replace)
            obj.assertIdle;
            obj.Model.chooseReport(file,preview,replace);
            obj.StatusMessage="Engineering report selected. Its contents were not evaluated.";
        end
        function next(obj)
            obj.assertIdle;
            result = validateSubmissionInfo(obj.Model.Info,CheckFiles=obj.Step>1);
            issues = result.Issues;
            if obj.Step==1
                issues = issues(startsWith(issues.Field,"Team.") | startsWith(issues.Field,"Competition"),:);
            elseif obj.Step==2
                issues = issues(startsWith(issues.Field,"Configuration") | ...
                    startsWith(issues.Field,"AircraftSetup") | startsWith(issues.Field,"Competition"),:);
            end
            obj.Issues = issues;
            if ~isempty(issues)
                obj.StatusMessage = strjoin(issues.Message,' ');
                return
            end
            obj.Step = min(4,obj.Step+1);
            if obj.Step==4
                obj.StatusMessage = "Save the draft, preview the exact file list, then export.";
            else
                obj.StatusMessage = "Step "+obj.Step+" of 4";
            end
        end
        function back(obj)
            obj.assertIdle; obj.Step = max(1,obj.Step-1);
        end
        function saveDraft(obj)
            obj.assertIdle; obj.Model.saveDraft;
            obj.StatusMessage = "Draft saved to "+obj.Model.DraftFile+".";
        end
        function openDraft(obj,file)
            obj.assertIdle;
            if obj.Model.Dirty
                error('Submission:UnsavedDraft','Save or explicitly reload the current draft before opening another.');
            end
            obj.Model.reloadDraft(file);
            obj.Step = 1; obj.Issues = table;
            obj.StatusMessage = "Opened "+obj.Model.DraftFile+". No files were changed.";
        end
        function reloadDraft(obj)
            obj.assertIdle; obj.Model.reloadDraft;
            obj.Step = 1; obj.Issues = table;
            obj.StatusMessage = "Saved draft loaded. Flight data was not changed.";
        end
        function refresh(obj)
            obj.assertIdle; obj.Model.refreshConfiguration; obj.Model.refreshFlights;
            if obj.Step==4
                result=obj.Model.check;
                obj.Issues=result.Issues;
            end
            obj.StatusMessage = "Aircraft setup validation and saved flights refreshed.";
        end
        function runs = sessionRuns(obj)
            obj.assertIdle;
            runs = table;
            evalc('runs = listFlightRuns;');
        end
        function saveReviewedRun(obj,runID,folder)
            obj.assertIdle; obj.Model.saveReviewedRun(runID,folder);
        end
        function preview(obj)
            obj.assertIdle; obj.Busy = true;
            unlock = onCleanup(@() obj.finishBusy);
            obj.Model.preview;
            result = obj.Model.check;
            obj.Issues = result.Issues;
            obj.StatusMessage = "Preview ready. Design and flight outcomes remain unchanged.";
        end
        function result = export(obj,progress,cancel,replace,archiveHash)
            if nargin<5, archiveHash=""; end
            if nargin<4, replace=false; end
            obj.assertIdle; obj.Busy = true;
            unlock = onCleanup(@() obj.finishBusy);
            result = obj.Model.export(progress,cancel,replace,archiveHash);
            obj.StatusMessage = "Exported: "+result.Archive;
        end
    end
    methods (Access=private)
        function changed(obj)
            obj.Revision = obj.Revision+1;
        end
        function assertIdle(obj)
            if obj.Busy, error('Submission:Busy','Wait for the current operation or cancel it.'); end
            obj.Model.assertProject;
        end
        function finishBusy(obj)
            if isvalid(obj), obj.Busy = false; end
        end
    end
end
