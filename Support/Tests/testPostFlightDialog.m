function tests=testPostFlightDialog
% Synthetic presentation/save tests. Never change team submissions or physics.
tests=functiontests(localfunctions);
end

function setup(testCase)
testCase.TestData.Before=flightRunSession('list');
testCase.TestData.Latest=[];
try
    testCase.TestData.Latest=flightRunSession('get');
catch exception
    if ~strcmp(exception.identifier,'FlightRecord:RunUnavailable'), rethrow(exception); end
end
token=erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
testCase.TestData.Prefix="DialogTest_"+token;
testCase.TestData.Model="DialogTest_"+token;
record=fixture("Run_DialogTest_"+token);
testCase.TestData.Record=record;
testCase.TestData.Review=readPostFlightResults(record);
flightRunSession('finish',testCase.TestData.Model,record);
end

function teardown(testCase)
ids=[testCase.TestData.Record.RunID,testCase.TestData.Record.RunID+"_later"];
for id=ids
    delete(findall(groot,'Type','figure','Tag',"FlightRunDialog_"+id));
    flightRunSession('remove',id);
end
if ~isempty(testCase.TestData.Latest)
    flightRunSession('finish',testCase.TestData.Model,testCase.TestData.Latest);
end
root=submissionProjectRoot;
for folder=["Results","Results/Reports"]
    files=dir(fullfile(root,folder,'*'));
    for k=1:numel(files)
        if ~files(k).isdir && (startsWith(string(files(k).name),testCase.TestData.Prefix) || ...
                startsWith(string(files(k).name),testCase.TestData.Record.RunID))
            target=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(fullfile(files(k).folder,files(k).name)));
            assert(startsWith(lower(target),lower(root+filesep)));
            delete(target);
        end
    end
end
verifyEqual(testCase,flightRunSession('list'),testCase.TestData.Before);
end

function testPortableNames(testCase)
id=testCase.TestData.Record.RunID;
verifyEqual(testCase,flightCandidateFilename(id),id+".mat");
verifyEqual(testCase,flightCandidateFilename(id,"SeaLevel_Attempt03"),"SeaLevel_Attempt03.mat");
verifyEqual(testCase,flightCandidateFilename(id,"Lakeland-02.MAT"),"Lakeland-02.mat");
verifyError(testCase,@()flightCandidateFilename("CON"),'FlightRecord:InvalidRunID');
for name=["../bad","C:\bad","bad/name","bad\name","CON.mat","LPT1", ...
        "bad name",".mat","bad.txt","x.mat.mat","a.","a:b",string(repmat('x',1,97))]
    verifyError(testCase,@()flightCandidateFilename(id,name),'FlightRecord:InvalidCandidateName');
end
end

function testNamedSavePreservesRecordAndImportContract(testCase)
record=testCase.TestData.Record;
file=saveFlightForAnalysis(record.RunID,Confirm="save",CandidateName=testCase.TestData.Prefix);
saved=readSubmissionCandidate(file);
verifyEqual(testCase,saved.RunID,record.RunID);
verifyEqual(testCase,saved.Configuration,record.Configuration);
verifyEqual(testCase,saved.FlightData,record.FlightData);
verifyEqual(testCase,saved.Analysis,record.Analysis);
verifyEqual(testCase,saved.SavePurpose,"analysis");
verifyFalse(testCase,saved.SavedForSubmission);
verifyEqual(testCase,flightRunSession('get',record.RunID),record);
verifyTrue(testCase,endsWith(file,testCase.TestData.Prefix+".mat"));
end

function testDefaultSaveNameAndNoOverwrite(testCase)
id=testCase.TestData.Record.RunID;
file=saveFlightForAnalysis(id,Confirm="save");
verifyTrue(testCase,endsWith(file,id+".mat"));
before=submissionFileHash(file);
verifyError(testCase,@()saveFlightForAnalysis(id,Confirm="save"),'FlightRecord:AlreadySaved');
verifyEqual(testCase,submissionFileHash(file),before);
name=testCase.TestData.Prefix;
named=saveFlightForSubmission(id,Confirm="save",CandidateName=name);
verifyEqual(testCase,readSubmissionCandidate(named).SavePurpose,"submission");
verifyError(testCase,@()saveFlightForAnalysis(id,Confirm="save",CandidateName=name), ...
    'FlightRecord:AlreadySaved');
end

