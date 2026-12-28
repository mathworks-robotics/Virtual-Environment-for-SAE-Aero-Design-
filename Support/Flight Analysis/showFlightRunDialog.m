function fig = showFlightRunDialog(record,review,options)
%SHOWFLIGHTRUNDIALOG Review one immutable run and optionally name/save a candidate.
% Modeless: never waits inside the simulation StopFcn. No base-workspace state.
arguments
    record (1,1) struct
    review (1,1) struct
    options.Visible (1,1) string {mustBeMember(options.Visible,["on","off"])} = "on"
end
runID=string(record.RunID);
assert(runID==string(review.Source.RunID),'PostFlight:RunMismatch', ...
    'The dialog and report must refer to the same run.');
tag="FlightRunDialog_"+runID;
existing=findall(groot,'Type','figure','Tag',tag);
if ~isempty(existing)
    fig=existing(1); fig.Visible=options.Visible; return
end
reportFile=""; reportError="";
if isfield(review,'TextReport')
    reportFile=review.TextReport.File; reportError=review.TextReport.Error;
end
fig=uifigure('Name','Flight results - review and save','Visible','off', ...
    'Position',[120 100 820 630],'Tag',tag);
grid=uigridlayout(fig,[7 1]);
grid.RowHeight={32,'1x',26,24,32,58,36};
grid.ColumnWidth={'1x'};
fig.UserData=struct('RunID',runID,'SavedFile',"",'LastError',"", ...
    'TextReportFile',reportFile,'Saving',false);
fig.CloseRequestFcn=@closeDialog;
titleLabel=uilabel(grid,'Text','Flight results','FontWeight','bold','FontSize',18);
titleLabel.Layout.Row=1;
summary=uitextarea(grid,'Editable','off','Value',cellstr(summaryLines(record,review)), ...
    'Tag','FlightRunSummary');
summary.Layout.Row=2;
link=uihyperlink(grid,'Text','Open text report (.txt)','HyperlinkClickedFcn',@openReport, ...
    'Tag','FlightTextReportLink');
link.Layout.Row=3;
if strlength(reportFile)==0
    link.Enable='off'; link.Text='Text report unavailable - see Command Window';
end
nameLabel=uilabel(grid,'Text','Candidate MAT filename (the embedded Run ID stays unchanged):');
nameLabel.Layout.Row=4;
nameField=uieditfield(grid,'text','Value',char(suggestedName(record)), ...
    'Tag','FlightCandidateName');
nameField.Layout.Row=5;
status=uilabel(grid,'Text','Candidate not saved. Closing retains only the text report and session data.', ...
    'WordWrap','on','Tag','FlightSaveStatus');
status.Layout.Row=6;
if reportError~="", status.Text="Text report could not be written: "+reportError; end
buttons=uigridlayout(grid,[1 2]); buttons.Layout.Row=7;
buttons.Padding=[0 0 0 0]; buttons.ColumnWidth={'1x','1x'};
saveButton=uibutton(buttons,'Text','Save candidate','ButtonPushedFcn',@saveCandidate, ...
    'Tag','FlightSaveCandidate');
saveButton.Layout.Column=1;
closeButton=uibutton(buttons,'Text','Close without saving','ButtonPushedFcn',@closeDialog, ...
    'Tag','FlightCloseWithoutSaving');
closeButton.Layout.Column=2;
if ~isfield(record,'DataStatus') || string(record.DataStatus)~="Available"
    saveButton.Enable='off'; nameField.Enable='off';
    status.Text='No usable telemetry is available to save. The report describes the failure.';
end
fig.Visible=options.Visible;

    function openReport(~,~)
        if ~isfile(reportFile)
            showError('The text report is no longer available at its recorded path.'); return
        end
        edit(char(reportFile));
    end

    function saveCandidate(~,~)
        if fig.UserData.Saving || strlength(fig.UserData.SavedFile)>0, return; end
        progress=[];
        try
            assert(strlength(string(nameField.Value))>0,'FlightRecord:InvalidCandidateName', ...
                'Enter a candidate filename, for example SeaLevel_Attempt03.mat.');
            flightCandidateFilename(runID,string(nameField.Value));
            fig.UserData.Saving=true;
            saveButton.Enable='off'; nameField.Enable='off'; closeButton.Enable='off';
            if options.Visible=="on"
                progress=uiprogressdlg(fig,'Title','Saving candidate', ...
                    'Message','Saving this run under Results. No existing files will be overwritten.', ...
                    'Indeterminate','on','Cancelable','off');
            end
            cleanup=onCleanup(@()finishCandidateSave(fig,progress,saveButton,nameField,closeButton));
            % Use this dialog's run, even if another simulation finished later.
            file=saveFlightForAnalysis(runID,Confirm="save",CandidateName=string(nameField.Value));
            fig.UserData.SavedFile=file; fig.UserData.LastError="";
            status.Text="Saved: "+file+newline+ ...
                "Next: 4. Prepare your submission, then select this file for the matching mission.";
            closeButton.Text='Close';
            clear cleanup
        catch exception
            finishCandidateSave(fig,progress,saveButton,nameField,closeButton);
            showError(exception.message);
        end
    end

    function showError(message)
        fig.UserData.LastError=string(message);
        status.Text=string(message);
        if options.Visible=="on", uialert(fig,message,'Flight results'); end
    end

    function closeDialog(~,~)
        if ~fig.UserData.Saving, delete(fig); end
    end
end

function finishCandidateSave(fig,progress,saveButton,nameField,closeButton)
if ~isempty(progress) && isvalid(progress), close(progress); end
if ~isvalid(fig), return; end
fig.UserData.Saving=false; closeButton.Enable='on';
if strlength(fig.UserData.SavedFile)==0
    saveButton.Enable='on'; nameField.Enable='on';
end
end

function lines=summaryLines(record,review)
lines=submissionFlightSummary(record);
lines(startsWith(lines,"Source:"))=[];
lines(startsWith(lines,"Environment:"))=[];
lines=[flightEnvironmentSummary(record.Configuration);lines];
selection=record.Configuration.Competition;
if isfield(selection,'Name') && isfield(selection,'Class')
    lines=["Competition / class: "+string(selection.Name)+" / "+string(selection.Class);lines];
end
score="Measured score: unavailable for this record";
if isfield(review.Analysis,'Mission')
    mission=review.Analysis.Mission;
    score=compose('Measured score: %g / %g',mission.MeasuredPoints,mission.MaximumPoints);
end
checks=review.Checks;
counts="Checks: unavailable";
if ismember('Status',checks.Properties.VariableNames)
    counts=compose('Checks: %d passed | %d failed | %d not evaluated', ...
        nnz(checks.Status=="Pass"),nnz(checks.Status=="Fail"),nnz(checks.Status=="NotEvaluated"));
end
lines=[score;counts;"Termination: "+string(review.Termination.Status);"";lines; ...
    "";"Saving a candidate does not submit it or change its rule results."];
end

function name=suggestedName(record)
name=string(record.RunID)+".mat";
try
    stamp=datetime(record.Configuration.CapturedUTC,'TimeZone','UTC');
    stamp.TimeZone='local';
    environment=regexprep(string(record.Configuration.Environment.Name),'[^A-Za-z0-9]+','_');
    environment=extractBefore(environment,min(strlength(environment)+1,41));
    name="Flight_"+environment+"_"+string(stamp,'yyyyMMdd_HHmmss')+".mat";
catch
    % No invented timestamp for records without captured time; use their ID.
end
end