function testCancellationAndInvalidNameWriteNothing(testCase)
id=testCase.TestData.Record.RunID;
verifyEqual(testCase,saveFlightForAnalysis(id,Confirm="cancel",CandidateName="../bad"),"");
verifyError(testCase,@()saveFlightForAnalysis(id,Confirm="save",CandidateName="../bad"), ...
    'FlightRecord:InvalidCandidateName');
verifyEmpty(testCase,dir(fullfile(submissionProjectRoot,'Results',id+"*")));
end

function testTextReportContentAndIdempotence(testCase)
review=testCase.TestData.Review;
file=writeFlightTextReport(review);
verifyEqual(testCase,strip(strjoin(readlines(file,Encoding="UTF-8"),newline)),strip(review.Report));
verifyTrue(testCase,startsWith(file,string(fullfile(submissionProjectRoot,'Results','Reports'))));
verifyEqual(testCase,writeFlightTextReport(review),file);
verifyEqual(testCase,flightRunSession('get',review.Source.RunID),testCase.TestData.Record);
verifyFalse(testCase,isfile(fullfile(submissionProjectRoot,'Results',review.Source.RunID+".mat")));
end

function testDifferentExistingReportNotOverwritten(testCase)
review=testCase.TestData.Review;
first=writeFlightTextReport(review);
before=submissionFileHash(first);
review.Report=review.Report+newline+"Synthetic changed presentation";
second=writeFlightTextReport(review);
verifyNotEqual(testCase,first,second);
verifyEqual(testCase,submissionFileHash(first),before);
end

function testReportCommandWindowAndOptInFile(testCase)
record=testCase.TestData.Record;
text=evalc('review=reportPostFlightResults(record,ShowPlots=false,ShowDialog=false);');
verifyTrue(testCase,contains(text,review.Report));
verifyEqual(testCase,review.TextReport.File,"");
text=evalc('review=reportPostFlightResults(record,ShowPlots=false,ShowDialog=false,WriteReport=true);');
verifyTrue(testCase,contains(text,review.Report));
verifyTrue(testCase,isfile(review.TextReport.File));
verifyEqual(testCase,review.TextReport.Error,"");
verifyEqual(testCase,review.OriginalRecord,record);
end

function testDialogSummaryAndCloseWithoutCandidate(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop);
record=testCase.TestData.Record; review=testCase.TestData.Review;
review.TextReport=struct('File',writeFlightTextReport(review),'Error',"");
before=string(evalin('base','who'));
fig=showFlightRunDialog(record,review,Visible="off");
verifyEqual(testCase,fig.UserData.RunID,record.RunID);
summary=findall(fig,'Tag','FlightRunSummary');
verifyTrue(testCase,any(contains(string(summary.Value),'Measured score:')));
verifyTrue(testCase,any(contains(string(summary.Value),'Design outcome: Fail')));
verifyTrue(testCase,any(contains(string(summary.Value),record.RunID)));
verifyEqual(testCase,string(findall(fig,'Tag','FlightTextReportLink').Enable),"on");
verifyEqual(testCase,showFlightRunDialog(record,review,Visible="off"),fig);
button=findall(fig,'Tag','FlightCloseWithoutSaving');
feval(button.ButtonPushedFcn,button,[]);
verifyFalse(testCase,isvalid(fig));
verifyTrue(testCase,isfile(review.TextReport.File));
verifyFalse(testCase,isfile(fullfile(submissionProjectRoot,'Results',record.RunID+".mat")));
verifyEqual(testCase,string(evalin('base','who')),before);
end

function testDialogSavesItsRunNotLatest(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop);
record=testCase.TestData.Record;
fig=showFlightRunDialog(record,testCase.TestData.Review,Visible="off");
later=record; later.RunID=record.RunID+"_later"; later.Configuration.RunID=later.RunID;
flightRunSession('finish',testCase.TestData.Model,later);
field=findall(fig,'Tag','FlightCandidateName'); field.Value=char(testCase.TestData.Prefix);
button=findall(fig,'Tag','FlightSaveCandidate');
feval(button.ButtonPushedFcn,button,[]);
verifyEqual(testCase,fig.UserData.LastError,"");
verifyTrue(testCase,isfile(fig.UserData.SavedFile));
verifyEqual(testCase,readSubmissionCandidate(fig.UserData.SavedFile).RunID,record.RunID);
verifyEqual(testCase,string(button.Enable),"off");
verifyEqual(testCase,flightRunSession('get').RunID,later.RunID);
end

function testDialogInvalidNameAndMissingReport(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop);
fig=showFlightRunDialog(testCase.TestData.Record,testCase.TestData.Review,Visible="off");
verifyEqual(testCase,string(findall(fig,'Tag','FlightTextReportLink').Enable),"off");
field=findall(fig,'Tag','FlightCandidateName'); field.Value='../bad';
button=findall(fig,'Tag','FlightSaveCandidate');
feval(button.ButtonPushedFcn,button,[]);
verifyNotEqual(testCase,fig.UserData.LastError,"");
verifyEqual(testCase,fig.UserData.SavedFile,"");
verifyEqual(testCase,string(button.Enable),"on");
end

function testCallbackDefaultsAndAllowlist(testCase)
verifyTrue(testCase,defaultFlightAnalysisOptions().ShowDialog);
code=fileread(fullfile(submissionProjectRoot,'Support','Flight Analysis','completeFlightRun.m'));
verifyTrue(testCase,contains(code,'WriteReport=true'));
files=projectPackageAllowlist;
verifyTrue(testCase,all(ismember(["Support/Flight Analysis/showFlightRunDialog.m", ...
    "Support/Flight Analysis/writeFlightTextReport.m","Support/Flight Analysis/flightCandidateFilename.m", ...
    "Support/Tests/testPostFlightDialog.m"],files)));
verifyFalse(testCase,any(startsWith(files,"Results/")));
end

function testNoTelemetryDialogCannotSave(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop);
record=buildFlightRecord(table,testCase.TestData.Record.Configuration, ...
    struct('Status',"Simulation error",'Errors',"Synthetic no-telemetry test"));
review=readPostFlightResults(record);
review.TextReport=struct('File',writeFlightTextReport(review),'Error',"");
fig=showFlightRunDialog(record,review,Visible="off");
verifyEqual(testCase,string(findall(fig,'Tag','FlightSaveCandidate').Enable),"off");
verifyEqual(testCase,string(findall(fig,'Tag','FlightCandidateName').Enable),"off");
verifyTrue(testCase,isfile(review.TextReport.File));
verifyEqual(testCase,fig.UserData.SavedFile,"");
end

function testReportFailureKeepsRecordAndCommandOutput(testCase)
record=testCase.TestData.Record;
% Invalid imported identity causes a safe publication failure before disk I/O.
record.RunID="Invalid/ID"; record.Configuration.RunID=record.RunID;
text=evalc('review=reportPostFlightResults(record,ShowPlots=false,ShowDialog=false,WriteReport=true);');
verifyTrue(testCase,contains(text,review.Report));
verifyEqual(testCase,review.TextReport.File,"");
verifyNotEqual(testCase,review.TextReport.Error,"");
verifyEqual(testCase,review.OriginalRecord,record);
verifyEqual(testCase,flightRunSession('get',testCase.TestData.Record.RunID),testCase.TestData.Record);
end

function record=fixture(id)
t=(0:1:240)'; north=2*min(t,8); east=zeros(size(t));
alt=zeros(size(t)); alt(t>=2 & t<6)=2;
speed=2*ones(size(t)); speed(t>=8)=0;
data=table(t,north,east,alt,alt,speed,'VariableNames', ...
    {'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
settings=defaultFlightAnalysisOptions;
settings.GroundElevation_m=0;
settings.Runway.OriginNorth_m=0; settings.Runway.OriginEast_m=0;
settings.Runway.Heading_deg=0; settings.Runway.Length_m=200;
settings.Mission=challengeMissionRules2027("Regular");
selection=struct('Name',"SAE AERO DESIGN",'Class',"Regular",'Year',2027);
settings.Competition=selection;
meta=struct('RunID',id,'AnalysisOptions',settings, ...
    'CapturedUTC',string(datetime(2026,10,18,12,0,0,'TimeZone','UTC')), ...
    'Environment',struct('Name',"Synthetic sea level",'Multiplier',1,'Location',struct('Elevation_MSL_m',0)), ...
    'Aircraft',struct('initial',struct('Mass',struct('Empty',2,'Payload',0.5))), ...
    'Competition',selection,'DesignValidation',struct('OverallStatus',"Fail"), ...
    'SubmissionEnvironment',"SeaLevelStandard",'Model',struct('Name',"Synthetic",'StartTime',"0",'StopTime',"240"));
record=buildFlightRecord(data,meta,struct('Status',"ReachedStopTime",'Errors',""));
record.IsSynthetic=true; record.HumanFlown=false;
end
